# Leaderboard Debugging Guide

## Quick Diagnosis

If time frame switching still isn't working after the fixes, follow this checklist:

## 1. Check Console Output

When you click a time frame button (Lifetime/Monthly/Weekly), you should see logs like:

### Expected Success Pattern:
```
[ScreenObject] Switching from Lifetime to time frame: Monthly
[ScreenObject] Current page: Wins
[ScreenObject] AllLeaderboardData keys:
  - Page: Wins
[ScreenObject] Page data found for Wins
[ScreenObject] Available timeframes:
  - Lifetime: 10 entries
  - Monthly: 5 entries
  - Weekly: 2 entries
[ScreenObject] Set button Monthly to selected (white)
[ScreenObject] ✓ Loading 5 entries for Monthly
```

### Common Error Patterns:

**Pattern 1: No data stored**
```
[ScreenObject] ✗ No page data available for Wins
```
**Cause:** Data isn't being loaded from server
**Fix:** Check server logs, verify LeaderboardService is running

**Pattern 2: Wrong timeframe**
```
[ScreenObject] Page data found for Wins
[ScreenObject] Available timeframes:
  - Lifetime: 10 entries
[ScreenObject] ✗ No data for timeframe Monthly
```
**Cause:** Data only loaded for Lifetime
**Fix:** Check that Monthly/Weekly data is being generated on server

**Pattern 3: Wrong page name**
```
[GlobalLeaderboards] Screen not found for page: Streak
```
**Cause:** Using old page names
**Fix:** Already fixed - should not appear with current code

## 2. Verify Button Structure

The time frame buttons must be structured correctly in the Template:

```
Template (Frame)
└─ Options (Frame)
   ├─ Lifetime (Frame or TextButton)
   │  └─ ClickListener (TextButton) [optional]
   │     └─ Main (Frame)
   │        └─ Title (TextLabel)
   ├─ Monthly (Frame or TextButton)
   └─ Weekly (Frame or TextButton)
```

**Critical:**
- Button name MUST match exactly: "Lifetime", "Monthly", or "Weekly"
- Case sensitive!
- If using Frame with nested button, button must be named "ClickListener"

## 3. Check Button Click Connection

In `init.lua`, the `_setupTimeFrameButtons` function should print when it finds buttons:

```lua
-- Add this debug line if not present:
print(`[GlobalLeaderboards] Found time frame button: {timeFrame}`)
```

## 4. Verify Data Generation

On the server side, check that `DataLeaderboardIntegration` is updating all time frames:

Look for logs like:
```
[DataLeaderboardIntegration] Updating leaderboard: Wins Lifetime
[DataLeaderboardIntegration] Updating leaderboard: Wins Monthly
[DataLeaderboardIntegration] Updating leaderboard: Wins Weekly
```

## 5. Check Data Structure

In the client, you can manually inspect the data structure:

```lua
-- Add temporary debug code in ScreenObject.lua SwitchTimeFrame function:
local function printTable(t, indent)
    indent = indent or ""
    for k, v in pairs(t) do
        if type(v) == "table" then
            print(indent .. k .. ":")
            printTable(v, indent .. "  ")
        else
            print(indent .. k .. " = " .. tostring(v))
        end
    end
end

print("Full AllLeaderboardData structure:")
printTable(screenObject.AllLeaderboardData)
```

Expected output:
```
Full AllLeaderboardData structure:
Wins:
  Lifetime:
    [1] = table
    [2] = table
    ...
  Monthly:
    [1] = table
    ...
  Weekly:
    [1] = table
    ...
```

## 6. Test Button Click Directly

Add this temporary test code to verify button clicks are working:

```lua
-- In _setupTimeFrameButtons, after connecting the click listener:
clickListener.MouseButton1Click:Connect(function()
    print(`[TEST] Button clicked: {timeFrame}`)
    ScreenObject.SwitchTimeFrame(screen, timeFrame)
end)
```

Click a button and verify you see:
```
[TEST] Button clicked: Monthly
[ScreenObject] Switching from Lifetime to time frame: Monthly
```

## 7. Verify Template Structure

Make sure the Template Frame exists in ScreenObject ModuleScript:

```
ScreenObject (ModuleScript)
└─ Template (Frame)
   ├─ Players (ScrollingFrame)
   │  └─ Template (Frame) - Player entry template
   ├─ Options (Frame)
   │  ├─ Lifetime
   │  ├─ Monthly
   │  └─ Weekly
   └─ Showcase (Frame)
      └─ Viewport (ViewportFrame)
```

## 8. Common Mistakes

### Mistake 1: Using Old Page Names
❌ `"Streak"` or `"Saves"`
✅ `"Glory"` and removed Saves

### Mistake 2: Wrong Button Names
❌ `"lifetime"` (lowercase)
✅ `"Lifetime"` (capital L)

### Mistake 3: Wrong Data Structure
❌ `screen.AllLeaderboardData[timeFrame][pageName]`
✅ `screen.AllLeaderboardData[pageName][timeFrame]`

### Mistake 4: Button Name Mismatch
❌ Button named "Life" but checking for "Lifetime"
✅ Both must match exactly

## 9. Manual Test Steps

1. Start the game in Studio
2. Open Output window (View → Output)
3. Wait for initialization logs
4. Look for leaderboard boards in Workspace
5. Click a time frame button
6. Read console output
7. Verify player list updates

## 10. Emergency Reset

If all else fails, try this reset procedure:

1. Delete all LeaderboardBoards from Workspace
2. Restart Studio
3. Create a new Part in Workspace
4. Add a SurfaceGui to the Part
5. Move Part to LeaderboardBoards folder
6. Run the game again

The system will automatically:
- Create UI structure
- Load templates
- Fetch data
- Setup buttons

## Still Not Working?

Check these final items:

1. **Server Running:** Is `init.server.luau` executing?
2. **Client Running:** Is `init.client.luau` executing?
3. **Data Exists:** Do players have actual stats? (Use TestUI to generate some)
4. **Network:** Are RemoteFunctions working?
5. **Template:** Does ScreenObject/Template exist?

## Quick Fix Checklist

- [ ] TestDataPopulator removed from server init
- [ ] Information.lua uses ["Wins", "Glory", "Bloxxes", "Donations"]
- [ ] pageToLeaderboardType maps correctly
- [ ] Debug logs appear in console
- [ ] Button names are exactly "Lifetime", "Monthly", "Weekly"
- [ ] Template Frame exists in ScreenObject module
- [ ] Options Frame contains time frame buttons
- [ ] LeaderboardService initialized on server
- [ ] LeaderboardService initialized on client
- [ ] DataLeaderboardIntegration updating all time frames

## Contact Points for Further Debug

If you need to add more debugging, these are the key functions:

1. **Data Loading:** `init.lua:_loadLeaderboardData()`
2. **Time Frame Switch:** `ScreenObject.lua:SwitchTimeFrame()`
3. **Button Setup:** `init.lua:_setupTimeFrameButtons()`
4. **Data Display:** `ScreenObject.lua:SetPlayers()`

