-- LeaderboardServiceServer.luau
-- Server-side leaderboard management using OrderedDataStores and Replica

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local LeaderboardServiceShared = require(ReplicatedStorage.Shared.Services.LeaderboardService.LeaderboardServiceShared)
local Replica = require(ReplicatedStorage.Packages.Replica.ReplicaServer)

local MAX_LEADERBOARD_ENTRIES = 100
local DEFAULT_REFRESH_INTERVAL = 60
local REFRESH_INTERVAL_BY_TIMEFRAME = {
	Weekly = 60,
	Monthly = 120,
	Lifetime = 300,
}
local REQUEST_SPACING_SECONDS = 0.5
local MIN_REFRESH_INTERVAL = 15
local MAX_REFRESH_BACKOFF = 600
local LOOP_JITTER_MIN = 5
local LOOP_JITTER_MAX = 15

-- Create the Leaderboards token (only needs to be done once)
local LeaderboardsToken = Replica.Token("Leaderboards")

type LeaderboardEntry = LeaderboardServiceShared.LeaderboardEntry
type LeaderboardType = LeaderboardServiceShared.LeaderboardType
type TimeFrame = LeaderboardServiceShared.TimeFrame
type Replica = any

type LeaderboardDefinition = {
	Key: string,
	LeaderboardType: LeaderboardType,
	TimeFrame: TimeFrame,
}

type LeaderboardCacheEntry = {
	key: string,
	leaderboardType: LeaderboardType,
	timeFrame: TimeFrame,
	data: { LeaderboardEntry },
	rankIndex: { [number]: number },
	lastUpdated: number,
	lastAttempt: number,
	nextRefresh: number,
	isFetching: boolean,
	failureCount: number,
}

type RefreshOptions = {
	force: boolean?,
	waitForResult: boolean?,
	reason: string?,
}

local function getRefreshIntervalFor(timeFrame: TimeFrame): number
	return REFRESH_INTERVAL_BY_TIMEFRAME[timeFrame] or DEFAULT_REFRESH_INTERVAL
end

local function copyEntries(entries: { LeaderboardEntry }, count: number?): { LeaderboardEntry }
	local total = #entries
	if total == 0 then
		return {}
	end

	local limit = count or total
	limit = math.clamp(limit, 0, math.min(total, MAX_LEADERBOARD_ENTRIES))

	if limit == 0 then
		return {}
	end

	local cloned = table.create(limit)
	for i = 1, limit do
		local entry = entries[i]
		if entry then
			cloned[i] = {
				UserId = entry.UserId,
				Username = entry.Username,
				Value = entry.Value,
				Rank = entry.Rank,
			}
		end
	end

	return cloned
end

type LeaderboardServiceServer = {
	_orderedStores: { [string]: any },
	_updateQueue: { { UserId: number, LeaderboardKey: string, Value: number } },
	_isProcessingQueue: boolean,
	_leaderboardReplica: Replica?,
	_leaderboardCache: { [string]: LeaderboardCacheEntry },
	_leaderboardDefinitions: { LeaderboardDefinition },
	_usernameCache: { [number]: string },
	_usernameFetchQueue: { number },
	_isFetchingUsernames: boolean,
	Initialize: (self: LeaderboardServiceServer) -> (),
	UpdatePlayerScore: (
		self: LeaderboardServiceServer,
		userId: number,
		leaderboardType: LeaderboardType,
		timeFrame: TimeFrame,
		value: number
	) -> (),
	GetTopPlayers: (
		self: LeaderboardServiceServer,
		leaderboardType: LeaderboardType,
		timeFrame: TimeFrame,
		count: number
	) -> { LeaderboardEntry },
	GetPlayerRank: (
		self: LeaderboardServiceServer,
		userId: number,
		leaderboardType: LeaderboardType,
		timeFrame: TimeFrame
	) -> number?,
	GetPlayersAroundRank: (
		self: LeaderboardServiceServer,
		rank: number,
		leaderboardType: LeaderboardType,
		timeFrame: TimeFrame,
		range: number
	) -> { LeaderboardEntry },
	_getOrderedStore: (self: LeaderboardServiceServer, key: string) -> any,
	_buildLeaderboardDefinitions: (self: LeaderboardServiceServer) -> { LeaderboardDefinition },
	_getOrCreateCacheEntry: (
		self: LeaderboardServiceServer,
		leaderboardType: LeaderboardType,
		timeFrame: TimeFrame
	) -> LeaderboardCacheEntry,
	_refreshLeaderboard: (
		self: LeaderboardServiceServer,
		leaderboardType: LeaderboardType,
		timeFrame: TimeFrame,
		options: RefreshOptions?
	) -> { LeaderboardEntry },
	_primeLeaderboards: (self: LeaderboardServiceServer) -> (),
	_startRefreshLoops: (self: LeaderboardServiceServer) -> (),
	_processUpdateQueue: (self: LeaderboardServiceServer) -> (),
	_getUsernameFromId: (self: LeaderboardServiceServer, userId: number) -> string,
	_fetchUsernameAsync: (self: LeaderboardServiceServer, userId: number) -> (),
	_processUsernameQueue: (self: LeaderboardServiceServer) -> (),
	_applyUsernameToCache: (self: LeaderboardServiceServer, userId: number, username: string) -> (),
	_createLeaderboardReplica: (self: LeaderboardServiceServer) -> (),
	_updateLeaderboardReplica: (
		self: LeaderboardServiceServer,
		leaderboardType: LeaderboardType,
		timeFrame: TimeFrame,
		data: { LeaderboardEntry }
	) -> (),
	_refreshAllLeaderboards: (self: LeaderboardServiceServer) -> (),
}

