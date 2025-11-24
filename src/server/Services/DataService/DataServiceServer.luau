-- DataServiceServer.luau
-- Server-side data management using ProfileService and Replica

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local ProfileService = require(ServerScriptService.ServerPackages.Profileservice)
local DataServiceShared = require(ReplicatedStorage.Shared.Services.DataService.DataServiceShared)
local Replica = require(ReplicatedStorage.Packages.Replica.ReplicaServer)

-- Create the LocalData token (only needs to be done once)
local LocalDataToken = Replica.Token("LocalData")

type Profile = DataServiceShared.Profile
type PlayerStats = DataServiceShared.PlayerStats
type Replica = any

type DataServiceServer = {
	ProfileStore: any,
	Profiles: { [Player]: any },
	LoadedProfiles: { [Player]: Profile },
	PlayerReplicas: { [Player]: Replica },
	Initialize: (self: DataServiceServer) -> (),
	GetProfile: (self: DataServiceServer, player: Player) -> Profile?,
	GetReplica: (self: DataServiceServer, player: Player) -> Replica?,
	UpdateStat: (self: DataServiceServer, player: Player, statName: string, value: number) -> boolean,
	IncrementStat: (self: DataServiceServer, player: Player, statName: string, amount: number) -> boolean,
	AddPlayerPoints: (self: DataServiceServer, player: Player, amount: number) -> boolean,
	RecordWin: (self: DataServiceServer, player: Player) -> boolean,
	RecordLoss: (self: DataServiceServer, player: Player) -> boolean,
	RecordBloxx: (self: DataServiceServer, player: Player) -> boolean,
	RecordGlory: (self: DataServiceServer, player: Player) -> boolean,
	RecordDonation: (self: DataServiceServer, player: Player, amount: number) -> boolean,
	GetLeaderboardData: (self: DataServiceServer, player: Player, timeFrame: string) -> PlayerStats?,
	_CheckAndResetTimedStats: (self: DataServiceServer, profile: any) -> (),
	_UpdatePlaytime: (self: DataServiceServer) -> (),
	_CreatePlayerReplica: (self: DataServiceServer, player: Player, profile: any) -> Replica,
	_DestroyPlayerReplica: (self: DataServiceServer, player: Player) -> (),
}

local DataServiceServer: DataServiceServer = {
	ProfileStore = nil :: any?,
	Profiles = {},
	LoadedProfiles = {},
	PlayerReplicas = {},
}

local PROFILE_STORE_NAME = "PlayerData"
local PROFILE_STORE_VERSION = "v1"

-- Create a Replica for a player's data
function DataServiceServer._CreatePlayerReplica(self: DataServiceServer, player: Player, profile: any): Replica
	local replica = Replica.New({
		Token = LocalDataToken,
		Data = profile.Data,
		Tags = {
			Player = player.Name,
			UserId = player.UserId,
		},
	})

	-- Subscribe only this player to their data
	replica:Subscribe(player)

	self.PlayerReplicas[player] = replica
	print(`[DataService] Created LocalData replica for {player.Name}`)
	return replica
end

-- Destroy a player's replica
function DataServiceServer._DestroyPlayerReplica(self: DataServiceServer, player: Player)
	local replica = self.PlayerReplicas[player]
	if replica then
		replica:Destroy()
		self.PlayerReplicas[player] = nil
		print(`[DataService] Destroyed LocalData replica for {player.Name}`)
	end
end

