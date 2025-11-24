-- LeaderboardServiceClient.luau
-- Client-side leaderboard access using Replica

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LeaderboardServiceShared = require(script.Parent.LeaderboardServiceShared)
local ReplicaStorage = require(ReplicatedStorage.Shared.ReplicaStorage)

type LeaderboardEntry = LeaderboardServiceShared.LeaderboardEntry
type LeaderboardType = LeaderboardServiceShared.LeaderboardType
type TimeFrame = LeaderboardServiceShared.TimeFrame
type Replica = any

type DataChangedCallback = (leaderboardType: LeaderboardType, timeFrame: TimeFrame, data: { LeaderboardEntry }) -> ()

type LeaderboardServiceClient = {
	_leaderboardReplica: Replica?,
	_dataChangedCallbacks: { DataChangedCallback },
	_initialized: boolean,
	Initialize: (self: LeaderboardServiceClient) -> (),
	GetTopPlayers: (
		self: LeaderboardServiceClient,
		leaderboardType: LeaderboardType,
		timeFrame: TimeFrame,
		count: number?
	) -> { LeaderboardEntry }?,
	GetReplica: (self: LeaderboardServiceClient) -> Replica?,
	OnLeaderboardChanged: (self: LeaderboardServiceClient, callback: DataChangedCallback) -> (),
	OnSpecificLeaderboardChanged: (
		self: LeaderboardServiceClient,
		leaderboardType: LeaderboardType,
		timeFrame: TimeFrame,
		callback: (data: { LeaderboardEntry }) -> ()
	) -> any,
}

local LeaderboardServiceClient: LeaderboardServiceClient = {
	_leaderboardReplica = nil,
	_dataChangedCallbacks = {},
	_initialized = false,
}

function LeaderboardServiceClient.Initialize(self: LeaderboardServiceClient)
	if self._initialized then
		return
	end

	print("[LeaderboardService] Client initializing...")
	self._initialized = true

	-- Initialize ReplicaStorage if not already done
	ReplicaStorage:Init()

	-- Wait for and get the Leaderboards replica
	task.spawn(function()
		self._leaderboardReplica = ReplicaStorage:Retrieve("Leaderboards")
		print("[LeaderboardService] Leaderboards replica retrieved")

		-- Listen for any changes to leaderboards
		self._leaderboardReplica:OnChange(function(action, path, newValue, _oldValue)
			if action == "Set" and path and #path == 2 then
				-- This is a leaderboard update: path = {"LeaderboardType", "TimeFrame"}
				local leaderboardType = path[1]
				local timeFrame = path[2]

				for _, callback in ipairs(self._dataChangedCallbacks) do
					task.spawn(callback, leaderboardType, timeFrame, newValue)
				end
			end
		end)
	end)

	print("[LeaderboardService] Client initialized with Replica")
end

function LeaderboardServiceClient.GetTopPlayers(
	self: LeaderboardServiceClient,
	leaderboardType: LeaderboardType,
	timeFrame: TimeFrame,
	count: number?
): { LeaderboardEntry }?
	if not self._initialized then
		self:Initialize()
	end

	if not self._leaderboardReplica then
		-- Wait for replica
		self._leaderboardReplica = ReplicaStorage:Retrieve("Leaderboards")
	end

	if not self._leaderboardReplica then
		return nil
	end

	-- Get data from replica
	local data = self._leaderboardReplica.Data[leaderboardType]
	if not data then
		return {}
	end

	local timeFrameData = data[timeFrame]
	if not timeFrameData then
		return {}
	end

	-- Return limited count if specified
	if count and count < #timeFrameData then
		local result = {}
		for i = 1, math.min(count, #timeFrameData) do
			table.insert(result, timeFrameData[i])
		end
		return result
	end

	return timeFrameData
end

function LeaderboardServiceClient.GetReplica(self: LeaderboardServiceClient): Replica?
	if not self._initialized then
		self:Initialize()
	end

	if not self._leaderboardReplica then
		-- Wait for replica
		self._leaderboardReplica = ReplicaStorage:Retrieve("Leaderboards")
	end

	return self._leaderboardReplica
end

function LeaderboardServiceClient.OnLeaderboardChanged(self: LeaderboardServiceClient, callback: DataChangedCallback)
	table.insert(self._dataChangedCallbacks, callback)
end

-- Listen for changes to a specific leaderboard
function LeaderboardServiceClient.OnSpecificLeaderboardChanged(
	self: LeaderboardServiceClient,
	leaderboardType: LeaderboardType,
	timeFrame: TimeFrame,
	callback: (data: { LeaderboardEntry }) -> ()
): any
	if not self._initialized then
		self:Initialize()
	end

	-- Wait for replica if needed
	if not self._leaderboardReplica then
		task.spawn(function()
			self._leaderboardReplica = ReplicaStorage:Retrieve("Leaderboards")
			return self._leaderboardReplica:OnSet({ leaderboardType, timeFrame }, callback)
		end)
		return nil
	end

	return self._leaderboardReplica:OnSet({ leaderboardType, timeFrame }, callback)
end

return LeaderboardServiceClient :: LeaderboardServiceClient
