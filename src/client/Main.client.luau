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
local Animator = require(script.Parent.Animator)
local RewardsUI = require(script.Parent.RewardsUI)
local Guide = require(script.Parent.Guide)
local SettingsUI = require(script.Parent.SettingsUI)

local player = Players.LocalPlayer
Animator.start()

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
local shift: (string?) -> ()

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

shift = function(to: string?)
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
local menu = UIKit.screen("Menus", 10)
local store -- forward-declared for the "+" button

local _, coinsCounter = UIKit.currency(hud, "\u{1FA99}", "gold", UDim2.fromOffset(34, 30), function()
	store.open()
end, 240)

-- Stage progress: a wide bar at the top centre shows how far up the tower you are
local progress = UIKit.bar(hud, "good", UDim2.new(0.5, 0, 0, 20), UDim2.fromOffset(420, 40), Vector2.new(0.5, 0))
local flag = UIKit.frame(progress.Frame, { Size = UDim2.fromOffset(52, 52), Position = UDim2.new(0, -22, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = UIKit.Theme.Good, ZIndex = 5 })
UIKit.corner(flag, 26)
UIKit.stroke(flag, UIKit.darker(UIKit.Theme.Good, 0.55), 3)
UIKit.label(flag, "\u{1F6A9}", { Size = UDim2.fromScale(0.74, 0.74), Position = UDim2.fromScale(0.13, 0.13), ZIndex = 6, MaxText = 28 }, 0)
local timerLabel = UIKit.label(hud, "\u{23F1}\u{FE0F} 0:00", { Size = UDim2.fromOffset(180, 30), Position = UDim2.new(0.5, 0, 0, 66), AnchorPoint = Vector2.new(0.5, 0), MaxText = 24 }, 3)

-- Big round SHIFT button, bottom-right where the thumb rests on mobile
local shiftButton = UIKit.button(hud, "\u{2600}\u{FE0F}", "gold", function()
	shift()
end, { Size = UDim2.fromOffset(120, 120), Position = UDim2.new(1, -40, 1, -170), AnchorPoint = Vector2.new(1, 1) }, 54)
UIKit.corner(shiftButton, 60)
worldLabel = UIKit.label(hud, "SUN", { Size = UDim2.fromOffset(160, 30), Position = UDim2.new(1, -20, 1, -296), AnchorPoint = Vector2.new(1, 1), TextColor3 = Color3.fromRGB(255, 200, 100), MaxText = 26 }, 3)
local shiftHint = UIKit.label(hud, UserInputService.TouchEnabled and "TAP TO SHIFT" or "PRESS Q", { Size = UDim2.fromOffset(160, 22), Position = UDim2.new(1, -20, 1, -144), AnchorPoint = Vector2.new(1, 0), Font = UIKit.Theme.BodyFont, MaxText = 16 }, 2)
local baseShift = shift
shift = function(to)
	baseShift(to)
	local sun = currentWorld == "Sun"
	shiftButton.Text = sun and "\u{2600}\u{FE0F}" or "\u{1F319}"
	UIKit.setButtonColor(shiftButton, sun and "gold" or "accent")
end
shiftHint.TextTransparency = 0.2

ClientState.watch("Stage", function(v)
	local stage = v or 1
	progress.set((stage - 1) / math.max(1, Config.TotalStages - 1), "Stage " .. stage .. " / " .. Config.TotalStages)
end)
ClientState.watch("Coins", function(v)
	coinsCounter.set(v or 0)
end)

local runStartClock = os.clock()
player.CharacterAdded:Connect(function()
	if (ClientState.get("Stage") or 1) == 1 then
		runStartClock = os.clock()
	end
end)
task.spawn(function()
	while true do
		timerLabel.Text = "\u{23F1}\u{FE0F} " .. Format.time(os.clock() - runStartClock)
		task.wait(0.25)
	end
end)

-- Menus -----------------------------------------------------------------------
local function clear(frame: Instance)
	for _, c in frame:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local trails = UIKit.panel(menu, "Trails", UDim2.fromOffset(720, 480), Vector2.new(210, 250), "\u{2728}")
local buyTrail = Net.func("BuyTrail")
local function rebuildTrails()
	clear(trails.Content)
	local owned = ClientState.get("OwnedTrails") or {}
	local equipped = ClientState.get("EquippedTrail")
	local coins = ClientState.get("Coins") or 0
	local order = 0
	local function add(info)
		order += 1
		info.Order = order
		UIKit.card(trails.Content, info)
	end
	local function equip(name)
		local ok, msg = buyTrail:InvokeServer(name)
		UIKit.toast(msg or "", ok and "good" or "bad")
	end
	for _, t in Config.Trails do
		local isOwned = owned[t.Name] == true
		local isEq = equipped == t.Name
		add({
			Title = t.Name,
			Desc = isOwned and "Owned" or "Unlock with coins",
			Price = isEq and "EQUIPPED" or (isOwned and "Equip" or ("\u{1FA99} " .. Format.short(t.Cost))),
			Color = t.A,
			Icon = "\u{2728}",
			State = isEq and "equipped" or (isOwned and "owned" or (coins >= t.Cost and "buy" or "locked")),
			OnBuy = function()
				equip(t.Name)
			end,
		})
	end
	for _, special in { { "Rainbow", "RainbowTrail", "\u{1F308}", Color3.fromRGB(255, 120, 200), "Game pass" }, { "VIP Gold", "VIP", "\u{1F451}", Color3.fromRGB(255, 205, 70), "VIP only" } } do
		local name, pass, icon, col, desc = special[1], special[2], special[3], special[4], special[5]
		local has = player:GetAttribute("Pass_" .. pass)
		local isEq = equipped == name
		add({
			Title = name,
			Desc = desc,
			Price = isEq and "EQUIPPED" or (has and "Equip" or UIKit.robux(Config.PassInfo[pass].Price)),
			Color = col,
			Icon = icon,
			Badge = (not has) and "PASS" or nil,
			State = isEq and "equipped" or (has and "owned" or "buy"),
			OnBuy = function()
				if has then
					equip(name)
				else
					UIKit.promptPass(pass)
				end
			end,
		})
	end
end
ClientState.watch("OwnedTrails", rebuildTrails)
ClientState.watch("EquippedTrail", rebuildTrails)
local trailsDirty = false
ClientState.watch("Coins", function()
	if trailsDirty then
		return
	end
	trailsDirty = true
	task.delay(0.6, function()
		trailsDirty = false
		rebuildTrails()
	end)
end)

store = UIKit.panel(menu, "Store", UDim2.fromOffset(780, 500), Vector2.new(220, 260), "\u{1F6D2}")
local function rebuildStore()
	UIKit.storeCards(store.Content, {
		{ kind = "product", name = "SkipStage", icon = "\u{23ED}\u{FE0F}" },
		{ kind = "product", name = "Skip5", icon = "\u{1F680}", badge = "BEST" },
		{ kind = "pass", name = "VIP", icon = "\u{1F451}", badge = "POPULAR" },
		{ kind = "pass", name = "SpeedCoil", icon = "\u{26A1}" },
		{ kind = "pass", name = "GravityCoil", icon = "\u{1FA90}" },
		{ kind = "pass", name = "DoubleCoins", icon = "\u{1F4B0}" },
		{ kind = "pass", name = "RainbowTrail", icon = "\u{1F308}" },
		{ kind = "product", name = "CoinsSmall", icon = "\u{1FA99}" },
		{ kind = "product", name = "CoinsLarge", icon = "\u{1F3E6}", badge = "VALUE" },
	})
end
rebuildStore()
player.AttributeChanged:Connect(function(attr)
	if attr:sub(1, 5) == "Pass_" then
		rebuildStore()
		rebuildTrails()
	end
end)

UIKit.tile(menu, "\u{2728}", "Trails", "primary", UDim2.new(0, 30, 0.36, 0), trails.toggle)
UIKit.tile(menu, "\u{1F6D2}", "Store", "gold", UDim2.new(0, 128, 0.36, 0), store.toggle)
UIKit.tile(menu, "\u{23ED}\u{FE0F}", "Skip", "good", UDim2.new(0, 30, 0.36, 100), function()
	UIKit.promptProduct("SkipStage")
end)

SettingsUI.start(menu)
RewardsUI.start(menu, UDim2.new(0, 128, 0.36, 100), "\u{1FA99}")

-- Guide path to the next checkpoint for the first stages (teaches "follow the
-- beacons"), then it gets out of the way so the obby stays a challenge.
task.spawn(function()
	local cps = workspace:WaitForChild("Map"):WaitForChild("Checkpoints", 30)
	while true do
		local stage = ClientState.get("Stage") or 1
		local target = nil
		if cps and stage < 5 and (ClientState.get("MaxStage") or 1) < 8 then
			for _, pad in cps:GetChildren() do
				if pad:GetAttribute("Stage") == stage + 1 then
					target = pad
					break
				end
			end
		end
		Guide.set(target, Color3.fromRGB(140, 255, 190), "\u{1F6A9}")
		task.wait(0.5)
	end
end)

-- "Stuck?" offer after several deaths on one stage
local offer = UIKit.frame(menu, {
	Size = UDim2.fromOffset(380, 140),
	Position = UDim2.new(0.5, 0, 0.74, 0),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = UIKit.Theme.Dark,
	Visible = false,
})
UIKit.corner(offer, 18)
UIKit.stroke(offer, UIKit.Theme.Good, 3)
UIKit.shadow(offer, 18, 5)
UIKit.label(offer, "\u{1F914} Stuck? Skip this stage!", { Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 10), MaxText = 28 }, 2)
UIKit.button(offer, UIKit.robux(Config.ProductInfo.SkipStage.Price), "good", function()
	offer.Visible = false
	UIKit.promptProduct("SkipStage")
end, { Size = UDim2.new(0.58, -15, 0, 58), Position = UDim2.new(0, 10, 0, 64) }, 24)
UIKit.button(offer, "Keep trying", "disabled", function()
	offer.Visible = false
end, { Size = UDim2.new(0.42, -15, 0, 58), Position = UDim2.new(0.58, 5, 0, 64) }, 20)
Net.event("OfferSkip").OnClientEvent:Connect(function()
	offer.Visible = true
	task.delay(10, function()
		offer.Visible = false
	end)
end)

-- Finish screen
local finishPanel = UIKit.panel(menu, "You Win!", UDim2.fromOffset(500, 380), nil, "\u{1F3C6}")
local finishText = UIKit.label(finishPanel.Content, "", { Size = UDim2.new(1, 0, 0, 160), Font = UIKit.Theme.BodyFont, MaxText = 30, ZIndex = 12 })
UIKit.button(finishPanel.Content, "\u{1F501} Play Again", "good", function()
	finishPanel.close()
	Net.func("RestartRun"):InvokeServer()
end, { Size = UDim2.new(1, -20, 0, 66), ZIndex = 12 }, 30)
Net.event("Finished").OnClientEvent:Connect(function(seconds, coins)
	local best = ClientState.get("BestTime") or 0
	finishText.Text = string.format("\u{23F1}\u{FE0F} Time: %s\n\u{2B50} Best: %s\n\u{1FA99} +%s coins", Format.time(seconds), Format.time(best > 0 and best or seconds), Format.short(coins))
	finishPanel.open()
	UIKit.confetti(90)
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