function DataServiceServer.Initialize(self: DataServiceServer)
	-- Initialize ProfileStore
	self.ProfileStore = ProfileService.GetProfileStore(
		PROFILE_STORE_NAME,
		DataServiceShared.GetProfileTemplate()
	)

	-- Handle player joining
	Players.PlayerAdded:Connect(function(player)
		local profileKey = PROFILE_STORE_VERSION .. "_" .. tostring(player.UserId)
		local profile = self.ProfileStore:LoadProfileAsync(profileKey)

		if profile ~= nil then
			profile:AddUserId(player.UserId) -- GDPR compliance
			profile:Reconcile() -- Fill in missing data from template

			profile:ListenToRelease(function()
				self.Profiles[player] = nil
				self.LoadedProfiles[player] = nil
				self:_DestroyPlayerReplica(player)
				player:Kick("Your profile has been loaded in another server")
			end)

			if player:IsDescendantOf(Players) then
				self.Profiles[player] = profile
				self.LoadedProfiles[player] = profile.Data

				-- Check and reset timed stats if needed
				self:_CheckAndResetTimedStats(profile)

				-- Initialize session data
				profile.Data.SessionData.SessionStartTime = os.time()
				profile.Data.SessionData.LastSaveTime = os.time()

				print(`[DataService] Loaded profile for {player.Name}`)
				
				-- Create Replica for this player's data
				self:_CreatePlayerReplica(player, profile)
			else
				-- Player left before profile loaded
				profile:Release()
			end
		else
			-- Profile couldn't be loaded
			player:Kick("Failed to load your data. Please rejoin.")
		end
	end)

	-- Handle player leaving
	Players.PlayerRemoving:Connect(function(player)
		local profile = self.Profiles[player]
		if profile ~= nil then
			-- Save final playtime
			local sessionStart = profile.Data.SessionData.SessionStartTime
			local sessionTime = os.time() - sessionStart
			
			-- Update all time frames
			profile.Data.Stats.Lifetime.Playtime += sessionTime
			profile.Data.Stats.Monthly.Playtime += sessionTime
			profile.Data.Stats.Weekly.Playtime += sessionTime

			-- Destroy replica before releasing profile
			self:_DestroyPlayerReplica(player)

			profile:Release()
		end
	end)

	-- Auto-save and playtime tracking loop
	task.spawn(function()
		self:_UpdatePlaytime()
	end)

	print("[DataService] Server initialized with Replica")
end

function DataServiceServer._CheckAndResetTimedStats(self: DataServiceServer, profile: any)
	local data: Profile = profile.Data
	local currentTime = os.time()

	-- Check monthly reset
	if DataServiceShared.ShouldResetMonthly(data.Stats.Monthly.MonthTimestamp) then
		local defaultStats = DataServiceShared.GetProfileTemplate().Stats.Monthly
		data.Stats.Monthly = defaultStats
		data.Stats.Monthly.MonthTimestamp = currentTime
		print("[DataService] Reset monthly stats")
	end

	-- Check weekly reset
	if DataServiceShared.ShouldResetWeekly(data.Stats.Weekly.WeekTimestamp) then
		local defaultStats = DataServiceShared.GetProfileTemplate().Stats.Weekly
		data.Stats.Weekly = defaultStats
		data.Stats.Weekly.WeekTimestamp = currentTime
		print("[DataService] Reset weekly stats")
	end
end

function DataServiceServer._UpdatePlaytime(self: DataServiceServer)
	local TIME_CONSTANTS = DataServiceShared.GetTimeConstants()
	
	while true do
		task.wait(TIME_CONSTANTS.SAVE_INTERVAL)

		for player, profile in pairs(self.Profiles) do
			if profile and player:IsDescendantOf(Players) then
				local sessionStart = profile.Data.SessionData.SessionStartTime
				local lastSave = profile.Data.SessionData.LastSaveTime
				local timeSinceLastSave = os.time() - lastSave

				-- Update playtime for all timeframes
				profile.Data.Stats.Lifetime.Playtime += timeSinceLastSave
				profile.Data.Stats.Monthly.Playtime += timeSinceLastSave
				profile.Data.Stats.Weekly.Playtime += timeSinceLastSave

				profile.Data.SessionData.LastSaveTime = os.time()

				-- Check if timed stats need resetting
				self:_CheckAndResetTimedStats(profile)
			end
		end
	end
end

function DataServiceServer.GetProfile(self: DataServiceServer, player: Player): Profile?
	return self.LoadedProfiles[player]
end

