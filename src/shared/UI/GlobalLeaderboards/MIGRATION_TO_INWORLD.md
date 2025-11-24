# Migration: Screen UI → In-World Leaderboards

## Summary of Changes

The Global Leaderboards system has been completely refactored from a **ScreenGui-based UI** (displayed on player's screen) to an **in-world leaderboard system** (displayed on physical parts in the game world using SurfaceGuis).

## Key Changes

### 1. **Architecture Change**
- **Before:** Created a ScreenGui that appeared over the player's screen (like a menu)
- **After:** Uses SurfaceGuis on physical Parts in the Workspace that players can view in the 3D world

### 2. **File Changes**

#### `init.lua` (GlobalLeaderboards)
- **Removed:**
  - `Show()`, `Hide()`, `Toggle()` methods (no longer needed for in-world boards)
  - `_setupTabs()`, `_createTab()`, `_switchToScreen()` (tab navigation)
  - `_uiContainer`, `_tabsContainer`, `_screensContainer` properties
  - PlayerGui-based initialization
  - UIBuilder dependency

- **Added:**
  - `_setupBoard()` method - initializes a single physical board
  - `_leaderboardBoards` property - references the Workspace folder
  - Workspace-based board discovery system
  - Support for multiple independent boards in the world

- **Changed:**
  - `Initialize()` now searches Workspace for `LeaderboardBoards` folder
  - Boards are discovered and set up automatically based on Part names
  - Data loading now works with multiple independent boards

#### `ScreenObject.lua`
- **Changed Type Definition:**
  ```lua
  -- Before
  Frame: GuiObject
  
  -- After
  SurfaceGui: SurfaceGui
  BoardPart: BasePart
  ```

- **Changed Function Signatures:**
  ```lua
  -- Before
  function New(title: string): LeaderboardScreenObject
  
  -- After
  function New(title: string, surfaceGui: SurfaceGui, boardPart: BasePart): LeaderboardScreenObject
  ```

- **Changed Template System:**
  ```lua
  -- Before
  SetTemplates(screenTemplate: Frame, playerTemplate: Frame)
  
  -- After
  SetTemplates(surfaceGuiTemplate: SurfaceGui, playerTemplate: Frame)
  ```

- **Updated Show/Hide:**
  - Now controls `SurfaceGui.Enabled` instead of `Frame.Visible`

- **Added:**
  - Automatic creation of PlayerContainer if it doesn't exist
  - Better error handling for missing UI elements

#### `TestUI.client.luau`
- **Removed:**
  - "🏆 Toggle Leaderboards" button (no longer applicable)
  - GlobalLeaderboards module import (no longer needed in test UI)

#### Deleted Files
- **`UIBuilder.lua`** - No longer needed (was used to programmatically build ScreenGui)

### 3. **Workflow Changes**

#### Before (ScreenGui System)
1. UIBuilder creates a ScreenGui structure programmatically
2. ScreenGui is cloned and parented to PlayerGui
3. Player toggles visibility with a button
4. All leaderboard types share one UI with tabs to switch between them

#### After (In-World System)
1. Developer creates Parts in `Workspace/LeaderboardBoards`
2. Each Part gets a SurfaceGui with UI structure
3. System discovers and initializes boards automatically
4. Each leaderboard is independent and always visible in the world
5. Players walk to different boards to see different leaderboards

### 4. **Viewport and Character Podiums**

The sophisticated viewport system with character podiums (FirstPlacer, SecondPlacer, ThirdPlacer) is now being properly utilized:

- **Before:** Created in UIBuilder but underutilized in a ScreenGui
- **After:** Properly used in SurfaceGuis on physical boards, displaying top 3 players as 3D characters

### 5. **User Experience Changes**

#### Before
- ✅ Convenient (always accessible via button)
- ✅ No setup required (auto-generated)
- ❌ Covers screen (blocks gameplay)
- ❌ Disconnected from game world
- ❌ Single UI for all boards (tab switching)

#### After
- ✅ Immersive (part of the game world)
- ✅ Multiple simultaneous views (players can see different boards)
- ✅ Doesn't block gameplay
- ✅ Can be themed/styled as part of map design
- ❌ Requires manual setup in Workspace
- ❌ Players must travel to boards to view

## Breaking Changes

### For Developers

1. **Setup Required:** You must now create the leaderboard boards in Workspace
   - See `SETUP_GUIDE.md` for detailed instructions

2. **No Toggle Button:** Remove any UI buttons that call `GlobalLeaderboards:Toggle()`

3. **No Show/Hide API:** Cannot programmatically show/hide boards anymore
   - Boards are always visible in the world (though you can disable SurfaceGuis if needed)

4. **Templates Changed:** If you were customizing templates, the structure has changed
   - Now uses SurfaceGui templates instead of Frame templates

### For Players

1. **No Overlay UI:** Leaderboards don't pop up on screen anymore
2. **World Exploration:** Must find and walk to leaderboard boards in the game world
3. **Always Visible:** Can't toggle leaderboards on/off (they're physical objects)

## Migration Checklist

If you're migrating an existing project:

- [ ] Remove any `GlobalLeaderboards:Toggle()`, `Show()`, `Hide()` calls
- [ ] Remove leaderboard toggle buttons from your UI
- [ ] Create `Workspace/LeaderboardBoards` folder
- [ ] Create Part + SurfaceGui for each leaderboard type you want
- [ ] Set up the UI structure in each SurfaceGui (see SETUP_GUIDE.md)
- [ ] (Optional) Add ViewportFrame with character podiums for fancy top 3 display
- [ ] Test in-game to verify boards appear and populate with data

## Benefits of New System

1. **Immersive:** Leaderboards are part of the game world
2. **Scalable:** Can have multiple boards in different locations
3. **Thematic:** Each board can be styled differently (podiums, lighting, surrounding decor)
4. **Non-Intrusive:** Doesn't block the player's view during gameplay
5. **Social:** Players can gather around boards to view rankings together
6. **Proper Viewport Usage:** The 3D character display system is now used as intended

## Example Use Cases

### Spawn Plaza
Place all leaderboard types in a central plaza where players spawn, like a "Hall of Fame"

### Themed Areas
- Donations board near a shrine or donation box
- Wins board in an arena or colosseum  
- Glory board on a pedestal with dramatic lighting

### Multiple Locations
Place the same leaderboard type in multiple locations (e.g., Wins board in every arena)

## Future Enhancements

Possible additions to consider:

- Animated transitions when leaderboard updates
- Particle effects for top players
- Sound effects when viewing boards
- Interactive elements (click player to view profile)
- Leaderboard board teleporters (click to teleport to that player)
- Customizable board skins/themes
- Regional leaderboards (different data per board location)

