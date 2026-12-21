-- Shift Obby — server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Server = ServerScriptService.Server
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(Server.DataService)
local Monetization = require(Server.MonetizationService)
local Rewards = require(Server.RewardsService)
local Launch = require(Server.LaunchService)
local MapKit = require(Server.MapKit)
local LightingKit = require(Server.LightingKit)
local World = require(Server.World)

-- Sun world look (the client swaps to a moonlit look when you shift).
LightingKit.apply({
	ClockTime = 15.2,
	GeographicLatitude = 25,
	Brightness = 3,
	Ambient = Color3.fromRGB(90, 80, 110),
	OutdoorAmbient = Color3.fromRGB(150, 140, 170),
	ColorShift_Top = Color3.fromRGB(255, 210, 150),
	EnvironmentDiffuseScale = 0.7,
	EnvironmentSpecularScale = 1,
	Atmosphere = { Density = 0.28, Offset = 0.15, Color = Color3.fromRGB(255, 215, 180), Decay = Color3.fromRGB(150, 120, 200), Glare = 0.4, Haze = 1.4 },
	Bloom = { Intensity = 0.8, Size = 24, Threshold = 1.5 },
	Grade = { Brightness = 0.03, Contrast = 0.1, Saturation = 0.2, TintColor = Color3.fromRGB(255, 246, 236) },
	SunRays = { Intensity = 0.1, Spread = 0.7 },
	Sky = { StarCount = 3000, SunAngularSize = 16, MoonAngularSize = 18 },
	Clouds = { Cover = 0.55, Density = 0.6, Color = Color3.fromRGB(255, 240, 230) },
})

local world = World.build()

local template = Launch.ExtendTemplate(Rewards.ExtendTemplate(Monetization.ExtendTemplate({
	Stage = 1,
	MaxStage = 1,
	Coins = 0,
	Wins = 0,
	OwnedTrails = { Sunbeam = true },
	EquippedTrail = "Sunbeam",
	BestTime = 0,
})))
DataService.Init(Config.DataStore, template, { "Stage", "Wins" })

local toast = Net.event("Toast")
local offerSkip = Net.event("OfferSkip")
local finished = Net.event("Finished")

local deathsOnStage: { [Player]: number } = {}
local runStart: { [Player]: number } = {}
local finishedRun: { [Player]: boolean } = {}

local function coinMult(player: Player): number
	local m = 1
	if Monetization.HasPass(player, "VIP") then
		m *= 2
	end
	if Monetization.HasPass(player, "DoubleCoins") then
		m *= 2
	end
	return m
end

local function teleportToStage(player: Player)
	local data = DataService.Get(player)
	local character = player.Character
	if not data or not character then
		return
	end
	local cp = world.Checkpoints[data.Stage] or world.Checkpoints[1]
	character:PivotTo(cp.CFrame * CFrame.new(0, 4, 0))
end

-- Trails -----------------------------------------------------------------------
local function trailColors(player: Player, name: string): ColorSequence?
	if name == "Rainbow" and Monetization.HasPass(player, "RainbowTrail") then
		local keys = {}
		for i = 0, 6 do
			table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 0.8, 1)))
		end
		return ColorSequence.new(keys)
	elseif name == "VIP Gold" and Monetization.HasPass(player, "VIP") then
		return ColorSequence.new(Color3.fromRGB(255, 240, 150), Color3.fromRGB(255, 170, 40))
	end
	for _, t in Config.Trails do
		if t.Name == name then
			return ColorSequence.new(t.A, t.B)
		end
	end
	return nil
end

local function applyTrail(player: Player)
	local data = DataService.Get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not data or not root then
		return
	end
	local old = root:FindFirstChild("PlayerTrail")
	if old then
		old:Destroy()
	end
	local colors = trailColors(player, data.EquippedTrail)
	if not colors then
		return
	end
	local a0 = root:FindFirstChild("TrailTop") or Instance.new("Attachment")
	a0.Name = "TrailTop"
	;(a0 :: Attachment).Position = Vector3.new(0, 0.9, 0)
	a0.Parent = root
	local a1 = root:FindFirstChild("TrailBottom") or Instance.new("Attachment")
	a1.Name = "TrailBottom"
	;(a1 :: Attachment).Position = Vector3.new(0, -0.9, 0)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Name = "PlayerTrail"
	trail.Attachment0 = a0 :: Attachment
	trail.Attachment1 = a1 :: Attachment
	trail.Color = colors
	trail.LightEmission = 0.8
	trail.Lifetime = 0.6
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Parent = root
end

