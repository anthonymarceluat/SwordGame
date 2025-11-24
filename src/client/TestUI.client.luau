-- TestUI.client.luau
-- Creates a simple UI for testing data persistence

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataServiceClient = require(ReplicatedStorage.Shared.Services.DataService.DataServiceClient)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Wait for DataService to initialize
task.wait(1)

-- Create ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "DataTestUI"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

-- Create main frame
local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.fromOffset(300, 550)
mainFrame.Position = UDim2.new(0, 10, 0.5, -275)
mainFrame.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
mainFrame.BorderSizePixel = 2
mainFrame.BorderColor3 = Color3.fromRGB(100, 100, 100)
mainFrame.Parent = screenGui

-- Add UI corner
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = mainFrame

-- Title
local title = Instance.new("TextLabel")
title.Name = "Title"
title.Size = UDim2.new(1, -20, 0, 40)
title.Position = UDim2.fromOffset(10, 10)
title.BackgroundTransparency = 1
title.Text = "Data Test Panel"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextSize = 20
title.Font = Enum.Font.GothamBold
title.Parent = mainFrame

-- Stats display
local statsDisplay = Instance.new("TextLabel")
statsDisplay.Name = "StatsDisplay"
statsDisplay.Size = UDim2.new(1, -20, 0, 120)
statsDisplay.Position = UDim2.fromOffset(10, 60)
statsDisplay.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
statsDisplay.BorderSizePixel = 0
statsDisplay.Text = "Loading stats..."
statsDisplay.TextColor3 = Color3.fromRGB(255, 255, 255)
statsDisplay.TextSize = 14
statsDisplay.Font = Enum.Font.Code
statsDisplay.TextXAlignment = Enum.TextXAlignment.Left
statsDisplay.TextYAlignment = Enum.TextYAlignment.Top
statsDisplay.Parent = mainFrame

local statsCorner = Instance.new("UICorner")
statsCorner.CornerRadius = UDim.new(0, 4)
statsCorner.Parent = statsDisplay

local statsPadding = Instance.new("UIPadding")
statsPadding.PaddingTop = UDim.new(0, 5)
statsPadding.PaddingLeft = UDim.new(0, 5)
statsPadding.PaddingRight = UDim.new(0, 5)
statsPadding.Parent = statsDisplay

-- Helper function to create buttons
local function createButton(name: string, text: string, position: UDim2, onClick: () -> ())
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(1, -20, 0, 35)
	button.Position = position
	button.BackgroundColor3 = Color3.fromRGB(60, 150, 220)
	button.BorderSizePixel = 0
	button.Text = text
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.TextSize = 14
	button.Font = Enum.Font.GothamBold
	button.Parent = mainFrame

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 4)
	btnCorner.Parent = button

	-- Hover effect
	button.MouseEnter:Connect(function()
		button.BackgroundColor3 = Color3.fromRGB(80, 170, 240)
	end)

	button.MouseLeave:Connect(function()
		button.BackgroundColor3 = Color3.fromRGB(60, 150, 220)
	end)

	button.MouseButton1Click:Connect(onClick)

	return button
end

-- Update stats display
local function updateStatsDisplay()
	local profile = DataServiceClient:GetProfile()
	if profile then
		local stats = profile.Stats.Lifetime
		local displayText = string.format(
			"Points: %d | Wins: %d | Losses: %d\nBloxxed: %d | Glory: %d\nWin Streak: %d (Top: %d)",
			stats.PlayerPoints,
			stats.Wins,
			stats.Losses,
			stats.PlayersBloxxed,
			stats.Glory,
			stats.WinStreak,
			stats.TopWinStreak
		)
		statsDisplay.Text = displayText
	else
		statsDisplay.Text = "Profile not loaded yet..."
	end
end

-- Listen for data changes
DataServiceClient:OnDataChanged(function(statName, newValue, oldValue)
	print(`[TestUI] Stat changed: {statName} from {oldValue} to {newValue}`)
	updateStatsDisplay()
end)

-- Initial update
task.delay(1, updateStatsDisplay)

-- Create buttons
local yOffset = 190

-- Note: GlobalLeaderboards are now in-world boards (always visible in the game world)
-- No toggle button needed

createButton("AddPointsBtn", "+ 10 Points", UDim2.fromOffset(10, yOffset), function()
	DataServiceClient:AddPlayerPoints(10)
	print("[TestUI] Added 10 points")
end)

createButton("RemovePointsBtn", "- 5 Points", UDim2.fromOffset(10, yOffset + 40), function()
	DataServiceClient:AddPlayerPoints(-5)
	print("[TestUI] Removed 5 points")
end)

createButton("RecordWinBtn", "Record Win", UDim2.fromOffset(10, yOffset + 80), function()
	DataServiceClient:RecordWin()
	print("[TestUI] Recorded win")
end)

createButton("RecordLossBtn", "Record Loss", UDim2.fromOffset(10, yOffset + 120), function()
	DataServiceClient:RecordLoss()
	print("[TestUI] Recorded loss")
end)

createButton("RecordBloxxBtn", "Record Bloxx", UDim2.fromOffset(10, yOffset + 160), function()
	DataServiceClient:RecordBloxx()
	print("[TestUI] Recorded bloxx")
end)

createButton("RecordGloryBtn", "Record Glory", UDim2.fromOffset(10, yOffset + 200), function()
	DataServiceClient:RecordGlory()
	print("[TestUI] Recorded glory")
end)

-- Auto-refresh stats every 2 seconds
task.spawn(function()
	while true do
		task.wait(2)
		updateStatsDisplay()
	end
end)

print("[TestUI] Data test UI initialized")
