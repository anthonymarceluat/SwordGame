-- GlobalLeaderboardsScreenObject.lua
-- Manages individual leaderboard screen objects
-- SIMPLIFIED VIEWPORT IMPLEMENTATION

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LeaderboardInformation = require(script.Parent.Information)
local LeaderboardServiceShared = require(ReplicatedStorage.Shared.Services.LeaderboardService.LeaderboardServiceShared)

type LeaderboardEntry = LeaderboardServiceShared.LeaderboardEntry
type TimeFrame = LeaderboardServiceShared.TimeFrame

export type LeaderboardScreenObject = {
	Title: string,
	CurrentPage: string,
	CurrentTimeFrame: TimeFrame,
	Frame: Frame,
	BoardPart: BasePart,
	PlayerContainer: ScrollingFrame,
	ShowcaseFrame: Frame?,
	OptionFrame: Frame?,
	WorldRoot: WorldModel?,
	CharacterPodiums: { Model },
	AllLeaderboardData: { [string]: any },
	OptionButtons: { GuiObject },
}

-- Constants for Viewport Setup
local CAMERA_CFRAME = CFrame.new(0, -12, -12) * CFrame.Angles(0, math.rad(-180), 0)
local PODIUM_POSITIONS = {
	Vector3.new(0, 2, 0), -- 1st Place (Center)
	Vector3.new(-5, 1, 1), -- 2nd Place (Left, slightly forward)
	Vector3.new(5, 0.5, 1), -- 3rd Place (Right, slightly forward)
}

local DONATION_PRODUCTS = {
	[20] = 3264478664,
	[100] = 3264479185,
	[500] = 3264479431,
	[1000] = 3264479608,
	[5000] = 3264480137,
	[10000] = 3264480492,
}

local ScreenObject = {}
local TemplateFrame: Frame = nil
local PlayerEntryTemplate: Frame? = nil

function ScreenObject.SetTemplates(templateFrame: Frame, playerTemplate: Frame?)
	TemplateFrame = templateFrame
	PlayerEntryTemplate = playerTemplate
	if PlayerEntryTemplate then
		PlayerEntryTemplate.Parent = nil
	end
end

function ScreenObject.New(title: string, screensContainer: Frame, boardPart: BasePart): LeaderboardScreenObject?
	if not TemplateFrame then
		return nil
	end

	-- 1. Clone Main Frame
	local mainFrame = TemplateFrame:Clone()
	mainFrame.Name = title
	mainFrame.Size = UDim2.fromScale(1, 1)
	mainFrame.Visible = false
	mainFrame.Parent = screensContainer

	-- 2. Setup Viewport & Camera (Simplified)
	local showcaseFrame = mainFrame:FindFirstChild("Showcase")
	local viewport = showcaseFrame and showcaseFrame:FindFirstChild("Viewport")
	local worldRoot = viewport and viewport:FindFirstChild("Root")
	local podiums = {}

	if viewport and viewport:IsA("ViewportFrame") then
		-- Ensure WorldModel exists
		if not worldRoot or not worldRoot:IsA("WorldModel") then
			local oldRoot = worldRoot
			worldRoot = Instance.new("WorldModel")
			worldRoot.Name = "Root"
			worldRoot.Parent = viewport

			-- Salvage parts if possible, otherwise we might lose podiums from template
			if oldRoot then
				for _, child in ipairs(oldRoot:GetChildren()) do
					child.Parent = worldRoot
				end
				oldRoot:Destroy()
			end
		end

		-- Setup Camera - STATIC and SIMPLE
		local camera = Instance.new("Camera")
		camera.CFrame = CAMERA_CFRAME
		camera.Parent = viewport
		viewport.CurrentCamera = camera

		-- Lighting
		viewport.Ambient = Color3.new(1, 1, 1)
		viewport.LightColor = Color3.new(1, 1, 1)
		viewport.LightDirection = Vector3.new(-1, -1, -1)

		-- Find Podiums in the WorldModel
		local podiumNames = { "FirstPlacer", "SecondPlacer", "ThirdPlacer" }
		for _, name in ipairs(podiumNames) do
			local model = worldRoot:FindFirstChild(name)
			if model and model:IsA("Model") then
				-- Ensure primary part for positioning
				if not model.PrimaryPart then
					model.PrimaryPart = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Head")
				end

				if model.PrimaryPart then
					table.insert(podiums, model)
					model.Parent = nil -- Hide until data is loaded
				end
			end
		end
	end

	-- 3. Ensure Player Container exists
	local playerContainer = mainFrame:FindFirstChild("Players")
	if not playerContainer then
		playerContainer = Instance.new("ScrollingFrame")
		playerContainer.Name = "Players"
		playerContainer.Size = UDim2.new(1, -20, 0.6, 0)
		playerContainer.Position = UDim2.new(0, 10, 0.35, 0)
		playerContainer.Parent = mainFrame
		local layout = Instance.new("UIListLayout")
		layout.Parent = playerContainer
	end

	-- Find Options frame for timeframe buttons
	local optionFrame = mainFrame:FindFirstChild("Options")
	
	-- Debug: Print what children mainFrame has
	print(`[ScreenObject] Creating screen for: {title}`)
	print(`[ScreenObject] MainFrame children:`)
	for _, child in ipairs(mainFrame:GetChildren()) do
		print(`[ScreenObject]   - {child.Name} ({child.ClassName})`)
	end
	
	if optionFrame then
		print(`[ScreenObject] ✓ Found Options frame for {title}`)
	else
		warn(`[ScreenObject] ✗ No Options frame found in template for {title}`)
	end
	
	local screenObject = {
		Title = title,
		CurrentPage = title,
		CurrentTimeFrame = "Lifetime",
		Frame = mainFrame,
		BoardPart = boardPart,
		PlayerContainer = playerContainer,
		ShowcaseFrame = showcaseFrame,
		OptionFrame = optionFrame,
		WorldRoot = worldRoot,
		CharacterPodiums = podiums,
		AllLeaderboardData = {},
		OptionButtons = {},
	}

	-- Setup Donation Buttons if needed
	if title == "Donations" and showcaseFrame then
		ScreenObject._setupDonations(showcaseFrame)
	elseif showcaseFrame then
		local df = showcaseFrame:FindFirstChild("DonateFrame")
		if df then
			df:Destroy()
		end
	end

	return screenObject
