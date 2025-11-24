# Package Migration Guide

## Overview

Your project has been successfully migrated from **Promise** and **Knit** to:

- ✅ **Replica** (Manual install from GitHub) - State replication system
- ✅ **Signal** (sleitnick/signal@2.0.3) - Event handling
- ✅ **FastSignal** (lucasmzreal/fastsignal@10.4.0) - High-performance signals
- ✅ **TopbarPlus** (1foreverhd/topbarplus@3.4.0) - Retained from previous setup

---

## Installation Summary

### What Was Done

1. **Removed** from `wally.toml`:
   - Promise (evaera/promise@4.0.0)
   - Knit (sleitnick/knit@1.7.0)

2. **Added** to `wally.toml`:
   - Signal (sleitnick/signal@2.0.3)
   - FastSignal (lucasmzreal/fastsignal@10.4.0)

3. **Manually Installed** (not on Wally):
   - Replica from [MadStudioRoblox/Replica](https://github.com/MadStudioRoblox/Replica)
   - Located in: `Packages/Replica/`

### Package Structure

```
Packages/
├── Replica.lua               # Entry point (auto-detects client/server)
├── Replica/
│   ├── ReplicaClient.luau   # Client-side replica
│   ├── ReplicaServer.luau   # Server-side replica
│   └── ReplicaShared/       # Shared utilities
│       ├── Maid.luau
│       ├── RateLimit.luau
│       ├── Remote.luau
│       └── Signal.luau
├── Signal.lua               # sleitnick/signal
├── FastSignal.lua           # lucasmzreal/fastsignal
└── topbarplus.lua           # topbarplus
```

---

## Usage Examples

### 1. Replica (State Replication)

Replica replaces the networking layer you might have used with Knit RemoteEvents/RemoteFunctions.

#### Server-Side Example

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Replica = require(ReplicatedStorage.Packages.Replica)

-- Create a token (unique identifier for replica type)
local PlayerDataToken = Replica.Token("PlayerData")

-- Create a replica
local playerReplica = Replica.New({
	Token = PlayerDataToken,
	Tags = {
		UserId = player.UserId,
		DisplayName = player.DisplayName
	},
	Data = {
		Coins = 100,
		Level = 1,
		Inventory = {}
	}
})

-- Replicate to all players
playerReplica:Replicate()

-- Or replicate to specific player
-- playerReplica:Subscribe(player)

-- Update data (automatically replicates to clients)
playerReplica:Set({"Coins"}, 250)
playerReplica:SetValues({"Level"}, 2)
playerReplica:TableInsert({"Inventory"}, "Sword")

-- Fire signals to clients
playerReplica:FireAllClients("CoinChanged", 250)

-- Listen for client signals
playerReplica.OnServerEvent:Connect(function(player, ...)
	print("Client", player.Name, "sent:", ...)
end)

-- Destroy when done
playerReplica:Destroy()
```

#### Client-Side Example

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Replica = require(ReplicatedStorage.Packages.Replica)

-- Request data from server
Replica.RequestData()

-- Wait until ready
Replica.OnLocalReady:Connect(function()
	print("Replica system ready!")
end)

-- Listen for new replicas of a specific type
Replica.OnNew("PlayerData", function(replica)
	print("Player data replica received!")
	print("Coins:", replica.Data.Coins)
	print("Level:", replica.Data.Level)
	
	-- Listen for specific value changes
	replica:OnSet({"Coins"}, function(newValue, oldValue)
		print("Coins changed from", oldValue, "to", newValue)
	end)
	
	-- Listen for any changes
	replica:OnChange(function(action, path, param1, param2)
		print("Change:", action, "Path:", path)
		-- action can be: "Set", "SetValues", "TableInsert", "TableRemove"
	end)
	
	-- Listen for client events
	replica.OnClientEvent:Connect(function(...)
		print("Server sent:", ...)
	end)
	
	-- Send signals to server
	replica:FireServer("RequestPurchase", "Sword", 50)
end)
```

---

### 2. Signal (Event Handling)

Use Signal for creating custom events in your code.

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Packages.Signal)

