-- GlobalLeaderboards In-World Module
-- Manages in-world leaderboard boards (SurfaceGui on physical parts)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LeaderboardInformation = require(script.Information)
local ScreenObject = require(script.ScreenObject)
local LeaderboardServiceClient = require(ReplicatedStorage.Shared.Services.LeaderboardService.LeaderboardServiceClient)

type LeaderboardScreenObject = ScreenObject.LeaderboardScreenObject

type BoardData = {
	BoardPart: BasePart,
	SurfaceGui: SurfaceGui,
	TabsContainer: Frame,
	ScreensContainer: Frame,
	Screens: { [string]: LeaderboardScreenObject },
	CurrentScreen: string,
}

type GlobalLeaderboards = {
	_initialized: boolean,
	_boards: { BoardData },
	_leaderboardBoards: Folder?,
	Initialize: (self: GlobalLeaderboards) -> (),
	_setupBoard: (self: GlobalLeaderboards, boardPart: Part) -> BoardData?,
	_createTab: (self: GlobalLeaderboards, boardData: BoardData, pageName: string) -> (),
	_setupTimeFrameButtons: (self: GlobalLeaderboards, screen: LeaderboardScreenObject) -> (),
	_loadLeaderboardData: (self: GlobalLeaderboards) -> (),
	_switchToScreen: (self: GlobalLeaderboards, boardData: BoardData, pageName: string) -> (),
}

local GlobalLeaderboards = {
	_initialized = false,
	_boards = {},
	_leaderboardBoards = nil,
}

function GlobalLeaderboards.Initialize(self: GlobalLeaderboards)
	if self._initialized then
		warn("[GlobalLeaderboards] Already initialized")
		return
	end

	print("[GlobalLeaderboards] Starting initialization...")

	-- Find leaderboard boards in the workspace
	-- Expected structure: Workspace.LeaderboardBoards (folder containing Parts)
	-- SurfaceGuis will be created client-side in PlayerGui and adornee'd to these parts
	local leaderboardBoards = Workspace:WaitForChild("LeaderboardBoards", 5)

	if not leaderboardBoards then
		warn("[GlobalLeaderboards] LeaderboardBoards folder not found in Workspace")
		warn(
			"[GlobalLeaderboards] Create a folder called 'LeaderboardBoards' in Workspace with Parts for each leaderboard"
		)
		return
	end

	self._leaderboardBoards = leaderboardBoards

	-- Find the Template Frame - this is the entire leaderboard UI structure
	-- that will be cloned onto each physical board's SurfaceGui
	local screenObjectModule = script:FindFirstChild("ScreenObject")
	if not screenObjectModule or not screenObjectModule:IsA("ModuleScript") then
		warn("[GlobalLeaderboards] ScreenObject ModuleScript not found")
		return
	end

	-- Template is the complete Frame with all UI elements
	local templateFrame = screenObjectModule:FindFirstChild("Template")
	if not templateFrame or not templateFrame:IsA("Frame") then
		warn("[GlobalLeaderboards] Template (Frame) not found in ScreenObject module")
		warn("[GlobalLeaderboards] Expected: ScreenObject (ModuleScript) > Template (Frame)")
		return
	end

	-- Player entry template is nested inside: Template > Players > Template (if it exists)
	local playersContainer = templateFrame:FindFirstChild("Players")
	if not playersContainer then
		warn("[GlobalLeaderboards] Players container not found in Template")
	end

	local playerTemplate = nil
	if playersContainer then
		playerTemplate = playersContainer:FindFirstChild("Template")
		if playerTemplate then
			print("[GlobalLeaderboards] Found player entry template")
		else
			print("[GlobalLeaderboards] No player entry template found - will create entries programmatically")
		end
	end

	-- Setup ScreenObject with templates (playerTemplate can be nil)
	ScreenObject.SetTemplates(templateFrame, playerTemplate)

	-- Setup each board found in the LeaderboardBoards folder
	-- Each physical board will show ALL leaderboard types with tabs to switch between them
	for _, child in ipairs(leaderboardBoards:GetChildren()) do
		if child:IsA("BasePart") then
			local boardName = child.Name
			local boardData = self:_setupBoard(child)
			if boardData then
				table.insert(self._boards, boardData)
				print(`[GlobalLeaderboards] Setup board: {boardName}`)
			end
		end
	end

	-- Load leaderboard data
	self:_loadLeaderboardData()

	self._initialized = true

	print(`[GlobalLeaderboards] Initialized successfully with {#self._boards} boards`)
end