end

function ScreenObject._setupDonations(showcaseFrame: Frame)
	local donateFrame = showcaseFrame:FindFirstChild("DonateFrame")
	local scroll = donateFrame and donateFrame:FindFirstChild("ScrollingFrame")
	local template = scroll and scroll:FindFirstChild("Template")

	if template then
		template.Parent = nil
		for amount, productId in pairs(DONATION_PRODUCTS) do
			local btn = template:Clone()
			local lbl = btn:FindFirstChild("TextLabel")
			if lbl then
				lbl.Text = "💎 " .. amount
			end
			btn.MouseButton1Click:Connect(function()
				MarketplaceService:PromptProductPurchase(Players.LocalPlayer, productId)
			end)
			btn.LayoutOrder = amount
			btn.Parent = scroll
		end
		template:Destroy()
	end
end

-- Simplified Wipe
function ScreenObject.Wipe(screenObject: LeaderboardScreenObject)
	for _, child in ipairs(screenObject.PlayerContainer:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for _, podium in ipairs(screenObject.CharacterPodiums) do
		podium.Parent = nil
	end
end

-- Simplified SetPlayers
function ScreenObject.SetPlayers(screenObject: LeaderboardScreenObject, entries: { LeaderboardEntry })
	ScreenObject.Wipe(screenObject)

	for _, entry in ipairs(entries) do
		-- Create 2D UI Entry
		local playerEntry =
			ScreenObject._createPlayerEntry(entry.UserId, screenObject.CurrentPage, entry.Value, entry.Rank, entry.Username)
		playerEntry.Parent = screenObject.PlayerContainer

		-- Setup 3D Podium
		if entry.Rank <= 3 and screenObject.CharacterPodiums[entry.Rank] and screenObject.WorldRoot then
			local podium = screenObject.CharacterPodiums[entry.Rank]
			local targetPos = PODIUM_POSITIONS[entry.Rank] or Vector3.new(0, 0, 0)

			podium.Parent = screenObject.WorldRoot

			-- Direct CFrame placement - no complex calculations
			if podium.PrimaryPart then
				podium:SetPrimaryPartCFrame(CFrame.new(targetPos))
			else
				podium:MoveTo(targetPos)
			end

			-- Apply appearance
			ScreenObject._applyHumanoidDescription(podium, entry.UserId)
		end
	end

	-- Update canvas size
	local layout = screenObject.PlayerContainer:FindFirstChildOfClass("UIListLayout")
	local padding = layout and layout.Padding.Offset or 5
	local height = 88 -- Assumed height
	screenObject.PlayerContainer.CanvasSize = UDim2.fromOffset(0, (height + padding) * #entries)
end

function ScreenObject._applyHumanoidDescription(character: Model, userId: number)
	local humanoid = character:FindFirstChild("Humanoid")
	if humanoid then
		task.defer(function()
			pcall(function()
				humanoid:ApplyDescription(Players:GetHumanoidDescriptionFromUserId(userId))
			end)
		end)
	end
end

-- UI Creation Helpers (Kept mostly same but stripped of some verbose logic)
function ScreenObject._createPlayerEntry(userId: number, statType: string, value: number, rank: number, username: string?): Frame
	local entry
	if PlayerEntryTemplate then
		entry = PlayerEntryTemplate:Clone()
		entry.LayoutOrder = rank
		entry.BackgroundTransparency = 0.3
	else
		entry = Instance.new("Frame") -- Basic fallback if no template
		entry.Size = UDim2.new(1, -10, 0, 88)
		-- ... (Minimal fallback creation omitted for brevity, assuming template usually exists based on logs showing "No player entry template found" but user wants Viewport simplified. I will include a minimal fallback just in case)
		local txt = Instance.new("TextLabel")
		txt.Parent = entry
		txt.Size = UDim2.fromScale(1, 1)
		txt.Text = rank .. ". " .. userId .. ": " .. value
		txt.TextColor3 = Color3.new(1, 1, 1)
	end

	-- Populate Data
	local function setText(name, text)
		local label = entry:FindFirstChild(name, true)
		if label and label:IsA("TextLabel") then
			label.Text = text
		end
	end

	setText("Placement", rank .. ".")
	setText("StatAmount", tostring(value))
	
	-- Use username from server data if available, otherwise show "Loading..."
	if username and username ~= "Loading..." and username ~= "Unknown" then
		setText("PlayerName", username)
		setText("ShadowName", username)
	else
		setText("PlayerName", "Loading...")
		-- Try to get from online players as fallback
		local player = Players:GetPlayerByUserId(userId)
		if player then
			setText("PlayerName", player.Name)
			setText("ShadowName", player.Name)
		end
	end

	-- Rank Colors
	local placement = entry:FindFirstChild("Placement")
	if placement and rank <= 3 then
		placement.TextColor3 = LeaderboardInformation.RankColors[rank] or Color3.new(1, 1, 1)
	end

	-- Icons
	local icon = LeaderboardInformation.StatIcons[statType :: any]
	local color = LeaderboardInformation.StatColors[statType :: any]
	local iconImg = entry:FindFirstChild("StatIcon")
	if iconImg and iconImg:IsA("ImageLabel") then
		if icon then
			iconImg.Image = icon
		end
		if color then
			iconImg.ImageColor3 = color
		end
	end

	-- Async Fetch Thumbnail with rate limiting
	-- Username is already set from server data, so we only need the thumbnail
	task.defer(function()
		-- Small delay to stagger requests and avoid rate limits
		-- Delay increases with rank to spread out requests
		task.wait(rank * 0.05) -- 50ms per rank, max 5 seconds for rank 100
		
		local success, thumb = pcall(function()
			return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size180x180)
		end)
		if success and thumb then
			local pIcon = entry:FindFirstChild("PlayerIcon")
			if pIcon and pIcon:IsA("ImageLabel") then
				pIcon.Image = thumb
			end
		end
	end)

	return entry
end

function ScreenObject.SwitchTimeFrame(screenObject, timeFrame)
	print(`[ScreenObject] ========== SwitchTimeFrame called ==========`)
	print(`[ScreenObject] Requested TimeFrame: {timeFrame}`)
	print(`[ScreenObject] Current TimeFrame: {screenObject.CurrentTimeFrame}`)
	print(`[ScreenObject] Current Page: {screenObject.CurrentPage}`)
	print(`[ScreenObject] Screen Title: {screenObject.Title}`)
	
	if screenObject.CurrentTimeFrame == timeFrame then
		print(`[ScreenObject] ⚠️ Already on timeframe: {timeFrame} - exiting`)
		return
	end
	
	print(`[ScreenObject] ✓ Switching to {timeFrame}`)
	screenObject.CurrentTimeFrame = timeFrame

	-- Update Buttons
	print(`[ScreenObject] Updating {#screenObject.OptionButtons} button(s)...`)
	for i, btn in ipairs(screenObject.OptionButtons) do
		local lbl = btn:FindFirstChild("Title", true)
		if lbl then
			local newColor = (btn.Name == timeFrame) and Color3.new(1, 1, 1) or Color3.new(0.6, 0.6, 0.6)
			lbl.TextColor3 = newColor
			print(`[ScreenObject]   Button {i} ({btn.Name}): Title color set to {newColor}`)
		else
			warn(`[ScreenObject]   Button {i} ({btn.Name}): No Title label found`)
		end
	end

	-- Reload Data
	print(`[ScreenObject] Loading data for page: {screenObject.CurrentPage}, timeFrame: {timeFrame}`)
	local pageData = screenObject.AllLeaderboardData[screenObject.CurrentPage]
	if pageData then
		print(`[ScreenObject]   Page data found!`)
		if pageData[timeFrame] then
			print(`[ScreenObject]   ✓ TimeFrame data found: {#pageData[timeFrame]} entries`)
			ScreenObject.SetPlayers(screenObject, pageData[timeFrame])
		else
			warn(`[ScreenObject]   ✗ No data for timeFrame: {timeFrame}`)
			print(`[ScreenObject]   Available timeframes:`)
			for tf, data in pairs(pageData) do
				print(`[ScreenObject]     - {tf}: {#data} entries`)
			end
			ScreenObject.Wipe(screenObject)
		end
	else
		warn(`[ScreenObject]   ✗ No page data for: {screenObject.CurrentPage}`)
		print(`[ScreenObject]   Available pages:`)
		for pageName, _ in pairs(screenObject.AllLeaderboardData) do
			print(`[ScreenObject]     - {pageName}`)
		end
		ScreenObject.Wipe(screenObject)
	end
	print(`[ScreenObject] ================================================`)
end

function ScreenObject.Show(screenObject)
	screenObject.Frame.Visible = true
end
function ScreenObject.Hide(screenObject)
	screenObject.Frame.Visible = false
end

return ScreenObject