-- Create a signal
local onPlayerScoreChanged = Signal.new()

-- Connect listeners
local connection = onPlayerScoreChanged:Connect(function(player, newScore, oldScore)
	print(player.Name, "score changed from", oldScore, "to", newScore)
end)

-- Fire the signal
onPlayerScoreChanged:Fire(player, 100, 50)

-- Wait for signal
task.spawn(function()
	local player, score = onPlayerScoreChanged:Wait()
	print("Received score update:", player.Name, score)
end)

-- Disconnect
connection:Disconnect()
```

---

### 3. FastSignal (High-Performance Signals)

Use FastSignal when you need maximum performance (e.g., tight loops, frequent events).

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FastSignal = require(ReplicatedStorage.Packages.FastSignal)

-- Create a fast signal
local onHit = FastSignal.new()

-- Connect (use Immediate for synchronous, Deferred for async)
local connection = onHit:Connect(function(part, damage)
	print("Part hit:", part.Name, "Damage:", damage)
end)

-- Fire
onHit:Fire(workspace.Part, 25)

-- Disconnect
connection:Disconnect()

-- Cleanup
onHit:Destroy()
```

---

### 4. TopbarPlus (UI - Unchanged)

TopbarPlus usage remains the same.

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Icon = require(ReplicatedStorage.Packages.topbarplus)

local icon = Icon.new()
	:setImage("rbxassetid://123456789")
	:setOrder(1)
	:setTip("Settings")

icon.selected:Connect(function()
	print("Icon selected!")
end)

icon.deselected:Connect(function()
	print("Icon deselected!")
end)
```

---

## Migration from Knit

### Before (Knit Services)

```lua
-- Server
local Knit = require(ReplicatedStorage.Packages.Knit)

local DataService = Knit.CreateService {
	Name = "DataService",
	Client = {
		CoinChanged = Knit.CreateSignal(),
	},
}

function DataService:KnitStart()
	-- Service started
end

function DataService.Client:GetCoins(player)
	return self.Server:GetPlayerCoins(player)
end

function DataService:GetPlayerCoins(player)
	return 100
end

Knit.Start()
```

### After (Service Pattern + Replica)

```lua
-- Server (src/server/Services/DataService/DataServiceServer.luau)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Replica = require(ReplicatedStorage.Packages.Replica)

type DataServiceType = {
	Initialize: (self: DataServiceType) -> (),
	CreatePlayerData: (self: DataServiceType, player: Player) -> (),
}

local DataService = {} :: DataServiceType

local PlayerDataToken = Replica.Token("PlayerData")
local PlayerReplicas = {} -- [Player] = Replica

function DataService.Initialize(self: DataServiceType)
	-- Service initialization
	print("[DataService] Initialized")
end

function DataService.CreatePlayerData(self: DataServiceType, player: Player)
	local replica = Replica.New({
		Token = PlayerDataToken,
		Tags = { UserId = player.UserId },
		Data = { Coins = 100, Level = 1 }
	})
	
	replica:Replicate()
	PlayerReplicas[player] = replica
end

return DataService :: DataServiceType
```

```lua
-- Client (src/shared/Services/DataService/DataServiceClient.luau)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Replica = require(ReplicatedStorage.Packages.Replica)
local Signal = require(ReplicatedStorage.Packages.Signal)

type DataServiceClientType = {
	Initialize: (self: DataServiceClientType) -> (),
	CoinChanged: typeof(Signal.new()),
}

local DataServiceClient = {
	CoinChanged = Signal.new(),
} :: DataServiceClientType

function DataServiceClient.Initialize(self: DataServiceClientType)
	Replica.RequestData()
	
	Replica.OnNew("PlayerData", function(replica)
		replica:OnSet({"Coins"}, function(newValue, oldValue)
			self.CoinChanged:Fire(newValue, oldValue)
		end)
	end)
