-- DataServiceClient.luau
-- Client-side data access using Replica

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataServiceShared = require(script.Parent.DataServiceShared)
local ReplicaStorage = require(ReplicatedStorage.Shared.ReplicaStorage)

type Profile = DataServiceShared.Profile
type PlayerStats = DataServiceShared.PlayerStats
type Replica = any

export type DataChangedCallback = (statName: string, newValue: number, oldValue: number) -> ()

type DataServiceClient = {
	_localDataReplica: Replica?,
	_dataChangedCallbacks: { DataChangedCallback },
	_initialized: boolean,
	Initialize: (self: DataServiceClient) -> (),
	GetProfile: (self: DataServiceClient) -> Profile?,
	GetReplica: (self: DataServiceClient) -> Replica?,
	GetStat: (self: DataServiceClient, timeFrame: string, statName: string) -> number?,
	GetLifetimeStat: (self: DataServiceClient, statName: string) -> number?,
	GetMonthlyStat: (self: DataServiceClient, statName: string) -> number?,
	GetWeeklyStat: (self: DataServiceClient, statName: string) -> number?,
	OnDataChanged: (self: DataServiceClient, callback: DataChangedCallback) -> (),
	OnStatChanged: (self: DataServiceClient, statPath: { string }, callback: (newValue: any, oldValue: any) -> ()) -> any,
}

local DataServiceClient: DataServiceClient = {
	_localDataReplica = nil,
	_dataChangedCallbacks = {},
	_initialized = false,
}

function DataServiceClient.Initialize(self: DataServiceClient)
	if self._initialized then
		return
	end

	print("[DataService] Client initializing...")
	self._initialized = true

	-- Initialize ReplicaStorage if not already done
	ReplicaStorage:Init()

	-- Wait for and get the LocalData replica
	task.spawn(function()
		self._localDataReplica = ReplicaStorage:Retrieve("LocalData")
		print("[DataService] LocalData replica retrieved")

		-- Listen for any changes to stats
		self._localDataReplica:OnChange(function(action, path, newValue, oldValue)
			if action == "Set" and path and #path >= 3 and path[1] == "Stats" then
				-- This is a stat change: path = {"Stats", "Lifetime"/"Monthly"/"Weekly", "StatName"}
				local statName = path[3]
				if typeof(newValue) == "number" and typeof(oldValue) == "number" then
					for _, callback in ipairs(self._dataChangedCallbacks) do
						task.spawn(callback, statName, newValue, oldValue)
					end
				end
			end
		end)
	end)

	print("[DataService] Client initialized with Replica")
end

function DataServiceClient.GetProfile(self: DataServiceClient): Profile?
	if not self._initialized then
		self:Initialize()
	end

	if not self._localDataReplica then
		-- Wait for replica
		self._localDataReplica = ReplicaStorage:Retrieve("LocalData")
	end

	return self._localDataReplica and self._localDataReplica.Data or nil
end

function DataServiceClient.GetReplica(self: DataServiceClient): Replica?
	if not self._initialized then
		self:Initialize()
	end

	if not self._localDataReplica then
		-- Wait for replica
		self._localDataReplica = ReplicaStorage:Retrieve("LocalData")
	end

	return self._localDataReplica
end

function DataServiceClient.GetStat(self: DataServiceClient, timeFrame: string, statName: string): number?
	local profile = self:GetProfile()
	if not profile then
		return nil
	end

	local stats = nil
	if timeFrame == "Lifetime" then
		stats = profile.Stats.Lifetime
	elseif timeFrame == "Monthly" then
		stats = profile.Stats.Monthly
	elseif timeFrame == "Weekly" then
		stats = profile.Stats.Weekly
	end

	if stats and stats[statName] ~= nil then
		return stats[statName]
	end

	return nil
end

function DataServiceClient.GetLifetimeStat(self: DataServiceClient, statName: string): number?
	return self:GetStat("Lifetime", statName)
end

function DataServiceClient.GetMonthlyStat(self: DataServiceClient, statName: string): number?
	return self:GetStat("Monthly", statName)
end

function DataServiceClient.GetWeeklyStat(self: DataServiceClient, statName: string): number?
	return self:GetStat("Weekly", statName)
end

function DataServiceClient.OnDataChanged(self: DataServiceClient, callback: DataChangedCallback)
	table.insert(self._dataChangedCallbacks, callback)
end

-- Listen for changes to a specific stat path
function DataServiceClient.OnStatChanged(
	self: DataServiceClient,
	statPath: { string },
	callback: (newValue: any, oldValue: any) -> ()
): any
	if not self._initialized then
		self:Initialize()
	end

	-- Wait for replica if needed
	if not self._localDataReplica then
		task.spawn(function()
			self._localDataReplica = ReplicaStorage:Retrieve("LocalData")
			return self._localDataReplica:OnSet(statPath, callback)
		end)
		return nil
	end

	return self._localDataReplica:OnSet(statPath, callback)
end

return DataServiceClient :: DataServiceClient
