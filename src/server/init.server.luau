-- Server Initialization Script
local ServerScriptService = game:GetService("ServerScriptService")

print("[Server] Starting initialization...")

-- Initialize Data Service (ProfileService + Replica)
local DataServiceServer = require(ServerScriptService.Server.Services.DataService.DataServiceServer)
DataServiceServer:Initialize()

-- Initialize Leaderboard Service (OrderedDataStores + Replica)
local LeaderboardServiceServer =
	require(ServerScriptService.Server.Services.LeaderboardService.LeaderboardServiceServer)
LeaderboardServiceServer:Initialize()

-- Initialize Data-Leaderboard Integration
local DataLeaderboardIntegration = require(ServerScriptService.Server.Services.DataService.DataLeaderboardIntegration)
DataLeaderboardIntegration:Initialize()

-- Initialize Default Roblox Leaderboard
local DefaultLeaderboard = require(ServerScriptService.Server.Services.LeaderboardService.DefaultLeaderboard)
DefaultLeaderboard.Initialize()

print("[Server] All services initialized successfully with Replica!")
