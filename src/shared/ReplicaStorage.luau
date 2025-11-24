-- ReplicaStorage.luau
-- Client-side module for accessing game replicas
-- Provides easy access to LocalData, Leaderboards, and GlobalData replicas

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Replica = require(ReplicatedStorage.Packages.Replica)

type Replica = any

type ReplicaStorage = {
	LocalData: Replica | false,
	Leaderboards: Replica | false,
	GlobalData: Replica | false,
	_initialized: boolean,
	_ready: boolean,
	Init: (self: ReplicaStorage) -> (),
	Retrieve: (self: ReplicaStorage, replicaName: string) -> Replica,
	IsReady: (self: ReplicaStorage) -> boolean,
	WaitForReady: (self: ReplicaStorage) -> (),
}

local ReplicaStorage: ReplicaStorage = {
	LocalData = false,
	Leaderboards = false,
	GlobalData = false,
	_initialized = false,
	_ready = false,
}

-- Initialize replica storage - sets up listeners for replicas
function ReplicaStorage:Init()
	if self._initialized then
		return
	end

	print("[ReplicaStorage] Initializing...")
	self._initialized = true

	-- Setup listeners for each replica type
	Replica.OnNew("LocalData", function(replica: Replica)
		print("[ReplicaStorage] LocalData replica received")
		self.LocalData = replica
		self:_checkReady()
	end)

	Replica.OnNew("Leaderboards", function(replica: Replica)
		print("[ReplicaStorage] Leaderboards replica received")
		self.Leaderboards = replica
		self:_checkReady()
	end)

	Replica.OnNew("GlobalData", function(replica: Replica)
		print("[ReplicaStorage] GlobalData replica received")
		self.GlobalData = replica
		self:_checkReady()
	end)

	-- Request data from server
	Replica.RequestData()
end

-- Check if all essential replicas are ready
function ReplicaStorage:_checkReady()
	-- We require LocalData and Leaderboards at minimum
	if self.LocalData ~= false and self.Leaderboards ~= false then
		if not self._ready then
			self._ready = true
			print("[ReplicaStorage] All essential replicas ready!")
		end
	end
end

-- Retrieve a specific replica by name
function ReplicaStorage:Retrieve(replicaName: string): Replica
	if not self._initialized then
		print(`[ReplicaStorage] Not initialized, initializing now for replica "{replicaName}"...`)
		self:Init()
	end

	-- Wait for the specific replica
	local replica = self[replicaName]
	if not replica then
		print(`[ReplicaStorage] Waiting for replica "{replicaName}"...`)
		repeat
			task.wait()
			replica = self[replicaName]
		until replica ~= false
	end

	return replica
end

-- Check if ReplicaStorage is ready (all essential replicas loaded)
function ReplicaStorage:IsReady(): boolean
	return self._ready
end

-- Wait for ReplicaStorage to be ready
function ReplicaStorage:WaitForReady()
	if not self._initialized then
		self:Init()
	end

	repeat
		task.wait()
	until self._ready
end

return ReplicaStorage

