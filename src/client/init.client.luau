-- Client Initialization Script
local ReplicatedStorage = game:GetService("ReplicatedStorage")

print("[Client] Starting initialization...")

-- Initialize Replica Storage (manages client-side replicas)
local ReplicaStorage = require(ReplicatedStorage.Shared.ReplicaStorage)
ReplicaStorage:Init()

-- Initialize Data Service Client (uses LocalData replica)
local DataServiceClient = require(ReplicatedStorage.Shared.Services.DataService.DataServiceClient)
DataServiceClient:Initialize()

-- Initialize Leaderboard Service Client (uses Leaderboards replica)
local LeaderboardServiceClient = require(ReplicatedStorage.Shared.Services.LeaderboardService.LeaderboardServiceClient)
LeaderboardServiceClient:Initialize()

-- Wait for replicas to be ready before initializing UI
task.spawn(function()
	ReplicaStorage:WaitForReady()
	
	-- Initialize Global Leaderboards UI
	local GlobalLeaderboards = require(ReplicatedStorage.Shared.UI.GlobalLeaderboards)
	GlobalLeaderboards:Initialize()
	
	print("[Client] All services initialized successfully with Replica!")
end)