function DataServiceServer.GetReplica(self: DataServiceServer, player: Player): Replica?
	return self.PlayerReplicas[player]
end

function DataServiceServer.UpdateStat(self: DataServiceServer, player: Player, statName: string, value: number): boolean
	local profile = self.Profiles[player]
	if not profile then
		return false
	end

	local data: Profile = profile.Data
	
	-- Update in all timeframes
	if data.Stats.Lifetime[statName] ~= nil then
		data.Stats.Lifetime[statName] = value
		data.Stats.Monthly[statName] = value
		data.Stats.Weekly[statName] = value
		return true
	end

	return false
end

function DataServiceServer.IncrementStat(self: DataServiceServer, player: Player, statName: string, amount: number): boolean
	local profile = self.Profiles[player]
	local replica = self.PlayerReplicas[player]
	
	if not profile or not replica then
		return false
	end

	local data: Profile = profile.Data
	
	-- Increment in all timeframes
	if data.Stats.Lifetime[statName] ~= nil then
		data.Stats.Lifetime[statName] += amount
		data.Stats.Monthly[statName] += amount
		data.Stats.Weekly[statName] += amount
		
		-- Update replica to notify client
		replica:Set({"Stats", "Lifetime", statName}, data.Stats.Lifetime[statName])
		replica:Set({"Stats", "Monthly", statName}, data.Stats.Monthly[statName])
		replica:Set({"Stats", "Weekly", statName}, data.Stats.Weekly[statName])
		
		return true
	end

	return false
end

function DataServiceServer.AddPlayerPoints(self: DataServiceServer, player: Player, amount: number): boolean
	local profile = self.Profiles[player]
	local replica = self.PlayerReplicas[player]
	
	if not profile or not replica then
		return false
	end

	local data: Profile = profile.Data
	
	-- Update player points
	data.Stats.Lifetime.PlayerPoints += amount
	data.Stats.Monthly.PlayerPoints += amount
	data.Stats.Weekly.PlayerPoints += amount

	-- Track lifetime earnings
	if amount > 0 then
		data.Stats.Lifetime.LifetimePlayerPointsEarned += amount
		data.Stats.Monthly.LifetimePlayerPointsEarned += amount
		data.Stats.Weekly.LifetimePlayerPointsEarned += amount
	end
	
	-- Update replica to notify client
	replica:Set({"Stats", "Lifetime", "PlayerPoints"}, data.Stats.Lifetime.PlayerPoints)
	replica:Set({"Stats", "Monthly", "PlayerPoints"}, data.Stats.Monthly.PlayerPoints)
	replica:Set({"Stats", "Weekly", "PlayerPoints"}, data.Stats.Weekly.PlayerPoints)
	
	if amount > 0 then
		replica:Set({"Stats", "Lifetime", "LifetimePlayerPointsEarned"}, data.Stats.Lifetime.LifetimePlayerPointsEarned)
		replica:Set({"Stats", "Monthly", "LifetimePlayerPointsEarned"}, data.Stats.Monthly.LifetimePlayerPointsEarned)
		replica:Set({"Stats", "Weekly", "LifetimePlayerPointsEarned"}, data.Stats.Weekly.LifetimePlayerPointsEarned)
	end

	return true
end

