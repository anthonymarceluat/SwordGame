-- DataLeaderboardIntegration.luau
-- Automatically updates leaderboards when player stats change

local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local DataServiceServer = require(ServerScriptService.Server.Services.DataService.DataServiceServer)
local LeaderboardServiceServer =
	require(ServerScriptService.Server.Services.LeaderboardService.LeaderboardServiceServer)

type DataLeaderboardIntegration = {
	_lastUpdates: { [number]: { [string]: number } },
	Initialize: (self: DataLeaderboardIntegration) -> (),
	UpdateLeaderboardsForPlayer: (self: DataLeaderboardIntegration, player: Player) -> (),
	_updatePlayerLeaderboard: (
		self: DataLeaderboardIntegration,
		userId: number,
		leaderboardType: string,
		timeFrame: string,
		value: number
	) -> (),
}

local DataLeaderboardIntegration: DataLeaderboardIntegration = {
	_lastUpdates = {},
}

function DataLeaderboardIntegration.Initialize(self: DataLeaderboardIntegration)
	-- Update leaderboards periodically for all players
	task.spawn(function()
		while true do
			task.wait(60) -- Update every 60 seconds

			for _, player in ipairs(Players:GetPlayers()) do
				self:UpdateLeaderboardsForPlayer(player)
			end
		end
	end)

	-- Update leaderboards when player leaves (final update)
	Players.PlayerRemoving:Connect(function(player)
		task.wait(1) -- Give time for profile to save
		self:UpdateLeaderboardsForPlayer(player)
		-- Cleanup cache
		self._lastUpdates[player.UserId] = nil
	end)

	print("[DataLeaderboardIntegration] Initialized")
end

function DataLeaderboardIntegration.UpdateLeaderboardsForPlayer(self: DataLeaderboardIntegration, player: Player)
	local profile = DataServiceServer:GetProfile(player)
	if not profile then
		return
	end

	local userId = player.UserId

	-- Update all timeframes for all leaderboard types
	for timeFrameName, timeFrameStats in pairs(profile.Stats) do
		-- Skip session data
		if timeFrameName == "Lifetime" or timeFrameName == "Monthly" or timeFrameName == "Weekly" then
			-- Update Wins
			self:_updatePlayerLeaderboard(userId, "Wins", timeFrameName, timeFrameStats.Wins)

			-- Update Glory
			self:_updatePlayerLeaderboard(userId, "Glory", timeFrameName, timeFrameStats.Glory)

			-- Update Bloxxes (kills)
			self:_updatePlayerLeaderboard(userId, "Bloxxes", timeFrameName, timeFrameStats.PlayersBloxxed)

			-- Update Donations
			self:_updatePlayerLeaderboard(userId, "Donations", timeFrameName, timeFrameStats.AmountDonated)

			-- Update Player Points Earned
			self:_updatePlayerLeaderboard(
				userId,
				"PlayerPointsEarned",
				timeFrameName,
				timeFrameStats.LifetimePlayerPointsEarned
			)
		end
	end
end

function DataLeaderboardIntegration._updatePlayerLeaderboard(
	self: DataLeaderboardIntegration,
	userId: number,
	leaderboardType: string,
	timeFrame: string,
	value: number
)
	-- Check if value has changed since last update
	if not self._lastUpdates[userId] then
		self._lastUpdates[userId] = {}
	end

	local key = leaderboardType .. "_" .. timeFrame
	local lastValue = self._lastUpdates[userId][key]

	if lastValue == value then
		return -- Skip update if value hasn't changed
	end

	-- Update cache and send update
	self._lastUpdates[userId][key] = value
	LeaderboardServiceServer:UpdatePlayerScore(userId, leaderboardType, timeFrame, value)
end

return DataLeaderboardIntegration :: DataLeaderboardIntegration
