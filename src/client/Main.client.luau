-- Shift Obby — client: world shifting, lighting swap, HUD, shops.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Format)
local UIKit = require(script.Parent.UIKit)
local ClientState = require(script.Parent.ClientState)
local Cinematic = require(script.Parent.Cinematic)

local player = Players.LocalPlayer

UIKit.setTheme({
	Primary = Color3.fromRGB(255, 175, 70),
	Accent = Color3.fromRGB(120, 150, 255),
	Dark = Color3.fromRGB(26, 24, 44),
	Panel = Color3.fromRGB(40, 36, 66),
})

-- World shifting -------------------------------------------------------------
-- Two complete lighting looks. Sun: warm, high key, soft haze.
-- Moon: cool blue key from a big moon, deep contrast, glowing edges.
-- Swapping the whole palette (not just the platforms) makes the shift feel
-- like a scene change in a film.
local LOOKS = {
	Sun = {
		Lighting = { ClockTime = 15.2, Brightness = 3, Ambient = Color3.fromRGB(90, 80, 110), OutdoorAmbient = Color3.fromRGB(150, 140, 170), ExposureCompensation = 0 },
		Atmosphere = { Density = 0.28, Color = Color3.fromRGB(255, 215, 180), Decay = Color3.fromRGB(150, 120, 200), Haze = 1.4, Glare = 0.4 },
		Grade = { TintColor = Color3.fromRGB(255, 246, 236), Saturation = 0.2, Contrast = 0.1 },
	},
	Moon = {
		Lighting = { ClockTime = 0.4, Brightness = 1.6, Ambient = Color3.fromRGB(40, 50, 100), OutdoorAmbient = Color3.fromRGB(80, 100, 170), ExposureCompensation = 0.35 },
		Atmosphere = { Density = 0.36, Color = Color3.fromRGB(110, 140, 220), Decay = Color3.fromRGB(30, 20, 80), Haze = 2, Glare = 0 },
		Grade = { TintColor = Color3.fromRGB(210, 225, 255), Saturation = 0.1, Contrast = 0.22 },
	},
}

local currentWorld = "Sun"
local lastShift = 0

local function setPartState(part: BasePart, active: boolean, isTrim: boolean)
	if isTrim then
		part.Transparency = active and 0 or 0.85
		return
	end
	if part:GetAttribute("BaseTransparency") == nil then
		part:SetAttribute("BaseTransparency", part.Transparency)
	end
	part.CanCollide = active
	part.Transparency = active and part:GetAttribute("BaseTransparency") or 0.82
end

local function refreshParts()
	for _, w in { "Sun", "Moon" } do
		local active = w == currentWorld
		for _, p in CollectionService:GetTagged(w) do
			setPartState(p, active, false)
		end
		for _, p in CollectionService:GetTagged(w .. "Trim") do
			setPartState(p, active, true)
		end
	end
end

local flash = UIKit.frame(UIKit.screen("Flash", 30), { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1 })

local worldLabel: TextLabel

local function applyLook(instant: boolean)
	local look = LOOKS[currentWorld]
	local info = TweenInfo.new(instant and 0 or 0.45, Enum.EasingStyle.Quad)
	TweenService:Create(Lighting, info, look.Lighting):Play()
	local atmo = Lighting:FindFirstChild("Atmosphere")
	if atmo then
		TweenService:Create(atmo, info, look.Atmosphere):Play()
	end
	local grade = Lighting:FindFirstChild("Grade")
	if grade then
		TweenService:Create(grade, info, look.Grade):Play()
	end
end

local function shift(to: string?)
	if os.clock() - lastShift < Config.ShiftCooldown and not to then
		return
	end
	lastShift = os.clock()
	currentWorld = to or (currentWorld == "Sun" and "Moon" or "Sun")
	refreshParts()
	applyLook(to ~= nil)
	if not to then
		flash.BackgroundColor3 = currentWorld == "Sun" and Color3.fromRGB(255, 220, 150) or Color3.fromRGB(140, 160, 255)
		flash.BackgroundTransparency = 0.55
		TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		UIKit.sound("swoosh", 0.45, currentWorld == "Sun" and 1.2 or 0.8)
	end
	if worldLabel then
		worldLabel.Text = currentWorld == "Sun" and "SUN" or "MOON"
		worldLabel.TextColor3 = currentWorld == "Sun" and Color3.fromRGB(255, 200, 100) or Color3.fromRGB(150, 170, 255)
	end
