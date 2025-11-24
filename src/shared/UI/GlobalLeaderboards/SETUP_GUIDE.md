# In-World Global Leaderboards Setup Guide

The Global Leaderboards system has been converted from a ScreenGui (on-screen UI) to an **in-world leaderboard system** that displays on physical parts in your game world.

## Overview

The leaderboards now display on physical Parts in the workspace, using SurfaceGuis. This allows players to walk up to leaderboard boards in the game world to view rankings, similar to how many games have physical scoreboards.

## Template Structure (In Module)

The module uses a Template Frame that contains the complete leaderboard UI structure. This template is cloned onto each physical board's SurfaceGui.

```
ReplicatedStorage > Shared > UI > GlobalLeaderboards
└─ ScreenObject (ModuleScript)
   └─ Template (Frame) - Complete leaderboard UI
      ├─ Options (Frame) - Time period buttons (Lifetime, Monthly, Weekly)
      ├─ Showcase (Frame) - Top 3 players display area
      │  └─ Viewport (ViewportFrame)
      │     └─ Root (WorldModel)
      │        ├─ FirstPlacer (Model - R15/R6 rig)
      │        ├─ SecondPlacer (Model - R15/R6 rig)
      │        └─ ThirdPlacer (Model - R15/R6 rig)
      └─ Players (ScrollingFrame) - List of all players
         ├─ UIListLayout
         └─ Template (Frame) - OPTIONAL: Player entry template
```

**Note:** These templates are synced from Roblox Studio using Rojo. The `.meta.json` files handle this synchronization.

The system will **clone the entire Template Frame** and place it into each board's SurfaceGui automatically.

### Player Entry Template (Optional)

If a `Template` Frame exists inside the `Players` ScrollingFrame, it will be used to create player entries. If not found, the system will create player entries programmatically with a default design (placement number, avatar icon, username, stat icon, and stat value).

## Workspace Setup

### Step 1: Create the LeaderboardBoards Folder

1. In Roblox Studio, create a **Folder** in the Workspace
2. Name it **`LeaderboardBoards`**

### Step 2: Create Board Parts

Each physical board will display **ALL leaderboard types** with tabs to switch between them. You can create multiple boards in different locations.

**For each board:**
1. Insert a **Part** into the `LeaderboardBoards` folder
2. Name it whatever you want (e.g., "MainLeaderboard", "ArenaBoard", etc.)
3. Size it appropriately (recommended: `Vector3.new(20, 15, 0.5)` or larger)
4. Position it where you want the leaderboard to appear in your world

**Available Leaderboard Types (shown as tabs on each board):**
- `Donations`
- `Wins`
- `Bloxxes`
- `Glory`
- `PlayerPointsEarned`
- `Saves`

### Step 3: Add SurfaceGui to Each Part

For each Part you created:

1. Insert a **SurfaceGui** as a child of the Part
2. Configure the SurfaceGui:
   - Set `Face` to the face of the part where you want the UI to display (typically `Enum.NormalId.Front`)
   - Set `SizingMode` to `Enum.SurfaceGuiSizingMode.PixelsPerStud` (recommended: 50-100)
   - Set `LightInfluence` to 0 if you want it always bright
   - Set `AlwaysOnTop` to false for realistic display
   - Leave it **empty** - the system will automatically clone the Template into it

3. **That's it!** The system will automatically:
   - Clone the complete Template Frame into each SurfaceGui
   - Setup all UI elements (Options, Showcase, Players list)
   - Configure viewport with character models (if they exist in the template)
   - Setup time period buttons (Lifetime, Monthly, Weekly)
   - Populate with leaderboard data

## What the Template Includes

The Template Frame (synced from Roblox Studio via Rojo) contains everything:

- **Options Frame** - Time period selection buttons
- **Showcase Frame** - Viewport with 3D character models for top 3 players
- **Players ScrollingFrame** - Scrolling list of all ranked players
- **DonateFrame** (for Donations board only) - Developer product purchase buttons

All of this is automatically cloned onto your physical boards!

## Simplified Setup

**Minimal setup (3 steps):**
1. Create `Workspace/LeaderboardBoards` folder
2. Add a Part (any name) with a SurfaceGui
3. Run the game - the board will automatically show all leaderboards with tabs!

**You can create multiple boards** - each one will be independent and show all leaderboard types.

## Player Entry Template

The system automatically creates player entries. Each entry shows:
- Placement number (#1, #2, etc.)
- Player avatar icon (circular)
- Player username
- Stat icon (colored based on leaderboard type)
- Stat value

Top 3 placements get special colors:
- 1st place: Gold
- 2nd place: Silver
- 3rd place: Bronze

## Testing

After setting up your boards:

1. Run the game in Play mode
2. Check the Output console for initialization messages
3. You should see: `[GlobalLeaderboards] Setup board: [BoardName]`
4. Wait a moment for leaderboard data to load
5. Walk up to your boards in the world to see the leaderboards

## Troubleshooting

**"LeaderboardBoards folder not found in Workspace"**
- Make sure you created the folder in Workspace (not ReplicatedStorage or elsewhere)
- Check the exact spelling: `LeaderboardBoards`

**"No SurfaceGui found on board"**
- Each Part must have a SurfaceGui as a direct child

**Board shows but no players appear**
- Check that the LeaderboardService is running on the server
- Verify that there's actual data (players have earned stats)
- Check console for data loading messages

**Character models don't appear**
- Ensure the WorldModel is named "Root" inside the ViewportFrame
- Check that character models are named exactly: FirstPlacer, SecondPlacer, ThirdPlacer
- Verify each model has a Humanoid

## Example Workspace Structure

What you need to create:

```
Workspace
└─ LeaderboardBoards (Folder)
   ├─ MainLeaderboard (Part)
   │  └─ SurfaceGui (empty - auto-populated by system)
   ├─ ArenaBoard (Part) [Optional - can have multiple boards]
   │  └─ SurfaceGui (empty - auto-populated by system)
   └─ SpawnBoard (Part) [Optional]
      └─ SurfaceGui (empty - auto-populated by system)
```

What the system creates automatically on each board:

```
Each SurfaceGui gets filled with:
└─ Template (Frame) - Cloned from module
   ├─ [Tab Buttons] - Donations, Wins, Glory, etc. (at top)
   ├─ Options (Frame) - Time period buttons (Lifetime, Monthly, Weekly)
   ├─ Showcase (Frame) - Top 3 players viewport with 3D characters
   │  ├─ Viewport (ViewportFrame)
   │  │  ├─ Root (WorldModel)
   │  │  │  ├─ FirstPlacer (Model)
   │  │  │  ├─ SecondPlacer (Model)
   │  │  │  └─ ThirdPlacer (Model)
   │  │  └─ Camera
   │  └─ DonateFrame (shown only when Donations tab is selected)
   └─ Players (ScrollingFrame) - All ranked players
```

**Each board shows ALL leaderboard types - players use tabs to switch between them!**

## Notes

- Leaderboards automatically refresh every 30 seconds
- The system supports three time frames: Lifetime, Monthly, and Weekly
- Players are limited to top 100 per leaderboard
- The Donations board has special handling for donation buttons (if DonateFrame exists)

