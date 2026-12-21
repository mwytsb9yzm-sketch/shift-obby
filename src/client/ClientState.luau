-- ClientState: local mirror of this player's saved data, kept in sync by the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)

local ClientState = {}
ClientState.Data = {} :: { [string]: any }
ClientState.Loaded = false
ClientState.Changed = Instance.new("BindableEvent") -- (key, value)

local listeners: { [string]: { (any) -> () } } = {}

function ClientState.get(key: string): any
	return ClientState.Data[key]
end

-- Calls fn now (if loaded) and whenever key changes.
function ClientState.watch(key: string, fn: (any) -> ())
	listeners[key] = listeners[key] or {}
	table.insert(listeners[key], fn)
	if ClientState.Loaded then
		task.spawn(fn, ClientState.Data[key])
	end
end

function ClientState.waitLoaded()
	while not ClientState.Loaded do
		task.wait(0.05)
	end
end

local function fire(key: string, value: any)
	ClientState.Changed:Fire(key, value)
	local list = listeners[key]
	if list then
		for _, fn in list do
			task.spawn(fn, value)
		end
	end
end

local function loadAll(value)
	if type(value) ~= "table" or ClientState.Loaded then
		return
	end
	ClientState.Data = value
	ClientState.Loaded = true
	for k, v in value do
		fire(k, v)
	end
end

task.spawn(function()
	local ok, data = pcall(function()
		return Net.func("GetData"):InvokeServer()
	end)
	if ok then
		loadAll(data)
	end
end)

Net.event("DataSync").OnClientEvent:Connect(function(key: string, value: any)
	if key == "__all" then
		loadAll(value)
	elseif ClientState.Loaded then
		ClientState.Data[key] = value
		fire(key, value)
	end
end)

return ClientState