-- Setup a single leaderboard board (Part with SurfaceGui)
-- Each board shows ALL leaderboard types with tabs to switch between them
function GlobalLeaderboards._setupBoard(self: GlobalLeaderboards, boardPart: Part): BoardData?
	-- Create SurfaceGui in PlayerGui (client-side, created from StarterPlayerScripts context)
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	-- Check if SurfaceGui already exists for this board (in case of re-initialization)
	local surfaceGuiName = `LeaderboardSurfaceGui_{boardPart.Name}`
	local surfaceGui = playerGui:FindFirstChild(surfaceGuiName)

	if not surfaceGui then
		-- Create new SurfaceGui
		surfaceGui = Instance.new("SurfaceGui")
		surfaceGui.Name = surfaceGuiName
		surfaceGui.Adornee = boardPart
		surfaceGui.Face = Enum.NormalId.Front
		surfaceGui.LightInfluence = 0
		surfaceGui.ResetOnSpawn = false
		surfaceGui.Parent = playerGui
		print(`[GlobalLeaderboards] Created SurfaceGui for board: {boardPart.Name}`)
	else
		-- Clear existing content if re-initializing
		surfaceGui:ClearAllChildren()
	end

	-- Create main container frame
	local mainFrame = Instance.new("Frame")
	mainFrame.Name = "MainContainer"
	mainFrame.Size = UDim2.fromScale(1, 1)
	mainFrame.Position = UDim2.fromScale(0, 0)
	mainFrame.AnchorPoint = Vector2.new(0, 0)
	mainFrame.BackgroundTransparency = 1
	mainFrame.ClipsDescendants = false
	mainFrame.Parent = surfaceGui

	-- Create tabs container at the top
	local tabsContainer = Instance.new("Frame")
	tabsContainer.Name = "Tabs"
	tabsContainer.Size = UDim2.new(1, 0, 0, 80)
	tabsContainer.Position = UDim2.fromScale(0, 0)
	tabsContainer.AnchorPoint = Vector2.new(0, 0)
	tabsContainer.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	tabsContainer.BackgroundTransparency = 0.5
	tabsContainer.BorderSizePixel = 0
	tabsContainer.ZIndex = 2 -- Ensure tabs are on top
	tabsContainer.Parent = mainFrame

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabLayout.Padding = UDim.new(0, 10)
	tabLayout.Parent = tabsContainer

	-- Create screens container (holds all leaderboard screens)
	local screensContainer = Instance.new("Frame")
	screensContainer.Name = "Screens"
	screensContainer.Size = UDim2.new(1, 0, 1, -80) -- Full width, full height minus tab height
	screensContainer.Position = UDim2.fromOffset(0, 80) -- Start below tabs (80px down)
	screensContainer.AnchorPoint = Vector2.new(0, 0) -- Top-left anchor
	screensContainer.BackgroundTransparency = 1
	screensContainer.BorderSizePixel = 0
	screensContainer.ClipsDescendants = false -- Allow content to be visible
	screensContainer.Parent = mainFrame

	-- Create board data structure
	local boardData: BoardData = {
		BoardPart = boardPart,
		SurfaceGui = surfaceGui,
		TabsContainer = tabsContainer,
		ScreensContainer = screensContainer,
		Screens = {},
		CurrentScreen = "",
	}

	-- Create a screen for each leaderboard type
	for _, pageName in ipairs(LeaderboardInformation.AllPages) do
		local screen = ScreenObject.New(pageName, screensContainer, boardPart)
		if screen then
			boardData.Screens[pageName] = screen
			-- Setup time frame buttons for this screen
			self:_setupTimeFrameButtons(screen)
			-- Hide initially
			screen.Frame.Visible = false

			-- Debug: Print screen frame properties
			print(`[GlobalLeaderboards] Created screen: {pageName}`)
			print(`  Position: {screen.Frame.Position}`)
			print(`  Size: {screen.Frame.Size}`)
			print(`  AnchorPoint: {screen.Frame.AnchorPoint}`)
		end

		-- Create tab button for this page
		self:_createTab(boardData, pageName)
	end

	-- Show the first screen by default
	local defaultPage = LeaderboardInformation.AllPages[1] or "Donations"
	self:_switchToScreen(boardData, defaultPage)

	return boardData
end

-- Create a tab button for a leaderboard page
function GlobalLeaderboards._createTab(self: GlobalLeaderboards, boardData: BoardData, pageName: string)
	-- Create tab button
	local tabButton = Instance.new("TextButton")
	tabButton.Name = pageName
	tabButton.Size = UDim2.fromOffset(150, 60)
	tabButton.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	tabButton.BackgroundTransparency = 0.3
	tabButton.BorderSizePixel = 0
	tabButton.Text = pageName
	tabButton.TextColor3 = Color3.new(1, 1, 1)
	tabButton.TextSize = 18
	tabButton.Font = Enum.Font.GothamBold
	tabButton.AutoButtonColor = true
	tabButton.Parent = boardData.TabsContainer

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = tabButton

	-- Connect click event
	tabButton.MouseButton1Click:Connect(function()
		self:_switchToScreen(boardData, pageName)
	end)
