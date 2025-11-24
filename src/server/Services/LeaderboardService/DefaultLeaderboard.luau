-- DefaultLeaderboard.luau
-- Creates and manages the default Roblox leaderboard

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local DataServiceServer = require(ServerScriptService.Server.Services.DataService.DataServiceServer)

local DefaultLeaderboard = {}

function DefaultLeaderboard.Initialize()
	-- Setup leaderboard for existing players
	for _, player in ipairs(Players:GetPlayers()) do
		DefaultLeaderboard.SetupPlayerLeaderboard(player)
	end
	
	-- Setup leaderboard for new players
	Players.PlayerAdded:Connect(function(player)
		DefaultLeaderboard.SetupPlayerLeaderboard(player)
	end)
	
	-- Update all leaderboards periodically
	task.spawn(function()
		while true do
			task.wait(2) -- Update every 2 seconds
			DefaultLeaderboard.UpdateAllLeaderboards()
		end
	end)
	
	print("[DefaultLeaderboard] Initialized")
end

function DefaultLeaderboard.SetupPlayerLeaderboard(player: Player)
	-- Wait a moment for profile to load
	task.wait(0.5)
	
	local profile = DataServiceServer:GetProfile(player)
	if not profile then
		-- Try again after a delay
		task.delay(2, function()
			DefaultLeaderboard.SetupPlayerLeaderboard(player)
		end)
		return
	end
	
	-- Create leaderstats folder
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	
	-- Create stat values
	local points = Instance.new("IntValue")
	points.Name = "Points"
	points.Value = profile.Stats.Lifetime.PlayerPoints
	points.Parent = leaderstats
	
	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Value = profile.Stats.Lifetime.Wins
	wins.Parent = leaderstats
	
	local losses = Instance.new("IntValue")
	losses.Name = "Losses"
	losses.Value = profile.Stats.Lifetime.Losses
	losses.Parent = leaderstats
	
	local winStreak = Instance.new("IntValue")
	winStreak.Name = "Win Streak"
	winStreak.Value = profile.Stats.Lifetime.WinStreak
	winStreak.Parent = leaderstats
	
	-- Attach to player
	leaderstats.Parent = player
	
	print(`[DefaultLeaderboard] Setup leaderboard for {player.Name}`)
end

function DefaultLeaderboard.UpdateAllLeaderboards()
	for _, player in ipairs(Players:GetPlayers()) do
		DefaultLeaderboard.UpdatePlayerLeaderboard(player)
	end
end

function DefaultLeaderboard.UpdatePlayerLeaderboard(player: Player)
	local profile = DataServiceServer:GetProfile(player)
	if not profile then
		return
	end
	
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		return
	end
	
	-- Update values
	local points = leaderstats:FindFirstChild("Points") :: IntValue?
	if points then
		points.Value = profile.Stats.Lifetime.PlayerPoints
	end
	
	local wins = leaderstats:FindFirstChild("Wins") :: IntValue?
	if wins then
		wins.Value = profile.Stats.Lifetime.Wins
	end
	
	local losses = leaderstats:FindFirstChild("Losses") :: IntValue?
	if losses then
		losses.Value = profile.Stats.Lifetime.Losses
	end
	
	local winStreak = leaderstats:FindFirstChild("Win Streak") :: IntValue?
	if winStreak then
		winStreak.Value = profile.Stats.Lifetime.WinStreak
	end
end

return DefaultLeaderboard

