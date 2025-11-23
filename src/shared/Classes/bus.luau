--[[
	Basic Event Bus Class
	Allows communication between different parts of the application through events
]]

local Bus = {}
Bus.__index = Bus

--[[
	Creates a new Bus instance
	@return Bus
]]
function Bus.new()
	local self = setmetatable({}, Bus)
	self._connections = {}
	self._connectionId = 0
	return self
end

--[[
	Subscribes to an event
	@param eventName string - The name of the event to listen to
	@param callback function - The function to call when the event fires
	@return Connection - A connection object that can be used to disconnect
]]
function Bus:on(eventName: string, callback: (...any) -> ())
	if not self._connections[eventName] then
		self._connections[eventName] = {}
	end

	self._connectionId += 1
	local connectionId = self._connectionId

	local connection = {
		id = connectionId,
		eventName = eventName,
		callback = callback,
		disconnect = function()
			if self._connections[eventName] then
				self._connections[eventName][connectionId] = nil
			end
		end,
	}

	self._connections[eventName][connectionId] = connection
	return connection
end

--[[
	Fires an event, calling all registered callbacks
	@param eventName string - The name of the event to fire
	@param ... any - Arguments to pass to the callbacks
]]
function Bus:fire(eventName: string, ...)
	local connections = self._connections[eventName]
	if not connections then
		return
	end

	for _, connection in pairs(connections) do
		if connection and connection.callback then
			connection.callback(...)
		end
	end
end

--[[
	Waits for an event to fire and returns the arguments
	@param eventName string - The name of the event to wait for
	@return ...any - The arguments passed when the event was fired
]]
function Bus:wait(eventName: string)
	local thread = coroutine.running()
	local connection

	connection = self:on(eventName, function(...)
		connection:disconnect()
		coroutine.resume(thread, ...)
	end)

	return coroutine.yield()
end

--[[
	Disconnects all connections for a specific event
	@param eventName string - The name of the event to disconnect all listeners from
]]
function Bus:disconnectAll(eventName: string)
	if self._connections[eventName] then
		self._connections[eventName] = {}
	end
end

--[[
	Disconnects all connections from all events
]]
function Bus:disconnectAllEvents()
	self._connections = {}
end

return Bus
