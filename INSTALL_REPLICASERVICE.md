# Installing ReplicaService - Step-by-Step Guide

## What is ReplicaService?

ReplicaService is a **selective state replication system** for Roblox created by madstudioroblox (loleris). It efficiently replicates data from server to clients in real-time.

---

## Step 1: Find the Correct Wally Package

### Option A: Visit Wally.run (Recommended)
1. Open browser: https://wally.run/
2. Search: `replicaservice`
3. Find: `madstudioroblox/replicaservice`
4. Note the latest version (should be something like `3.x.x`)

### Option B: Check GitHub
1. Visit: https://github.com/madstudioroblox/ReplicaService
2. Check the README for installation instructions
3. Look for the `wally.toml` file in the repo to see the package name

### Option C: Try Common Versions
Most likely versions:
- `3.3.1`
- `3.4.0`
- `3.5.0`
- `4.0.0`

---

## Step 2: Add to Your wally.toml

I'll help you add it to your existing `wally.toml` file.

**Current state:**
```toml
[package]
name = "ukiyo/swordgame"
version = "0.1.0"
registry = "https://github.com/UpliftGames/wally-index"
realm = "shared"

[dependencies]
Promise = "evaera/promise@4.0.0"
Knit = "sleitnick/knit@1.7.0"
topbarplus = "1foreverhd/topbarplus@3.4.0"

[server-dependencies]
Profileservice = "firebird702/profileservice@1.1.0"
```

**Add ReplicaService:**
```toml
[package]
name = "ukiyo/swordgame"
version = "0.1.0"
registry = "https://github.com/UpliftGames/wally-index"
realm = "shared"

[dependencies]
Promise = "evaera/promise@4.0.0"
Knit = "sleitnick/knit@1.7.0"
topbarplus = "1foreverhd/topbarplus@3.4.0"
ReplicaService = "madstudioroblox/replicaservice@3.3.1"  # ⬅️ Add this line

[server-dependencies]
Profileservice = "firebird702/profileservice@1.1.0"
```

---

## Step 3: Install via Wally

Open PowerShell in your project directory and run:

```powershell
wally install
```

**Expected output:**
```
Downloading madstudioroblox/replicaservice@3.3.1...
Installing to Packages/_Index/madstudioroblox_replicaservice@3.3.1/...
Done!
```

---

## Step 4: Update Rojo Configuration (if needed)

Check your `default.project.json` to ensure Packages are being synced:

```json
{
  "name": "SwordGame",
  "tree": {
    "$className": "DataModel",
    "ReplicatedStorage": {
      "$className": "ReplicatedStorage",
      "$path": "src/shared",
      "Packages": {
        "$path": "Packages"
      }
    },
    "ServerScriptService": {
      "$className": "ServerScriptService",
      "$path": "src/server",
      "ServerPackages": {
        "$path": "ServerPackages"
      }
    },
    "StarterPlayer": {
      "$className": "StarterPlayer",
      "StarterPlayerScripts": {
        "$className": "StarterPlayerScripts",
        "$path": "src/client"
      }
    }
  }
}
```

---

## Step 5: Verify Installation

After running `wally install`, check:

```powershell
dir Packages\_Index | Select-String "replica"
```

You should see a folder like: `madstudioroblox_replicaservice@3.3.1`

---

## Step 6: Basic Usage Example

### Server-Side (ServerScriptService)

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicaService = require(ReplicatedStorage.Packages.ReplicaService)

-- Create a Replica
local PlayerDataReplica = ReplicaService.NewReplica({
    ClassToken = ReplicaService.NewClassToken("PlayerData"),
    Data = {
        Coins = 0,
        Level = 1,
        Inventory = {}
    },
    Replication = "All", -- or specify players
})

-- Update data (will replicate to clients)
PlayerDataReplica:SetValue({"Coins"}, 100)
PlayerDataReplica:ArrayInsert({"Inventory"}, "Sword")
```

### Client-Side (StarterPlayerScripts)

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicaService = require(ReplicatedStorage.Packages.ReplicaService)

ReplicaService.ReplicaOfClassCreated("PlayerData", function(replica)
    print("Player data replica created!")
    print("Coins:", replica.Data.Coins)
    
    -- Listen for changes
    replica:ListenToChange({"Coins"}, function(new_value, old_value)
        print("Coins changed from", old_value, "to", new_value)
    end)
end)

-- Request subscription (important!)
ReplicaService.RequestData()
```

---

## Integration with Knit (Your Current Framework)

Since you're using Knit, here's how to integrate ReplicaService:

### Server Service Example

```lua
-- src/server/Services/ReplicaDataService/ReplicaDataService.luau
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Knit = require(ReplicatedStorage.Packages.Knit)
local ReplicaService = require(ReplicatedStorage.Packages.ReplicaService)

local ReplicaDataService = Knit.CreateService {
    Name = "ReplicaDataService",
    Client = {},
}

function ReplicaDataService:KnitInit()
    -- Initialize ReplicaService
    self.PlayerDataToken = ReplicaService.NewClassToken("PlayerData")
end

function ReplicaDataService:CreatePlayerReplica(player, data)
    local replica = ReplicaService.NewReplica({
        ClassToken = self.PlayerDataToken,
        Data = data,
        Replication = player, -- Replicate only to this player
    })
    
    return replica
end

return ReplicaDataService
```

### Client Service Example

```lua
-- src/shared/Services/ReplicaDataService/ReplicaDataServiceClient.luau
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Knit = require(ReplicatedStorage.Packages.Knit)
local ReplicaService = require(ReplicatedStorage.Packages.ReplicaService)

local ReplicaDataService = Knit.CreateService {
    Name = "ReplicaDataService",
}

function ReplicaDataService:KnitInit()
    -- Listen for player data replicas
    ReplicaService.ReplicaOfClassCreated("PlayerData", function(replica)
        self:OnPlayerDataReplicaCreated(replica)
    end)
    
    -- Request data from server
    ReplicaService.RequestData()
end

function ReplicaDataService:OnPlayerDataReplicaCreated(replica)
    print("Player data received:", replica.Data)
    
    -- Listen to changes
    replica:ListenToChange({"Coins"}, function(new_value)
        print("Coins updated:", new_value)
    end)
end

return ReplicaDataService
```

---

## Troubleshooting

### Error: "ReplicaService not found"
- Run `wally install` again
- Check that `Packages` folder exists
- Verify `default.project.json` includes Packages

### Error: "Invalid version"
- Try different version numbers: `@3.3.1`, `@3.4.0`, `@3.5.0`
- Check https://wally.run/ for latest version

### Error: "Wally command not found"
- Install Wally: `cargo install wally-cli`
- Or use Rokit/Aftman package managers

---

## Documentation & Resources

- **Official Docs:** https://madstudioroblox.github.io/ReplicaService/
- **GitHub:** https://github.com/madstudioroblox/ReplicaService
- **Creator:** madstudioroblox (loleris)
- **Forum Thread:** Search "ReplicaService" on DevForum

---

## Summary Checklist

- [ ] Find exact version on wally.run
- [ ] Add to `wally.toml` dependencies
- [ ] Run `wally install`
- [ ] Verify installation in `Packages/_Index/`
- [ ] Update `default.project.json` (if needed)
- [ ] Create server-side replica management
- [ ] Create client-side replica subscription
- [ ] Test replication in game

---

**Ready to proceed?** Let me know the version number you found, and I'll update your `wally.toml` file for you!