end

-- Switch to a different leaderboard screen
function GlobalLeaderboards._switchToScreen(_self: GlobalLeaderboards, boardData: BoardData, pageName: string)
	if boardData.CurrentScreen == pageName then
		return
	end

	print(`[GlobalLeaderboards] Switching to screen: {pageName}`)

	-- Hide all screens
	for _, screen in pairs(boardData.Screens) do
		screen.Frame.Visible = false
	end

	-- Show the selected screen
	local selectedScreen = boardData.Screens[pageName]
	if selectedScreen then
		selectedScreen.Frame.Visible = true
		boardData.CurrentScreen = pageName

		-- Refresh display from stored data
		local currentTimeFrame = selectedScreen.CurrentTimeFrame
		if
			selectedScreen.AllLeaderboardData[pageName]
			and selectedScreen.AllLeaderboardData[pageName][currentTimeFrame]
		then
			ScreenObject.SetPlayers(selectedScreen, selectedScreen.AllLeaderboardData[pageName][currentTimeFrame])
			print(`[GlobalLeaderboards] Refreshed display for {pageName} {currentTimeFrame}`)
		end

		-- Update tab button visuals
		for _, tab in ipairs(boardData.TabsContainer:GetChildren()) do
			if tab:IsA("TextButton") then
				if tab.Name == pageName then
					tab.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
					tab.TextColor3 = Color3.new(1, 1, 1)
				else
					tab.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
					tab.TextColor3 = Color3.new(0.7, 0.7, 0.7)
				end
			end
		end
	end
end