end

return DataServiceClient :: DataServiceClientType
```

---

## Migration from Promise

### Before (Promise)

```lua
local Promise = require(ReplicatedStorage.Packages.Promise)

local function fetchData(url)
	return Promise.new(function(resolve, reject)
		task.wait(2)
		resolve("Data loaded!")
	end)
end

fetchData("https://api.example.com")
	:andThen(function(data)
		print(data)
	end)
	:catch(function(err)
		warn("Error:", err)
	end)
```

### After (task library + callbacks)

```lua
local function fetchData(url, callback, errorCallback)
	task.spawn(function()
		task.wait(2)
		local success, result = pcall(function()
			return "Data loaded!"
		end)
		
		if success then
			callback(result)
		else
			errorCallback(result)
		end
	end)
end

fetchData("https://api.example.com",
	function(data)
		print(data)
	end,
	function(err)
		warn("Error:", err)
	end
)
```

Or use native Luau `task` library for simpler async operations:

```lua
task.spawn(function()
	task.wait(2)
	local success, result = pcall(function()
		return "Data loaded!"
	end)
	
	if success then
		print(result)
	else
		warn("Error:", result)
	end
end)
```

---

## Key Differences

### Knit → Service Pattern + Replica

| Feature | Knit | New Approach |
|---------|------|--------------|
| **Services** | `Knit.CreateService{}` | Manual service modules |
| **Networking** | `RemoteSignals`, `RemoteProperties` | Replica (`:Set()`, `:FireClient()`, etc.) |
| **Client Events** | `Service.Client.SignalName` | Replica `OnClientEvent`, Signal |
| **Initialization** | `KnitInit()`, `KnitStart()` | `Initialize()` |

### Promise → task + pcall

| Feature | Promise | task |
|---------|---------|------|
| **Async execution** | `Promise.new()` | `task.spawn()`, `task.defer()` |
| **Error handling** | `:catch()` | `pcall()` |
| **Chaining** | `:andThen()` | Nested callbacks or coroutines |
| **Waiting** | `:await()` | `task.wait()`, coroutines |

---

## Testing Your Migration

1. **Start Roblox Studio**
2. **Sync with Rojo**: `rojo serve`
3. **Test Replica**:
   - Server should create replicas
   - Client should receive them via `Replica.OnNew()`
4. **Check Output**: Look for initialization messages

---

## Troubleshooting

### Replica not found

**Error**: `attempt to index nil with 'Replica'`

**Fix**: Ensure you're requiring from the correct path:
```lua
local Replica = require(ReplicatedStorage.Packages.Replica)
```

### Signal/FastSignal conflicts

If both Signal and FastSignal are installed, be explicit about which one to use:
```lua
local Signal = require(ReplicatedStorage.Packages.Signal)  -- Sleitnick's Signal
local FastSignal = require(ReplicatedStorage.Packages.FastSignal)  -- Lucas's FastSignal
```

### Replica not replicating

Make sure you call:
- **Server**: `replica:Replicate()` or `replica:Subscribe(player)`
- **Client**: `Replica.RequestData()`

---

## Resources

- **Replica Documentation**: https://madstudioroblox.github.io/Replica/
- **Replica GitHub**: https://github.com/MadStudioRoblox/Replica
- **Signal Documentation**: https://sleitnick.github.io/RbxUtil/api/Signal/
- **FastSignal DevForum**: https://devforum.roblox.com/t/fastsignal/1360042

---

## Summary

✅ **Packages Updated**: Removed Knit & Promise, added Replica, Signal, FastSignal  
✅ **Manual Install**: Replica from GitHub  
✅ **Ready to Use**: All packages properly configured  
✅ **TopbarPlus**: Retained and working

Your project is now using a lightweight, modern approach to state replication and event handling!

