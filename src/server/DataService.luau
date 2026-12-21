-- DataService: loads, caches, syncs and saves player data.
-- * Retries DataStore calls, autosaves, and saves on leave / shutdown.
-- * If a player's data cannot be loaded, they are kicked instead of being
--   given blank data (which would overwrite their real save).
-- * Every change is pushed to that player's client through the "DataSync" remote.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local DataService = {}
DataService.Template = {}
DataService.Profiles = {} :: { [Player]: { [string]: any } }
DataService.Loaded = Instance.new("BindableEvent") -- (player, data)
DataService.Changed = Instance.new("BindableEvent") -- (player, key, value)
DataService.Leaderstats = {} :: { string } -- keys shown on the leaderboard
DataService.NoSave = {} :: { [Player]: boolean }

local store: DataStore? = nil
local syncRemote: RemoteEvent
local AUTOSAVE_SECONDS = 120
local RETRIES = 4

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end
DataService.deepCopy = deepCopy

local function reconcile(data: { [any]: any }, template: { [any]: any })
	for k, v in template do
		if data[k] == nil then
			data[k] = deepCopy(v)
		elseif type(v) == "table" and type(data[k]) == "table" then
			reconcile(data[k], v)
		end
	end
end

local function keyFor(player: Player): string
	return "u_" .. player.UserId
end

local function withRetries(fn: () -> any): (boolean, any)
	local lastErr
	for attempt = 1, RETRIES do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		task.wait(attempt)
	end
	return false, lastErr
end

local function buildLeaderstats(player: Player, data)
	if #DataService.Leaderstats == 0 then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, key in DataService.Leaderstats do
		local v = Instance.new("NumberValue")
		v.Name = key
		v.Value = tonumber(data[key]) or 0
		v.Parent = folder
	end
	folder.Parent = player
end

local function updateLeaderstat(player: Player, key: string, value: any)
	local folder = player:FindFirstChild("leaderstats")
	local v = folder and folder:FindFirstChild(key)
	if v and type(value) == "number" then
		(v :: NumberValue).Value = value
	end
end

local function load(player: Player)
	local data
	if store then
		local ok, result = withRetries(function()
			return (store :: DataStore):GetAsync(keyFor(player))
		end)
		if not ok then
			warn("[DataService] Could not load data for", player.Name, result)
			if RunService:IsStudio() then
				-- Studio without API access: play with temporary data, never save it.
				warn("[DataService] Using temporary data in Studio (enable API access to test saving).")
				DataService.NoSave[player] = true
				result = nil
			else
				player:Kick("We couldn't load your save right now. Please rejoin in a minute — your progress is safe.")
				return
			end
		end
		data = result
	end
	if type(data) ~= "table" then
		data = deepCopy(DataService.Template)
		data.FirstJoin = os.time()
	end
	reconcile(data, DataService.Template)
	data.LastJoin = os.time()
	if not player.Parent then
		return
	end
	DataService.Profiles[player] = data
	buildLeaderstats(player, data)
	syncRemote:FireClient(player, "__all", data)
	DataService.Loaded:Fire(player, data)
end

function DataService.Save(player: Player): boolean
	local data = DataService.Profiles[player]
	if not data or not store or DataService.NoSave[player] then
		return data ~= nil
	end
	local ok, err = withRetries(function()
		(store :: DataStore):UpdateAsync(keyFor(player), function()
			return data
		end)
	end)
	if not ok then
		warn("[DataService] Save failed for", player.Name, err)
	end
	return ok
end

function DataService.Get(player: Player)
	return DataService.Profiles[player]
end

function DataService.WaitFor(player: Player, timeout: number?)
	local deadline = os.clock() + (timeout or 30)
	while player.Parent and not DataService.Profiles[player] and os.clock() < deadline do
		task.wait(0.1)
	end
	return DataService.Profiles[player]
end

-- Set a top-level key and tell the client.
function DataService.Set(player: Player, key: string, value: any)
	local data = DataService.Profiles[player]
	if not data then
		return
	end
	data[key] = value
	updateLeaderstat(player, key, value)
	syncRemote:FireClient(player, key, value)
	DataService.Changed:Fire(player, key, value)
end

function DataService.Increment(player: Player, key: string, amount: number): number?
	local data = DataService.Profiles[player]
	if not data then
		return nil
	end
	local new = (tonumber(data[key]) or 0) + amount
	DataService.Set(player, key, new)
	return new
end

-- Re-send a table key after editing it in place (e.g. data.Owned.Pet = true).
function DataService.Touch(player: Player, key: string)
	local data = DataService.Profiles[player]
	if data then
		DataService.Set(player, key, data[key])
	end
end

function DataService.Init(storeName: string, template: { [string]: any }, leaderstats: { string }?)
	DataService.Template = template
	DataService.Leaderstats = leaderstats or {}
	syncRemote = Net.event("DataSync")
	Net.func("GetData").OnServerInvoke = function(player)
		return DataService.WaitFor(player, 20)
	end

	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(storeName)
	end)
	if ok then
		store = result
	else
		warn("[DataService] DataStores unavailable. In Studio, turn on Game Settings > Security > Enable Studio Access to API Services. Using temporary data.")
	end

	Players.PlayerAdded:Connect(load)
	for _, p in Players:GetPlayers() do
		task.spawn(load, p)
	end

	Players.PlayerRemoving:Connect(function(player)
		DataService.Save(player)
		DataService.Profiles[player] = nil
		DataService.NoSave[player] = nil
	end)

	game:BindToClose(function()
		if RunService:IsStudio() and not store then
			return
		end
		local pending = 0
		for _, p in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				DataService.Save(p)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.2)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for _, p in Players:GetPlayers() do
				task.spawn(DataService.Save, p)
			end
		end
	end)
end

return DataService
