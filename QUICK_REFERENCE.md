# Quick Reference - New Packages

## Requiring Packages

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Replica (auto-detects client/server)
local Replica = require(ReplicatedStorage.Packages.Replica)

-- Signal (sleitnick)
local Signal = require(ReplicatedStorage.Packages.Signal)

-- FastSignal (high-performance)
local FastSignal = require(ReplicatedStorage.Packages.FastSignal)

-- TopbarPlus (unchanged)
local Icon = require(ReplicatedStorage.Packages.topbarplus)
```

---

## Replica Cheat Sheet

### Server

```lua
-- Create token
local Token = Replica.Token("MyData")

-- Create replica
local replica = Replica.New({
	Token = Token,
	Data = { value = 100 }
})

-- Replicate
replica:Replicate()  -- All players
-- OR
replica:Subscribe(player)  -- Specific player

-- Update data
replica:Set({"value"}, 200)

-- Fire to clients
replica:FireAllClients("event", "data")

-- Listen to client
replica.OnServerEvent:Connect(function(player, ...)
	-- Handle client message
end)
```

### Client

```lua
-- Request data
Replica.RequestData()

-- Listen for replicas
Replica.OnNew("MyData", function(replica)
	print(replica.Data.value)
	
	-- Listen for changes
	replica:OnSet({"value"}, function(new, old)
		print("Changed:", new)
	end)
	
	-- Fire to server
	replica:FireServer("request", 123)
end)
```

---

## Signal Cheat Sheet

```lua
-- Create
local signal = Signal.new()

-- Connect
local conn = signal:Connect(function(...)
	print(...)
end)

-- Fire
signal:Fire("hello", 123)

-- Wait
local result = signal:Wait()

-- Disconnect
conn:Disconnect()
```

---

## FastSignal Cheat Sheet

```lua
-- Create
local signal = FastSignal.new()

-- Connect
local conn = signal:Connect(function(...)
	print(...)
end)

-- Fire
signal:Fire("hello", 123)

-- Disconnect
conn:Disconnect()

-- Destroy
signal:Destroy()
```

---

## Common Patterns

### Service with Replica

```lua
-- Server
local DataService = {}
local PlayerReplicas = {}

function DataService.Initialize(self)
	local Token = Replica.Token("PlayerData")
	
	game.Players.PlayerAdded:Connect(function(player)
		local replica = Replica.New({
			Token = Token,
			Data = { coins = 0 }
		})
		replica:Subscribe(player)
		PlayerReplicas[player] = replica
	end)
end

return DataService
```

```lua
-- Client
local DataServiceClient = {}

function DataServiceClient.Initialize(self)
	Replica.RequestData()
	
	Replica.OnNew("PlayerData", function(replica)
		-- Use replica.Data
	end)
end

return DataServiceClient
```

---

## Migration Quick Tips

1. **Knit Services** → Manual service modules with `Initialize()`
2. **RemoteSignals** → Replica `:FireClient()`, `:FireServer()`
3. **Promises** → `task.spawn()` + `pcall()`
4. **Events** → Signal or FastSignal

---

See `PACKAGES_MIGRATION_GUIDE.md` for detailed examples!

