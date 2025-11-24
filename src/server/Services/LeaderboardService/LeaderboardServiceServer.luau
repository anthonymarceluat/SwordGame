-- LeaderboardServiceServer.luau
-- Server-side leaderboard management using OrderedDataStores and Replica

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local LeaderboardServiceShared = require(ReplicatedStorage.Shared.Services.LeaderboardService.LeaderboardServiceShared)
local Replica = require(ReplicatedStorage.Packages.Replica.ReplicaServer)

-- Create the Leaderboards token (only needs to be done once)
local LeaderboardsToken = Replica.Token("Leaderboards")

type LeaderboardEntry = LeaderboardServiceShared.LeaderboardEntry
type LeaderboardType = LeaderboardServiceShared.LeaderboardType
type TimeFrame = LeaderboardServiceShared.TimeFrame
type Replica = any

type LeaderboardServiceServer = {
	_orderedStores: { [string]: any },
	_updateQueue: { { UserId: number, LeaderboardKey: string, Value: number } },
	_isProcessingQueue: boolean,
	_leaderboardReplica: Replica?,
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
	_processUpdateQueue: (self: LeaderboardServiceServer) -> (),
	_getUsernameFromId: (self: LeaderboardServiceServer, userId: number) -> string,
	_fetchUsernameAsync: (self: LeaderboardServiceServer, userId: number) -> (),
	_processUsernameQueue: (self: LeaderboardServiceServer) -> (),
	_createLeaderboardReplica: (self: LeaderboardServiceServer) -> (),
	_updateLeaderboardReplica: (self: LeaderboardServiceServer, leaderboardType: LeaderboardType, timeFrame: TimeFrame, data: { LeaderboardEntry }) -> (),
	_refreshAllLeaderboards: (self: LeaderboardServiceServer) -> (),
}

local LeaderboardServiceServer: LeaderboardServiceServer = {
	_orderedStores = {},
	_updateQueue = {},
	_isProcessingQueue = false,
	_leaderboardReplica = nil,
	_usernameCache = {},
	_usernameFetchQueue = {},
	_isFetchingUsernames = false,
}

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

-- Refresh all leaderboards and update the replica
function LeaderboardServiceServer._refreshAllLeaderboards(self: LeaderboardServiceServer)
	for _, leaderboardType in ipairs(LeaderboardServiceShared.GetLeaderboardTypes()) do
		for _, timeFrame in ipairs(LeaderboardServiceShared.GetTimeFrames()) do
			local data = self:GetTopPlayers(leaderboardType, timeFrame, 100)
			self:_updateLeaderboardReplica(leaderboardType, timeFrame, data)
		end
	end
	print("[LeaderboardService] Refreshed all leaderboards")
end

function LeaderboardServiceServer.Initialize(self: LeaderboardServiceServer)
	-- Pre-create all ordered stores
	for _, leaderboardType in ipairs(LeaderboardServiceShared.GetLeaderboardTypes()) do
		for _, timeFrame in ipairs(LeaderboardServiceShared.GetTimeFrames()) do
			local key = LeaderboardServiceShared.GetLeaderboardKey(leaderboardType, timeFrame)
			self:_getOrderedStore(key)
		end
	end

	-- Pre-populate cache with currently online players
	for _, player in ipairs(Players:GetPlayers()) do
		self._usernameCache[player.UserId] = player.Name
	end

	-- Create the global leaderboards replica
	self:_createLeaderboardReplica()

	-- Load initial leaderboard data
	task.wait(1) -- Small delay to let things initialize
	self:_refreshAllLeaderboards()

	-- Handle new players joining - pre-populate their username in cache
	Players.PlayerAdded:Connect(function(player)
		-- Immediately cache the username for this player
		self._usernameCache[player.UserId] = player.Name
		
		-- If this player is in any leaderboards, refresh to update their entry
		-- (This is a lightweight check - we'll let the periodic refresh handle it)
		-- But we can trigger a refresh if needed
		task.spawn(function()
			task.wait(2) -- Wait a moment for their data to potentially update
			-- Check if they appear in any leaderboard and refresh if so
			-- For now, we'll let the periodic refresh handle it
		end)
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

	-- Start periodic leaderboard refresh (every 30 seconds)
	task.spawn(function()
		while true do
			task.wait(30)
			self:_refreshAllLeaderboards()
		end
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
	count = math.clamp(count, 1, 100) -- Max 100 entries

	local key = LeaderboardServiceShared.GetLeaderboardKey(leaderboardType, timeFrame)
	local store = self:_getOrderedStore(key)

	local entries: { LeaderboardEntry } = {}

	local success, result = pcall(function()
		return store:GetSortedAsync(false, count)
	end)

	if success and result then
		local page = result:GetCurrentPage()
		local rank = 1

		for _, entry in ipairs(page) do
			local userId = tonumber(entry.key)
			if userId then
				-- Get username from cache or queue for async fetch
				local username = self._usernameCache[userId]
				if not username then
					-- Use cached value if available, otherwise use "Loading..." and fetch async
					username = "Loading..."
					-- Queue for async fetch (will update replica later)
					self:_fetchUsernameAsync(userId)
				end

				table.insert(entries, {
					UserId = userId,
					Username = username,
					Value = entry.value,
					Rank = rank,
				})
				rank += 1
			end
		end
	else
		warn(`[LeaderboardService] Failed to get top players: {result}`)
	end

	return entries
end

function LeaderboardServiceServer.GetPlayerRank(
	self: LeaderboardServiceServer,
	userId: number,
	leaderboardType: LeaderboardType,
	timeFrame: TimeFrame
): number?
	local key = LeaderboardServiceShared.GetLeaderboardKey(leaderboardType, timeFrame)
	local store = self:_getOrderedStore(key)

	local success, result = pcall(function()
		return store:GetSortedAsync(false, 100) -- Get top 100 to find rank
	end)

	if success and result then
		local rank = 1
		repeat
			local page = result:GetCurrentPage()
			for _, entry in ipairs(page) do
				if tonumber(entry.key) == userId then
					return rank
				end
				rank += 1
			end

			if result.IsFinished then
				break
			end
			result:AdvanceToNextPageAsync()
		until false
	end

	return nil -- Player not in top 100 or error occurred
end

function LeaderboardServiceServer.GetPlayersAroundRank(
	self: LeaderboardServiceServer,
	rank: number,
	leaderboardType: LeaderboardType,
	timeFrame: TimeFrame,
	range: number
): { LeaderboardEntry }
	-- Get a larger set and filter for the range
	local startRank = math.max(1, rank - range)
	local endRank = rank + range
	local count = endRank - startRank + 1

	local allEntries = self:GetTopPlayers(leaderboardType, timeFrame, math.min(count, 100))
	local entries: { LeaderboardEntry } = {}

	for _, entry in ipairs(allEntries) do
		if entry.Rank >= startRank and entry.Rank <= endRank then
			table.insert(entries, entry)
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
				else
					-- Fetch from Roblox API
					local success, result = pcall(function()
						return Players:GetNameFromUserIdAsync(userId)
					end)

					if success and result then
						self._usernameCache[userId] = result
						-- Refresh leaderboards to update usernames
						task.spawn(function()
							self:_refreshAllLeaderboards()
						end)
					else
						self._usernameCache[userId] = "Unknown"
						warn(`[LeaderboardService] Failed to fetch username for userId {userId}: {result}`)
					end
				end
			end

			self._isFetchingUsernames = false
		end
	end
end

return LeaderboardServiceServer :: LeaderboardServiceServer