end

local refreshQueued = false
local function queueRefresh()
	if refreshQueued then
		return
	end
	refreshQueued = true
	task.delay(0.2, function()
		refreshQueued = false
		refreshParts()
	end)
end
for _, tag in { "Sun", "Moon", "SunTrim", "MoonTrim" } do
	CollectionService:GetInstanceAddedSignal(tag):Connect(queueRefresh)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonX then
		shift()
	end
end)

player.CharacterAdded:Connect(function()
	shift("Sun")
end)
task.defer(function()
	task.wait(1)
	shift("Sun")
end)

-- HUD -------------------------------------------------------------------------
local hud = UIKit.screen("HUD", 5)
local stageLabel = UIKit.pill(hud, "#", "good", UDim2.fromOffset(20, 70), 180)
local coinsLabel = UIKit.pill(hud, "$", "gold", UDim2.fromOffset(20, 124), 180)
local timerLabel = UIKit.label(hud, "0:00", { Size = UDim2.fromOffset(160, 34), Position = UDim2.new(0.5, 0, 0, 12), AnchorPoint = Vector2.new(0.5, 0), Font = UIKit.Theme.Font })

local shiftButton = UIKit.button(hud, "SHIFT", "accent", function()
	shift()
end, { Size = UDim2.fromOffset(150, 70), Position = UDim2.new(1, -170, 1, -190) })
worldLabel = UIKit.label(hud, "SUN", { Size = UDim2.fromOffset(150, 30), Position = UDim2.new(1, -170, 1, -222), TextColor3 = Color3.fromRGB(255, 200, 100) })
if not UserInputService.TouchEnabled then
	shiftButton.Text = "SHIFT (Q)"
end

ClientState.watch("Stage", function(v)
	stageLabel.Text = (v or 1) .. " / " .. Config.TotalStages
end)
ClientState.watch("Coins", function(v)
	coinsLabel.Text = Format.short(v or 0)
end)

local runStartClock = os.clock()
player.CharacterAdded:Connect(function()
	if (ClientState.get("Stage") or 1) == 1 then
		runStartClock = os.clock()
	end
end)
task.spawn(function()
	while true do
		timerLabel.Text = Format.time(os.clock() - runStartClock)
		task.wait(0.25)
	end
end)

-- Menus -----------------------------------------------------------------------
local menu = UIKit.screen("Menus", 10)

local function clear(frame: Instance)
	for _, c in frame:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local trails = UIKit.panel(menu, "Trails", UDim2.fromOffset(660, 440), Vector2.new(190, 200))
local buyTrail = Net.func("BuyTrail")
local function rebuildTrails()
	clear(trails.Content)
	local owned = ClientState.get("OwnedTrails") or {}
	local equipped = ClientState.get("EquippedTrail")
	local order = 0
	local function add(name: string, desc: string, price: string, color: Color3, onBuy: () -> ())
		order += 1
		UIKit.card(trails.Content, { Title = name, Desc = desc, Price = price, Color = color, Order = order, OnBuy = onBuy })
	end
	for _, t in Config.Trails do
		local isOwned = owned[t.Name] == true
		add(t.Name, isOwned and "Owned" or "Coins", equipped == t.Name and "EQUIPPED" or (isOwned and "Equip" or Format.short(t.Cost)), t.A, function()
			local ok, msg = buyTrail:InvokeServer(t.Name)
			UIKit.toast(msg, ok and "good" or "bad")
		end)
	end
	local hasRainbow = player:GetAttribute("Pass_RainbowTrail")
	add("Rainbow", "Game pass", equipped == "Rainbow" and "EQUIPPED" or (hasRainbow and "Equip" or UIKit.robux(Config.PassInfo.RainbowTrail.Price)), Color3.fromRGB(255, 120, 200), function()
		if hasRainbow then
			local ok, msg = buyTrail:InvokeServer("Rainbow")
			UIKit.toast(msg, ok and "good" or "bad")
		else
			UIKit.promptPass("RainbowTrail")
		end
	end)
	local hasVIP = player:GetAttribute("Pass_VIP")
	add("VIP Gold", "VIP only", equipped == "VIP Gold" and "EQUIPPED" or (hasVIP and "Equip" or UIKit.robux(Config.PassInfo.VIP.Price)), Color3.fromRGB(255, 205, 70), function()
		if hasVIP then
			local ok, msg = buyTrail:InvokeServer("VIP Gold")
			UIKit.toast(msg, ok and "good" or "bad")
		else
			UIKit.promptPass("VIP")
		end
	end)