function DataServiceServer.RecordWin(self: DataServiceServer, player: Player): boolean
	local profile = self.Profiles[player]
	local replica = self.PlayerReplicas[player]
	
	if not profile or not replica then
		return false
	end

	local data: Profile = profile.Data
	
	-- Increment wins in all timeframes
	data.Stats.Lifetime.Wins += 1
	data.Stats.Monthly.Wins += 1
	data.Stats.Weekly.Wins += 1

	-- Increment win streak
	data.Stats.Lifetime.WinStreak += 1
	data.Stats.Monthly.WinStreak += 1
	data.Stats.Weekly.WinStreak += 1

	-- Update top streak if current is higher
	if data.Stats.Lifetime.WinStreak > data.Stats.Lifetime.TopWinStreak then
		data.Stats.Lifetime.TopWinStreak = data.Stats.Lifetime.WinStreak
	end
	if data.Stats.Monthly.WinStreak > data.Stats.Monthly.TopWinStreak then
		data.Stats.Monthly.TopWinStreak = data.Stats.Monthly.WinStreak
	end
	if data.Stats.Weekly.WinStreak > data.Stats.Weekly.TopWinStreak then
		data.Stats.Weekly.TopWinStreak = data.Stats.Weekly.WinStreak
	end
	
	-- Update replica to notify client
	replica:Set({"Stats", "Lifetime", "Wins"}, data.Stats.Lifetime.Wins)
	replica:Set({"Stats", "Monthly", "Wins"}, data.Stats.Monthly.Wins)
	replica:Set({"Stats", "Weekly", "Wins"}, data.Stats.Weekly.Wins)
	
	replica:Set({"Stats", "Lifetime", "WinStreak"}, data.Stats.Lifetime.WinStreak)
	replica:Set({"Stats", "Monthly", "WinStreak"}, data.Stats.Monthly.WinStreak)
	replica:Set({"Stats", "Weekly", "WinStreak"}, data.Stats.Weekly.WinStreak)
	
	replica:Set({"Stats", "Lifetime", "TopWinStreak"}, data.Stats.Lifetime.TopWinStreak)
	replica:Set({"Stats", "Monthly", "TopWinStreak"}, data.Stats.Monthly.TopWinStreak)
	replica:Set({"Stats", "Weekly", "TopWinStreak"}, data.Stats.Weekly.TopWinStreak)

	return true
end

function DataServiceServer.RecordLoss(self: DataServiceServer, player: Player): boolean
	local profile = self.Profiles[player]
	local replica = self.PlayerReplicas[player]
	
	if not profile or not replica then
		return false
	end

	local data: Profile = profile.Data
	
	-- Increment losses and reset win streak in all timeframes
	data.Stats.Lifetime.Losses += 1
	data.Stats.Monthly.Losses += 1
	data.Stats.Weekly.Losses += 1

	data.Stats.Lifetime.WinStreak = 0
	data.Stats.Monthly.WinStreak = 0
	data.Stats.Weekly.WinStreak = 0
	
	-- Update replica to notify client
	replica:Set({"Stats", "Lifetime", "Losses"}, data.Stats.Lifetime.Losses)
	replica:Set({"Stats", "Monthly", "Losses"}, data.Stats.Monthly.Losses)
	replica:Set({"Stats", "Weekly", "Losses"}, data.Stats.Weekly.Losses)
	
	replica:Set({"Stats", "Lifetime", "WinStreak"}, 0)
	replica:Set({"Stats", "Monthly", "WinStreak"}, 0)
	replica:Set({"Stats", "Weekly", "WinStreak"}, 0)

	return true
end

function DataServiceServer.RecordBloxx(self: DataServiceServer, player: Player): boolean
	return self:IncrementStat(player, "PlayersBloxxed", 1)
end

function DataServiceServer.RecordGlory(self: DataServiceServer, player: Player): boolean
	return self:IncrementStat(player, "Glory", 1)
end

function DataServiceServer.RecordDonation(self: DataServiceServer, player: Player, amount: number): boolean
	return self:IncrementStat(player, "AmountDonated", amount)
end

function DataServiceServer.GetLeaderboardData(self: DataServiceServer, player: Player, timeFrame: string): PlayerStats?
	local profile = self.LoadedProfiles[player]
	if not profile then
		return nil
	end

	if timeFrame == "Lifetime" then
		return DataServiceShared.CopyStats(profile.Stats.Lifetime)
	elseif timeFrame == "Monthly" then
		return DataServiceShared.CopyStats(profile.Stats.Monthly)
	elseif timeFrame == "Weekly" then
		return DataServiceShared.CopyStats(profile.Stats.Weekly)
	end

	return nil
end

return DataServiceServer :: DataServiceServer

