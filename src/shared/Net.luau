-- Net: one place to create/find RemoteEvents and RemoteFunctions by name.
-- Server creates them on demand; clients wait for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

local folder: Folder? = nil

local function getFolder(): Folder
	if folder then
		return folder
	end
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild("Net")
		if not existing then
			existing = Instance.new("Folder")
			existing.Name = "Net"
			existing.Parent = ReplicatedStorage
		end
		folder = existing :: Folder
	else
		folder = ReplicatedStorage:WaitForChild("Net") :: Folder
	end
	return folder :: Folder
end

local function get(name: string, className: string): Instance
	local f = getFolder()
	local inst = f:FindFirstChild(name)
	if inst then
		return inst
	end
	if RunService:IsServer() then
		inst = Instance.new(className)
		inst.Name = name
		inst.Parent = f
		return inst
	end
	return f:WaitForChild(name)
end

function Net.event(name: string): RemoteEvent
	return get(name, "RemoteEvent") :: RemoteEvent
end

-- Server-side protection for every RemoteFunction handler, applied automatically
-- when a script writes  Net.func("X").OnServerInvoke = fn :
--   * rate limit: one call per COOLDOWN per player per remote (stops exploiters
--     spamming Rebirth/Respawn/Teleport remotes and lagging the server)
--   * errors inside a handler are caught and logged instead of being thrown
--     back to the client (no server internals leak, no stuck client waits)
local COOLDOWN = 0.25
local lastCall: { [Player]: { [string]: number } } = {}

local function protect(name: string, handler: (...any) -> ...any)
	return function(player: Player, ...)
		local calls = lastCall[player]
		if not calls then
			calls = {}
			lastCall[player] = calls
		end
		local now = os.clock()
		if now - (calls[name] or -math.huge) < COOLDOWN then
			return false, "Slow down!"
		end
		calls[name] = now
		local result = table.pack(pcall(handler, player, ...))
		if not result[1] then
			warn("[Net] " .. name .. " failed for " .. player.Name .. ": " .. tostring(result[2]))
			return false, "Something went wrong, try again"
		end
		return table.unpack(result, 2, result.n)
	end
end

if RunService:IsServer() then
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		lastCall[p] = nil
	end)
end

function Net.func(name: string): RemoteFunction
	local inst = get(name, "RemoteFunction") :: RemoteFunction
	if not RunService:IsServer() then
		return inst
	end
	-- proxy: wrap OnServerInvoke on assignment, forward everything else
	return setmetatable({}, {
		__index = function(_, key)
			local v = (inst :: any)[key]
			if type(v) == "function" then
				return function(_, ...)
					return v(inst, ...)
				end
			end
			return v
		end,
		__newindex = function(_, key, value)
			if key == "OnServerInvoke" and type(value) == "function" then
				(inst :: any).OnServerInvoke = protect(name, value)
			else
				(inst :: any)[key] = value
			end
		end,
	}) :: any
end

return Net