local LeaderboardServiceServer: LeaderboardServiceServer = {
	_orderedStores = {},
	_updateQueue = {},
	_isProcessingQueue = false,
	_leaderboardReplica = nil,
	_leaderboardCache = {},
	_leaderboardDefinitions = {},
	_usernameCache = {},
	_usernameFetchQueue = {},
	_isFetchingUsernames = false,
}

function LeaderboardServiceServer._buildLeaderboardDefinitions(self: LeaderboardServiceServer)
	local definitions: { LeaderboardDefinition } = {}

	for _, leaderboardType in ipairs(LeaderboardServiceShared.GetLeaderboardTypes()) do
		for _, timeFrame in ipairs(LeaderboardServiceShared.GetTimeFrames()) do
			local key = LeaderboardServiceShared.GetLeaderboardKey(leaderboardType, timeFrame)
			table.insert(definitions, {
				Key = key,
				LeaderboardType = leaderboardType,
				TimeFrame = timeFrame,
			})
		end
	end

	self._leaderboardDefinitions = definitions
	return definitions
end

function LeaderboardServiceServer._getOrCreateCacheEntry(
	self: LeaderboardServiceServer,
	leaderboardType: LeaderboardType,
	timeFrame: TimeFrame
): LeaderboardCacheEntry
	local key = LeaderboardServiceShared.GetLeaderboardKey(leaderboardType, timeFrame)
	local cache = self._leaderboardCache[key]

	if not cache then
		cache = {
			key = key,
			leaderboardType = leaderboardType,
			timeFrame = timeFrame,
			data = {},
			rankIndex = {},
			lastUpdated = 0,
			lastAttempt = 0,
			nextRefresh = 0,
			isFetching = false,
			failureCount = 0,
		}
		self._leaderboardCache[key] = cache
	end

	return cache
end

-- Create the global Leaderboards replica
function LeaderboardServiceServer._createLeaderboardReplica(self: LeaderboardServiceServer)
	-- Initialize leaderboard data structure
	local leaderboardData = {}
	
	for _, leaderboardType in ipairs(LeaderboardServiceShared.GetLeaderboardTypes()) do
		leaderboardData[leaderboardType] = {}
		for _, timeFrame in ipairs(LeaderboardServiceShared.GetTimeFrames()) do
			leaderboardData[leaderboardType][timeFrame] = {}
		end
	end

	-- Create replica that replicates to all players
	self._leaderboardReplica = Replica.New({
		Token = LeaderboardsToken,
		Data = leaderboardData,
	})

	-- Replicate to all current and future players
	self._leaderboardReplica:Replicate()

	print("[LeaderboardService] Created global Leaderboards replica")
end

-- Update a specific leaderboard in the replica
function LeaderboardServiceServer._updateLeaderboardReplica(
	self: LeaderboardServiceServer,
	leaderboardType: LeaderboardType,
	timeFrame: TimeFrame,
	data: { LeaderboardEntry }
)
	if not self._leaderboardReplica then
		warn("[LeaderboardService] Leaderboard replica not initialized")
		return
	end

	-- Update the replica data
	self._leaderboardReplica:Set({leaderboardType, timeFrame}, data)
