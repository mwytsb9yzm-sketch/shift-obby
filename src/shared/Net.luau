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

function Net.func(name: string): RemoteFunction
	return get(name, "RemoteFunction") :: RemoteFunction
end

return Net