end
ClientState.watch("OwnedTrails", rebuildTrails)
ClientState.watch("EquippedTrail", rebuildTrails)

local store = UIKit.panel(menu, "Store", UDim2.fromOffset(700, 460), Vector2.new(200, 210))
local function rebuildStore()
	clear(store.Content)
	local order = 0
	local function add(name: string, info, isPass: boolean)
		order += 1
		local owned = isPass and player:GetAttribute("Pass_" .. name)
		UIKit.card(store.Content, {
			Title = info.Title,
			Desc = info.Desc,
			Price = owned and "OWNED" or UIKit.robux(info.Price),
			Color = info.Color,
			Order = order,
			OnBuy = function()
				if isPass then
					UIKit.promptPass(name)
				else
					UIKit.promptProduct(name)
				end
			end,
		})
	end
	add("SkipStage", Config.ProductInfo.SkipStage, false)
	add("Skip5", Config.ProductInfo.Skip5, false)
	for _, name in { "VIP", "SpeedCoil", "GravityCoil", "DoubleCoins", "RainbowTrail" } do
		add(name, Config.PassInfo[name], true)
	end
	add("CoinsSmall", Config.ProductInfo.CoinsSmall, false)
	add("CoinsLarge", Config.ProductInfo.CoinsLarge, false)
end
rebuildStore()
player.AttributeChanged:Connect(function(attr)
	if attr:sub(1, 5) == "Pass_" then
		rebuildStore()
		rebuildTrails()
	end
end)

UIKit.menuButton(menu, "Trails", "primary", UDim2.new(0, 20, 0.4, 0), trails.toggle)
UIKit.menuButton(menu, "Store", "gold", UDim2.new(0, 20, 0.4, 60), store.toggle)
UIKit.menuButton(menu, "Skip", "good", UDim2.new(0, 20, 0.4, 120), function()
	UIKit.promptProduct("SkipStage")
end)

-- "Stuck?" offer after several deaths on one stage
local offer = UIKit.frame(menu, {
	Size = UDim2.fromOffset(340, 120),
	Position = UDim2.new(0.5, 0, 0.72, 0),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = UIKit.Theme.Dark,
	Visible = false,
})
UIKit.corner(offer, 16)
UIKit.stroke(offer, UIKit.Theme.Good, 3)
UIKit.label(offer, "Stuck? Skip this stage!", { Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 8) })
UIKit.button(offer, UIKit.robux(Config.ProductInfo.SkipStage.Price), "good", function()
	offer.Visible = false
	UIKit.promptProduct("SkipStage")
end, { Size = UDim2.new(0.55, -15, 0, 50), Position = UDim2.new(0, 10, 0, 56) })
UIKit.button(offer, "No thanks", "bad", function()
	offer.Visible = false
end, { Size = UDim2.new(0.45, -15, 0, 50), Position = UDim2.new(0.55, 5, 0, 56) })
Net.event("OfferSkip").OnClientEvent:Connect(function()
	offer.Visible = true
	task.delay(10, function()
		offer.Visible = false
	end)
end)

-- Finish screen
local finishPanel = UIKit.panel(menu, "You Win!", UDim2.fromOffset(460, 320))
local finishText = UIKit.label(finishPanel.Content, "", { Size = UDim2.new(1, 0, 0, 130), Font = UIKit.Theme.BodyFont })
UIKit.button(finishPanel.Content, "Play Again", "good", function()
	finishPanel.close()
	Net.func("RestartRun"):InvokeServer()
end, { Size = UDim2.new(1, 0, 0, 60) })
Net.event("Finished").OnClientEvent:Connect(function(seconds, coins)
	local best = ClientState.get("BestTime") or 0
	finishText.Text = string.format("Time: %s\nBest: %s\n+%s coins", Format.time(seconds), Format.time(best > 0 and best or seconds), Format.short(coins))
	finishPanel.open()
	UIKit.sound("ping", 0.6, 0.8)
end)

-- Intro + grading
task.spawn(function()
	ClientState.waitLoaded()
	if (ClientState.get("MaxStage") or 1) <= 1 then
		Cinematic.playIntro("SHIFT OBBY", "Sun and Moon. Swap worlds to survive.")
		shift("Sun")
	end
end)