end

function LeaderboardServiceServer._refreshLeaderboard(
	self: LeaderboardServiceServer,
	leaderboardType: LeaderboardType,
	timeFrame: TimeFrame,
	options: RefreshOptions?
): { LeaderboardEntry }
	options = options or {}

	local cache = self:_getOrCreateCacheEntry(leaderboardType, timeFrame)
	local now = os.clock()
	local refreshInterval = getRefreshIntervalFor(timeFrame)
	local earliestNextRequest = math.max(cache.nextRefresh, cache.lastAttempt + MIN_REFRESH_INTERVAL)

	if cache.isFetching then
		if options.waitForResult then
			repeat
				task.wait()
			until not cache.isFetching
		end
		return cache.data
	end

	if not options.force and now < earliestNextRequest then
		return cache.data
	end

	cache.isFetching = true
	cache.lastAttempt = now

	local store = self:_getOrderedStore(cache.key)
	local success, result = pcall(function()
		return store:GetSortedAsync(false, MAX_LEADERBOARD_ENTRIES)
	end)

	if success and result then
		local page = result:GetCurrentPage()
		local entries = table.create(#page)
		local rankIndex = {}
		local rank = 1

		for _, entry in ipairs(page) do
			if rank > MAX_LEADERBOARD_ENTRIES then
				break
			end

			local userId = tonumber(entry.key)
			if userId then
				local username = self:_getUsernameFromId(userId)
				if username == "Loading..." then
					self:_fetchUsernameAsync(userId)
				end

				local newEntry: LeaderboardEntry = {
					UserId = userId,
					Username = username,
					Value = entry.value,
					Rank = rank,
				}

				entries[#entries + 1] = newEntry
				rankIndex[userId] = rank
				rank += 1
			end
		end

		cache.data = entries
		cache.rankIndex = rankIndex
		cache.lastUpdated = os.clock()
		cache.failureCount = 0
		cache.nextRefresh = cache.lastUpdated + refreshInterval

		self:_updateLeaderboardReplica(leaderboardType, timeFrame, entries)
	else
		cache.failureCount += 1
		local exponentialBackoff = 2 ^ math.min(cache.failureCount, 5)
		local delay = math.min(refreshInterval * exponentialBackoff, MAX_REFRESH_BACKOFF)
		cache.nextRefresh = now + delay
		warn(
			`[LeaderboardService] Failed to refresh {cache.key}: {result}. Retrying in {math.floor(delay)}s (attempt {cache.failureCount})`
		)
	end

	cache.isFetching = false
	return cache.data
end

-- Refresh all leaderboards and update the replica
function LeaderboardServiceServer._refreshAllLeaderboards(self: LeaderboardServiceServer)
	if #self._leaderboardDefinitions == 0 then
		self:_buildLeaderboardDefinitions()
	end

	for index, definition in ipairs(self._leaderboardDefinitions) do
		self:_refreshLeaderboard(definition.LeaderboardType, definition.TimeFrame, {
			force = true,
			waitForResult = true,
			reason = "BulkRefresh",
		})

		if index < #self._leaderboardDefinitions then
			task.wait(REQUEST_SPACING_SECONDS)
		end
	end
	print("[LeaderboardService] Refreshed all leaderboards")
end

function LeaderboardServiceServer._primeLeaderboards(self: LeaderboardServiceServer)
	if #self._leaderboardDefinitions == 0 then
		self:_buildLeaderboardDefinitions()
	end

	self:_refreshAllLeaderboards()
end

function LeaderboardServiceServer._startRefreshLoops(self: LeaderboardServiceServer)
	for index, definition in ipairs(self._leaderboardDefinitions) do
		local currentDefinition = definition
		local currentIndex = index
		task.spawn(function()
			task.wait((currentIndex - 1) * REQUEST_SPACING_SECONDS)

			while true do
				self:_refreshLeaderboard(currentDefinition.LeaderboardType, currentDefinition.TimeFrame)
				local interval = getRefreshIntervalFor(currentDefinition.TimeFrame)
				local jitter = math.random(LOOP_JITTER_MIN, LOOP_JITTER_MAX)
				task.wait(interval + jitter)
			end
		end)
	end
end

function LeaderboardServiceServer.Initialize(self: LeaderboardServiceServer)
	-- Build definitions and pre-create ordered stores/cache entries
	local definitions = self:_buildLeaderboardDefinitions()
	for _, definition in ipairs(definitions) do
		self:_getOrderedStore(definition.Key)
		self:_getOrCreateCacheEntry(definition.LeaderboardType, definition.TimeFrame)
	end

	-- Pre-populate cache with currently online players
	for _, player in ipairs(Players:GetPlayers()) do
		self._usernameCache[player.UserId] = player.Name
	end

	-- Create the global leaderboards replica
	self:_createLeaderboardReplica()

	-- Load initial leaderboard data and start refresh loops with gentle ramp-up
	task.spawn(function()
		task.wait(1)
		self:_primeLeaderboards()
		self:_startRefreshLoops()
	end)

	-- Handle new players joining - pre-populate their username in cache
	Players.PlayerAdded:Connect(function(player)
		self._usernameCache[player.UserId] = player.Name
		self:_applyUsernameToCache(player.UserId, player.Name)
	end)

	-- Handle players leaving - keep their username in cache (it's still valid)
	-- We don't remove it because they might still be in leaderboards

	-- Start queue processor
	task.spawn(function()
		self:_processUpdateQueue()
	end)

	-- Start username fetch processor
	task.spawn(function()
		self:_processUsernameQueue()
	end)

	print("[LeaderboardService] Server initialized with Replica")
end

function LeaderboardServiceServer._getOrderedStore(self: LeaderboardServiceServer, key: string): any
	if not self._orderedStores[key] then
		self._orderedStores[key] = DataStoreService:GetOrderedDataStore(key)
	end
	return self._orderedStores[key]
end

function LeaderboardServiceServer.UpdatePlayerScore(
	self: LeaderboardServiceServer,
	userId: number,
	leaderboardType: LeaderboardType,
	timeFrame: TimeFrame,
	value: number
)
	local key = LeaderboardServiceShared.GetLeaderboardKey(leaderboardType, timeFrame)

	-- Add to queue instead of updating immediately to avoid rate limits
	table.insert(self._updateQueue, {
		UserId = userId,
		LeaderboardKey = key,
		Value = value,
	})
end

function LeaderboardServiceServer._processUpdateQueue(self: LeaderboardServiceServer)
	while true do
		task.wait(0.1) -- Process queue faster (10 per second)

		if #self._updateQueue > 0 and not self._isProcessingQueue then
			self._isProcessingQueue = true

			-- Process one update per cycle to avoid rate limits
			local update = table.remove(self._updateQueue, 1)
			if update then
				local store = self:_getOrderedStore(update.LeaderboardKey)
				local success, err = pcall(function()
					store:SetAsync(tostring(update.UserId), update.Value)
				end)

				if not success then
					warn(`[LeaderboardService] Failed to update score: {err}`)
					-- Re-add to queue if failed
					table.insert(self._updateQueue, update)
				end
			end

			self._isProcessingQueue = false
		end
	end
end

function LeaderboardServiceServer.GetTopPlayers(
	self: LeaderboardServiceServer,
	leaderboardType: LeaderboardType,
	timeFrame: TimeFrame,
	count: number
): { LeaderboardEntry }
	count = math.clamp(count or MAX_LEADERBOARD_ENTRIES, 1, MAX_LEADERBOARD_ENTRIES)

	local cache = self:_getOrCreateCacheEntry(leaderboardType, timeFrame)
	if cache.lastUpdated == 0 then
		self:_refreshLeaderboard(leaderboardType, timeFrame, {
			force = true,
			waitForResult = true,
			reason = "InitialGetTop",
		})
	else
		local age = os.clock() - cache.lastUpdated
		local maxAge = getRefreshIntervalFor(timeFrame) * 2
		if age > maxAge and not cache.isFetching then
			task.spawn(function()
				self:_refreshLeaderboard(leaderboardType, timeFrame, { reason = "StaleGetTop" })
			end)
		end
	end

	if #cache.data == 0 then
		return {}
	end

	return copyEntries(cache.data, count)
end

function LeaderboardServiceServer.GetPlayerRank(
	self: LeaderboardServiceServer,
	userId: number,
	leaderboardType: LeaderboardType,
	timeFrame: TimeFrame
): number?
	local cache = self:_getOrCreateCacheEntry(leaderboardType, timeFrame)
	local cacheRank = cache.rankIndex[userId]
	if cacheRank then
		return cacheRank
	end

	if cache.lastUpdated == 0 then
		self:_refreshLeaderboard(leaderboardType, timeFrame, {
			force = true,
			waitForResult = true,
			reason = "RankQuery",
		})
		return cache.rankIndex[userId]
	end

	return nil
end

function LeaderboardServiceServer.GetPlayersAroundRank(
	self: LeaderboardServiceServer,
	rank: number,
	leaderboardType: LeaderboardType,
	timeFrame: TimeFrame,
	range: number
): { LeaderboardEntry }
	range = range or 0
	local cache = self:_getOrCreateCacheEntry(leaderboardType, timeFrame)

	if cache.lastUpdated == 0 then
		self:_refreshLeaderboard(leaderboardType, timeFrame, {
			force = true,
			waitForResult = true,
			reason = "AroundRank",
		})
	elseif not cache.isFetching then
		local age = os.clock() - cache.lastUpdated
		local maxAge = getRefreshIntervalFor(timeFrame) * 2
		if age > maxAge then
			task.spawn(function()
				self:_refreshLeaderboard(leaderboardType, timeFrame, { reason = "AroundRankStale" })
			end)
		end
	end

	if #cache.data == 0 then
		return {}
	end

	local startRank = math.max(1, rank - range)
	local endRank = math.min(rank + range, #cache.data)
	if startRank > endRank then
		return {}
	end

	local entries: { LeaderboardEntry } = {}
	for i = startRank, endRank do
		local entry = cache.data[i]
		if entry then
			entries[#entries + 1] = {
				UserId = entry.UserId,
				Username = entry.Username,
				Value = entry.Value,
				Rank = entry.Rank,
			}
		end
	end

	return entries
end

function LeaderboardServiceServer._getUsernameFromId(self: LeaderboardServiceServer, userId: number): string
	-- Check cache first
	if self._usernameCache[userId] then
		return self._usernameCache[userId]
	end

	-- Try to get from currently online players first
	local player = Players:GetPlayerByUserId(userId)
	if player then
		self._usernameCache[userId] = player.Name
		return player.Name
	end

	-- Return "Loading..." - actual fetch happens async via queue
	return "Loading..."
end

-- Queue a username for async fetching (rate-limited)
function LeaderboardServiceServer._fetchUsernameAsync(self: LeaderboardServiceServer, userId: number)
	-- Skip if already cached or already in queue
	if self._usernameCache[userId] then
		return
	end

	-- Check if already in queue
	for _, queuedId in ipairs(self._usernameFetchQueue) do
		if queuedId == userId then
			return
		end
	end

	-- Add to queue
	table.insert(self._usernameFetchQueue, userId)
end

function LeaderboardServiceServer._applyUsernameToCache(
	self: LeaderboardServiceServer,
	userId: number,
	username: string
)
	for _, cache in pairs(self._leaderboardCache) do
		local mutated = false

		for _, entry in ipairs(cache.data) do
			if entry.UserId == userId and entry.Username ~= username then
				entry.Username = username
				mutated = true
			end
		end

		if mutated then
			self:_updateLeaderboardReplica(cache.leaderboardType, cache.timeFrame, cache.data)
		end
	end
end

-- Process username fetch queue with rate limiting
function LeaderboardServiceServer._processUsernameQueue(self: LeaderboardServiceServer)
	while true do
		task.wait(0.2) -- Rate limit: 5 requests per second (Roblox allows ~60/min, so this is safe)

		if #self._usernameFetchQueue > 0 and not self._isFetchingUsernames then
			self._isFetchingUsernames = true

			-- Process one username per cycle
			local userId = table.remove(self._usernameFetchQueue, 1)
			if userId and not self._usernameCache[userId] then
				-- Try to get from currently online players first
				local player = Players:GetPlayerByUserId(userId)
				if player then
					self._usernameCache[userId] = player.Name
					self:_applyUsernameToCache(userId, player.Name)
				else
					-- Fetch from Roblox API
					local success, result = pcall(function()
						return Players:GetNameFromUserIdAsync(userId)
					end)

					if success and result then
						self._usernameCache[userId] = result
						self:_applyUsernameToCache(userId, result)
					else
						self._usernameCache[userId] = "Unknown"
						self:_applyUsernameToCache(userId, "Unknown")
						warn(`[LeaderboardService] Failed to fetch username for userId {userId}: {result}`)
					end
				end
			end

			self._isFetchingUsernames = false
		end
	end
end

return LeaderboardServiceServer :: LeaderboardServiceServer