-- Gear from passes ------------------------------------------------------------
local function makeCoil(name: string, color: Color3, onEquip: (Humanoid) -> (), onUnequip: (Humanoid) -> ()): Tool
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1, 2.2, 1)
	handle.Color = color
	handle.Material = Enum.Material.Neon
	handle.CanCollide = false
	handle.Parent = tool
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 8
	light.Parent = handle
	tool.Equipped:Connect(function()
		local hum = tool.Parent and tool.Parent:FindFirstChildOfClass("Humanoid")
		if hum then
			onEquip(hum)
		end
	end)
	tool.Unequipped:Connect(function()
		local character = tool.Parent and tool.Parent.Parent
		local hum = (character and character:IsA("Player")) and (character :: Player).Character and ((character :: Player).Character :: Model):FindFirstChildOfClass("Humanoid")
		if hum then
			onUnequip(hum)
		end
	end)
	return tool
end

local function giveGear(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	if Monetization.HasPass(player, "SpeedCoil") and not backpack:FindFirstChild("Speed Coil") then
		makeCoil("Speed Coil", Color3.fromRGB(90, 200, 255), function(h)
			h.WalkSpeed = 24
		end, function(h)
			h.WalkSpeed = 16
		end).Parent = backpack
	end
	if Monetization.HasPass(player, "GravityCoil") and not backpack:FindFirstChild("Gravity Coil") then
		makeCoil("Gravity Coil", Color3.fromRGB(170, 120, 255), function(h)
			h.UseJumpPower = true
			h.JumpPower = 75
		end, function(h)
			h.UseJumpPower = true
			h.JumpPower = 50
		end).Parent = backpack
	end
end

-- Characters -------------------------------------------------------------------
local function onCharacter(player: Player, character: Model)
	local hum = character:WaitForChild("Humanoid") :: Humanoid
	character:WaitForChild("HumanoidRootPart")
	DataService.WaitFor(player)
	task.wait()
	teleportToStage(player)
	applyTrail(player)
	giveGear(player)
	if Monetization.HasPass(player, "VIP") then
		local head = character:FindFirstChild("Head") :: BasePart?
		if head then
			MapKit.billboard(head, "VIP", Color3.fromRGB(255, 205, 70), Vector2.new(3, 1), 2.4)
		end
	end
	local data = DataService.Get(player)
	if data and data.Stage == 1 then
		runStart[player] = os.clock()
		finishedRun[player] = false
	end
	hum.Died:Connect(function()
		deathsOnStage[player] = (deathsOnStage[player] or 0) + 1
		if deathsOnStage[player] == Config.SkipOfferDeaths then
			offerSkip:FireClient(player)
		end
	end)
end

local function setupPlayer(player: Player)
	player.CharacterAdded:Connect(function(c)
		onCharacter(player, c)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end
Players.PlayerAdded:Connect(setupPlayer)
for _, p in Players:GetPlayers() do
	setupPlayer(p)
end
Players.PlayerRemoving:Connect(function(p)
	deathsOnStage[p] = nil
	runStart[p] = nil
	finishedRun[p] = nil
end)

-- Checkpoints ------------------------------------------------------------------
for stage, pad in world.Checkpoints do
	pad.Touched:Connect(function(hit)
		local player = MapKit.playerFromHit(hit)
		local data = player and DataService.Get(player)
		if not player or not data or stage <= data.Stage then
			return
		end
		DataService.Set(player, "Stage", stage)
		deathsOnStage[player] = 0
		if stage == 2 then
			Launch.funnel(player, 3, "Reached stage 2")
		elseif stage == 5 then
			Launch.funnel(player, 4, "Reached stage 5")
		elseif stage == 10 then
			Launch.funnel(player, 5, "Reached stage 10")
			Launch.badge(player, "Stage10")
		end
		if stage > data.MaxStage then
			DataService.Set(player, "MaxStage", stage)
			local coins = Config.stageCoins(stage) * coinMult(player)
			DataService.Increment(player, "Coins", coins)
			toast:FireClient(player, "Stage " .. stage .. "!  +" .. coins .. " coins", "good")
		else
			toast:FireClient(player, "Stage " .. stage, "accent")
		end
	end)
end

world.FinishSensor.Touched:Connect(function(hit)
	local player = MapKit.playerFromHit(hit)
	local data = player and DataService.Get(player)
	if not player or not data or finishedRun[player] or data.Stage < Config.TotalStages then
		return
	end
	finishedRun[player] = true
	DataService.Increment(player, "Wins", 1)
	local coins = Config.FinishCoins * coinMult(player)
	DataService.Increment(player, "Coins", coins)
	local elapsed = runStart[player] and (os.clock() - runStart[player]) or 0
	if elapsed > 0 and (data.BestTime == 0 or elapsed < data.BestTime) then
		DataService.Set(player, "BestTime", math.floor(elapsed))
	end
	finished:FireClient(player, math.floor(elapsed), coins)
	Launch.badge(player, "Finished")
	Launch.funnel(player, 6, "Finished the obby")
end)

-- Remotes -----------------------------------------------------------------------
Net.func("RestartRun").OnServerInvoke = function(player)
	local data = DataService.Get(player)
	if not data then
		return false
	end
	DataService.Set(player, "Stage", 1)
	player:LoadCharacter()
	return true
end

Net.func("BuyTrail").OnServerInvoke = function(player, name: string)
	local data = DataService.Get(player)
	if not data then
		return false, "Not ready"
	end
	for _, t in Config.Trails do
		if t.Name == name then
			if not data.OwnedTrails[name] then
				if data.Coins < t.Cost then
					return false, "Not enough coins"
				end
				DataService.Increment(player, "Coins", -t.Cost)
				data.OwnedTrails[name] = true
				DataService.Touch(player, "OwnedTrails")
			end
			DataService.Set(player, "EquippedTrail", name)
			applyTrail(player)
			return true, "Equipped " .. name
		end
	end
	if (name == "Rainbow" and Monetization.HasPass(player, "RainbowTrail")) or (name == "VIP Gold" and Monetization.HasPass(player, "VIP")) then
		DataService.Set(player, "EquippedTrail", name)
		applyTrail(player)
		return true, "Equipped " .. name
	end
	return false, "Locked"
end

-- Passes & products ---------------------------------------------------------------
Monetization.PassHandlers.SpeedCoil = giveGear
Monetization.PassHandlers.GravityCoil = giveGear
Monetization.PassHandlers.RainbowTrail = function(player)
	DataService.Set(player, "EquippedTrail", "Rainbow")
	applyTrail(player)
end
Monetization.PassHandlers.VIP = function(player)
	DataService.Set(player, "EquippedTrail", "VIP Gold")
	applyTrail(player)
end

local function skip(player: Player, count: number)
	local data = DataService.Get(player)
	local target = math.min(Config.TotalStages, data.Stage + count)
	DataService.Set(player, "Stage", target)
	if target > data.MaxStage then
		DataService.Set(player, "MaxStage", target)
	end
	deathsOnStage[player] = 0
	task.defer(teleportToStage, player)
end
Monetization.ProductHandlers.SkipStage = function(player)
	skip(player, 1)
end
Monetization.ProductHandlers.Skip5 = function(player)
	skip(player, 5)
end
Monetization.ProductHandlers.CoinsSmall = function(player)
	DataService.Increment(player, "Coins", 500)
end
Monetization.ProductHandlers.CoinsLarge = function(player)
	DataService.Increment(player, "Coins", 4000)
end

Monetization.Init(Config)
Rewards.Init(Config)
Launch.Init(Config)
print("[ShiftObby] Server ready")