function GlobalLeaderboards._setupTimeFrameButtons(_self: GlobalLeaderboards, screen: LeaderboardScreenObject)
	local optionFrame = screen.OptionFrame
	if not optionFrame then
		warn("[GlobalLeaderboards] No OptionFrame found for screen:", screen.Title)
		return
	end

	print(`[GlobalLeaderboards] ========== Setting up time frame buttons for {screen.Title} ==========`)
	print(`[GlobalLeaderboards] OptionFrame found: {optionFrame:GetFullName()}`)

	-- Debug: Print all children of optionFrame
	local children = optionFrame:GetChildren()
	print(`[GlobalLeaderboards] OptionFrame has {#children} children:`)
	for i, child in ipairs(children) do
		print(`[GlobalLeaderboards]   [{i}] {child.Name} ({child.ClassName})`)
		-- Check if child has a ClickListener
		local clickListener = child:FindFirstChild("ClickListener")
		if clickListener then
			print(`[GlobalLeaderboards]       └─ Has ClickListener: {clickListener.ClassName}`)
		end
		-- Print all descendants for debugging
		for _, descendant in ipairs(child:GetDescendants()) do
			if descendant:IsA("TextButton") or descendant:IsA("ImageButton") then
				print(
					`[GlobalLeaderboards]       └─ Contains clickable: {descendant.Name} ({descendant.ClassName})`
				)
			end
		end
	end

	-- Find all time frame buttons
	local buttonCount = 0
	for _, child in ipairs(optionFrame:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextButton") or child:IsA("ImageButton") then
			local timeFrame = child.Name
			table.insert(screen.OptionButtons, child)

			-- Check for ClickListener child first, or use the button itself if it's a clickable type
			local clickListener = child:FindFirstChild("ClickListener")
			if not clickListener and (child:IsA("TextButton") or child:IsA("ImageButton")) then
				clickListener = child
			end

			-- Connect click event for both TextButton and ImageButton
			if clickListener and (clickListener:IsA("TextButton") or clickListener:IsA("ImageButton")) then
				buttonCount += 1
				print(
					`[GlobalLeaderboards]   ✓ [{buttonCount}] Connected click listener for: {timeFrame} ({clickListener.ClassName})`
				)
				clickListener.MouseButton1Click:Connect(function()
					print(`[GlobalLeaderboards] ========== 🖱️ BUTTON CLICKED: {timeFrame} ==========`)
					print(`[GlobalLeaderboards] Screen: {screen.Title}`)
					print(`[GlobalLeaderboards] Current TimeFrame: {screen.CurrentTimeFrame}`)
					ScreenObject.SwitchTimeFrame(screen, timeFrame)
				end)
			else
				warn(`[GlobalLeaderboards]   ✗ No valid click listener found for: {timeFrame}`)
				if child:FindFirstChild("ClickListener") then
					warn(
						`[GlobalLeaderboards]       Found ClickListener but wrong type: {child:FindFirstChild(
							"ClickListener"
						).ClassName}`
					)
				end
			end
		else
			-- Debug: Print skipped children
			print(`[GlobalLeaderboards]   ⊘ Skipped child (wrong type): {child.Name} ({child.ClassName})`)
		end
	end

	print(`[GlobalLeaderboards] Total buttons connected: {buttonCount}`)
	print(`[GlobalLeaderboards] ==========================================================`)

	-- Handle dynamically added buttons
	optionFrame.ChildAdded:Connect(function(child)
		if child:IsA("Frame") or child:IsA("TextButton") or child:IsA("ImageButton") then
			local timeFrame = child.Name
			table.insert(screen.OptionButtons, child)

			-- Check for ClickListener child first, or use the button itself if it's a clickable type
			local clickListener = child:FindFirstChild("ClickListener")
			if not clickListener and (child:IsA("TextButton") or child:IsA("ImageButton")) then
				clickListener = child
			end

			-- Connect click event for both TextButton and ImageButton
			if clickListener and (clickListener:IsA("TextButton") or clickListener:IsA("ImageButton")) then
				print(
					`[GlobalLeaderboards]   ✓ Connected click listener for: {timeFrame} ({clickListener.ClassName})`
				)
				clickListener.MouseButton1Click:Connect(function()
					print(`[GlobalLeaderboards] 🖱️ Button clicked: {timeFrame}`)
					ScreenObject.SwitchTimeFrame(screen, timeFrame)
				end)
			else
				warn(`[GlobalLeaderboards]   ✗ No valid click listener found for: {timeFrame}`)
			end
		end
	end)
end

function GlobalLeaderboards._loadLeaderboardData(self: GlobalLeaderboards)
	print("[GlobalLeaderboards] Loading leaderboard data from Replica...")

	-- Ensure LeaderboardServiceClient is initialized
	LeaderboardServiceClient:Initialize()

	-- Map UI page names to LeaderboardService types
	local pageToLeaderboardType = {
		Wins = "Wins",
		Bloxxes = "Bloxxes",
		Glory = "Glory",
		Donations = "Donations",
	}

	-- Load initial data for all boards
	task.spawn(function()
		-- Wait a moment for replica to be ready
		task.wait(1)

		for _, boardData in ipairs(self._boards) do
			for pageName, leaderboardType in pairs(pageToLeaderboardType) do
				local screen = boardData.Screens[pageName]
				if not screen then
					warn(`[GlobalLeaderboards] Screen not found for page: {pageName}`)
					continue
				end

				-- Fetch data for all time frames from replica
				for _, timeFrame in ipairs({ "Lifetime", "Monthly", "Weekly" }) do
					local data = LeaderboardServiceClient:GetTopPlayers(leaderboardType, timeFrame, 100)
					if data and #data > 0 then
						-- Store data in the screen's structure
						if not screen.AllLeaderboardData[pageName] then
							screen.AllLeaderboardData[pageName] = {}
						end
						screen.AllLeaderboardData[pageName][timeFrame] = data

						print(`[GlobalLeaderboards] ✓ Loaded {#data} entries for {leaderboardType} {timeFrame}`)

						-- Update display if this is the current screen and time frame
						if boardData.CurrentScreen == pageName and screen.CurrentTimeFrame == timeFrame then
							ScreenObject.SetPlayers(screen, data)
						end
					end
				end
			end
		end
	end)

	-- Listen for leaderboard updates from Replica
	LeaderboardServiceClient:OnLeaderboardChanged(function(leaderboardType, timeFrame, data)
		print(`[GlobalLeaderboards] Leaderboard updated: {leaderboardType} {timeFrame}`)

		-- Find the corresponding page name
		local pageName = nil
		for pName, lType in pairs(pageToLeaderboardType) do
			if lType == leaderboardType then
				pageName = pName
				break
			end
		end

		if not pageName then
			return
		end

		-- Update all boards with this leaderboard type
		for _, boardData in ipairs(self._boards) do
			local screen = boardData.Screens[pageName]
			if screen then
				-- Update stored data
				if not screen.AllLeaderboardData[pageName] then
					screen.AllLeaderboardData[pageName] = {}
				end
				screen.AllLeaderboardData[pageName][timeFrame] = data

				-- Update display if this is the currently visible screen and timeframe
				if boardData.CurrentScreen == pageName and screen.CurrentTimeFrame == timeFrame then
					ScreenObject.SetPlayers(screen, data)
					print(`[GlobalLeaderboards] Updated display for {pageName} {timeFrame}`)
				end
			end
		end
	end)
end

return GlobalLeaderboards :: GlobalLeaderboards
