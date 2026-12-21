-- UIKit v2: polished, responsive game UI built from code.
-- Design rules (from Roblox's UI/UX guidance and top simulator games):
--  * One scale for every screen: UIScale = viewport height / 1080 (clamped), so
--    phones and 4K monitors get the same layout.
--  * Buttons sit in containers with a drop shadow, a glossy highlight and a
--    dark outline, so they read as pressable 3D tiles.
--  * Headers are bigger and bolder than body text. Fixed text sizes per role,
--    never random TextScaled sizes.
--  * Every currency has a "+" that opens the store; every card shows its state
--    (owned, equipped, can't afford) by colour.
--  * Motion: springy hover/press, panels pop in, numbers count up, toasts pop.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local UIKit = {}

UIKit.Theme = {
	Primary = Color3.fromRGB(255, 170, 60),
	Accent = Color3.fromRGB(90, 200, 255),
	Dark = Color3.fromRGB(22, 20, 34),
	Panel = Color3.fromRGB(34, 31, 52),
	Text = Color3.fromRGB(255, 255, 255),
	Muted = Color3.fromRGB(190, 190, 210),
	Good = Color3.fromRGB(80, 220, 110),
	Bad = Color3.fromRGB(240, 75, 85),
	Gold = Color3.fromRGB(255, 205, 70),
	Disabled = Color3.fromRGB(110, 110, 125),
	Font = Enum.Font.FredokaOne,
	BodyFont = Enum.Font.GothamBold,
}

local COLOR_NAMES = { gold = "Gold", good = "Good", bad = "Bad", accent = "Accent", primary = "Primary", disabled = "Disabled" }

function UIKit.setTheme(t: { [string]: any })
	for k, v in t do
		UIKit.Theme[k] = v
	end
end

local function color(c: any): Color3
	if typeof(c) == "Color3" then
		return c
	end
	return UIKit.Theme[COLOR_NAMES[c or ""] or "Primary"]
end
UIKit.color = color

local function darker(c: Color3, a: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), a)
end
local function lighter(c: Color3, a: number): Color3
	return c:Lerp(Color3.new(1, 1, 1), a)
end
UIKit.darker = darker
UIKit.lighter = lighter

-- Sounds (built into every Roblox client) -------------------------------------
local SOUNDS = {
	click = "rbxasset://sounds/button.wav",
	ping = "rbxasset://sounds/electronicpingshort.wav",
	swoosh = "rbxasset://sounds/swoosh.wav",
	land = "rbxasset://sounds/action_jump_land.mp3",
	splash = "rbxasset://sounds/impact_water.mp3",
}
UIKit.muted = false
function UIKit.sound(name: string, volume: number?, pitch: number?)
	if UIKit.muted then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = SOUNDS[name] or name
	s.Volume = volume or 0.5
	s.PlaybackSpeed = pitch or 1
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
	-- if a sound never loads, Ended never fires: clean up anyway
	game:GetService("Debris"):AddItem(s, 6)
end

-- Primitives -------------------------------------------------------------------
function UIKit.corner(inst: Instance, radius: number?)
	-- reuse an existing corner so re-rounding a button (and its gloss) works
	local c = inst:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	local gl = inst:FindFirstChild("Gloss")
	if gl then
		local gc = gl:FindFirstChildOfClass("UICorner")
		if gc then
			gc.CornerRadius = UDim.new(0, math.max(0, (radius or 12) - 2))
		end
	end
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = inst
	return c
end

function UIKit.stroke(inst: Instance, c: Color3?, thickness: number?, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = c or Color3.new(0, 0, 0)
	s.Thickness = thickness or 2
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

function UIKit.gradient(inst: Instance, top: Color3, bottom: Color3, rotation: number?)
	-- UIGradient colours MULTIPLY the background. When the gradient carries real
	-- colours (not a white->grey shade), the background must be white or the
	-- result turns muddy/black.
	if inst:IsA("GuiObject") and (top.R + top.G + top.B) < 2.7 then
		(inst :: any).BackgroundColor3 = Color3.new(1, 1, 1)
	end
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = rotation or 90
	g.Parent = inst
	return g
end

function UIKit.padding(inst: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.Parent = inst
	return p
end

-- Every ScreenGui gets a UIScale tied to screen height.
local scales: { UIScale } = {}
local function screenScale(): number
	local camera = workspace.CurrentCamera
	local h = camera and camera.ViewportSize.Y or 1080
	return math.clamp(h / 1080, 0.55, 1.35)
end
UIKit.screenScale = screenScale
do
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			local s = screenScale()
			for _, sc in scales do
				sc.Scale = s
			end
		end)
	end
end

function UIKit.screen(name: string, order: number?): ScreenGui
	local existing = playerGui:FindFirstChild(name)
	if existing then
		return existing :: ScreenGui
	end
	local g = Instance.new("ScreenGui")
	g.Name = name
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.DisplayOrder = order or 0
	local sc = Instance.new("UIScale")
	sc.Scale = screenScale()
	sc.Parent = g
	table.insert(scales, sc)
	g.Parent = playerGui
	return g
end

function UIKit.frame(parent: Instance, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = UIKit.Theme.Panel
	f.BorderSizePixel = 0
	if props then
		for k, v in props do
			(f :: any)[k] = v
		end
	end
	f.Parent = parent
	return f
end

-- Text label. props.MaxText caps TextScaled size (at 1080p) so sizes stay consistent.
function UIKit.label(parent: Instance, text: string, props: { [string]: any }?, outline: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = UIKit.Theme.Text
	l.Font = UIKit.Theme.Font
	l.TextScaled = true
	l.Size = UDim2.fromScale(1, 1)
	local maxText = 40
	if props then
		for k, v in props do
			if k == "MaxText" then
				maxText = v
			else
				(l :: any)[k] = v
			end
		end
	end
	if l.TextScaled then
		local c = Instance.new("UITextSizeConstraint")
		c.MaxTextSize = maxText
		c.MinTextSize = 8
		c.Parent = l
	end
	if (outline or 2) > 0 then
		local s = Instance.new("UIStroke")
		s.Thickness = outline or 2
		s.Color = Color3.fromRGB(10, 8, 18)
		s.Transparency = 0.15
		s.Parent = l
	end
	l.Parent = parent
	return l
end

-- Drop shadow under a frame (a dark copy offset down).
function UIKit.shadow(target: GuiObject, radius: number?, offset: number?)
	local sh = Instance.new("Frame")
	sh.Name = "Shadow"
	sh.BackgroundColor3 = Color3.new(0, 0, 0)
	sh.BackgroundTransparency = 0.55
	sh.BorderSizePixel = 0
	sh.Size = target.Size
	sh.Position = target.Position + UDim2.fromOffset(0, offset or 5)
	sh.AnchorPoint = target.AnchorPoint
	sh.ZIndex = math.max(0, target.ZIndex - 1)
	sh.Visible = target.Visible
	UIKit.corner(sh, radius or 12)
	sh.Parent = target.Parent
	target:GetPropertyChangedSignal("Visible"):Connect(function()
		sh.Visible = target.Visible
	end)
	target:GetPropertyChangedSignal("Position"):Connect(function()
		sh.Position = target.Position + UDim2.fromOffset(0, offset or 5)
	end)
	target:GetPropertyChangedSignal("Size"):Connect(function()
		sh.Size = target.Size
	end)
	return sh
end

-- Glossy highlight across the top of a button/tile.
local function gloss(target: GuiObject, radius: number)
	local g = Instance.new("Frame")
	g.Name = "Gloss"
	g.BackgroundColor3 = Color3.new(1, 1, 1)
	g.BackgroundTransparency = 0.78
	g.BorderSizePixel = 0
	g.Size = UDim2.new(1, -8, 0.42, 0)
	g.Position = UDim2.fromOffset(4, 3)
	g.ZIndex = target.ZIndex
	UIKit.corner(g, radius)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Transparency = NumberSequence.new(0.1, 1)
	grad.Parent = g
	g.Parent = target
	return g
end

local springInfo = TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local function springy(b: GuiButton)
	local scale = Instance.new("UIScale")
	scale.Parent = b
	b.MouseEnter:Connect(function()
		TweenService:Create(scale, springInfo, { Scale = 1.06 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(scale, springInfo, { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(scale, springInfo, { Scale = 0.92 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(scale, springInfo, { Scale = 1 }):Play()
	end)
	return scale
end

-- Chunky glossy button. textSize is at 1080p.
function UIKit.button(parent: Instance, text: string, c: any, onClick: () -> (), props: { [string]: any }?, textSize: number?): TextButton
	local base = color(c)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BackgroundColor3 = base
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = UIKit.Theme.Font
	b.TextScaled = false
	b.TextSize = textSize or 24
	b.BorderSizePixel = 0
	b.Size = UDim2.fromOffset(170, 56)
	b.ZIndex = 2
	if props then
		for k, v in props do
			(b :: any)[k] = v
		end
	end
	UIKit.corner(b, 12)
	UIKit.gradient(b, Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
	UIKit.stroke(b, darker(base, 0.55), 3)
	local ts = Instance.new("UIStroke")
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	ts.Color = darker(base, 0.65)
	ts.Thickness = 2
	ts.Parent = b
	gloss(b, 10)
	springy(b)
	b.Activated:Connect(function()
		UIKit.sound("click", 0.4)
		onClick()
	end)
	b.Parent = parent
	return b
end

function UIKit.setButtonColor(b: TextButton, c: any)
	local base = color(c)
	b.BackgroundColor3 = base
	for _, s in b:GetChildren() do
		if s:IsA("UIStroke") then
			s.Color = darker(base, s.ApplyStrokeMode == Enum.ApplyStrokeMode.Border and 0.55 or 0.65)
		end
	end
end

-- Square menu tile: big icon + small label (the standard simulator side menu).
function UIKit.tile(parent: Instance, icon: string, text: string, c: any, position: UDim2, onClick: () -> (), size: number?): TextButton
	local base = color(c)
	local s = size or 86
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.Text = ""
	b.BackgroundColor3 = base
	b.BorderSizePixel = 0
	b.Size = UDim2.fromOffset(s, s)
	b.Position = position
	b.ZIndex = 2
	UIKit.corner(b, 16)
	UIKit.gradient(b, Color3.new(1, 1, 1), Color3.fromRGB(175, 175, 175))
	UIKit.stroke(b, darker(base, 0.6), 3)
	gloss(b, 14)
	b.Parent = parent
	UIKit.shadow(b, 16, 5)
	UIKit.label(b, icon, { Size = UDim2.new(1, 0, 0.6, 0), Position = UDim2.fromScale(0, 0.05), ZIndex = 3, MaxText = 42 }, 0)
	UIKit.label(b, text, { Size = UDim2.new(1, -6, 0.28, 0), Position = UDim2.new(0, 3, 0.66, 0), ZIndex = 3, MaxText = 18 }, 2)
	springy(b)
	b.Activated:Connect(function()
		UIKit.sound("click", 0.4)
		onClick()
	end)
	return b
end

-- Animated number (counts smoothly to new values).
function UIKit.counter(label: TextLabel, formatter: ((number) -> string)?)
	local fmt = formatter or Format.short
	local value = Instance.new("NumberValue")
	value.Value = 0
	value.Changed:Connect(function(v)
		label.Text = fmt(v)
	end)
	label.Text = fmt(0)
	local api = {}
	function api.set(target: number, instant: boolean?)
		if instant or math.abs(target - value.Value) < 1 then
			value.Value = target
			return
		end
		TweenService:Create(value, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Value = target }):Play()
	end
	return api
end

-- Currency bar: icon badge + animated value + optional "+" store shortcut.
function UIKit.currency(parent: Instance, icon: string, c: any, position: UDim2, onPlus: (() -> ())?, width: number?)
	local col = color(c)
	local f = UIKit.frame(parent, {
		Size = UDim2.fromOffset(width or 240, 52),
		Position = position,
		BackgroundColor3 = UIKit.Theme.Dark,
		BackgroundTransparency = 0.1,
		ZIndex = 2,
	})
	UIKit.corner(f, 26)
	UIKit.stroke(f, darker(col, 0.2), 3)
	UIKit.gradient(f, lighter(UIKit.Theme.Dark, 0.12), UIKit.Theme.Dark)
	UIKit.shadow(f, 26, 4)
	local badge = UIKit.frame(f, { Size = UDim2.fromOffset(60, 60), Position = UDim2.new(0, -10, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = col, ZIndex = 3 })
	UIKit.corner(badge, 30)
	UIKit.stroke(badge, darker(col, 0.55), 3)
	UIKit.gradient(badge, Color3.new(1, 1, 1), Color3.fromRGB(180, 180, 180))
	UIKit.label(badge, icon, { Size = UDim2.fromScale(0.76, 0.76), Position = UDim2.fromScale(0.12, 0.12), ZIndex = 4, MaxText = 32 }, 0)
	local value = UIKit.label(f, "0", {
		Size = UDim2.new(1, onPlus and -112 or -68, 0, 34),
		Position = UDim2.new(0, 58, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
		MaxText = 30,
	})
	if onPlus then
		local plus = UIKit.button(f, "+", "good", onPlus, { Size = UDim2.fromOffset(42, 42), Position = UDim2.new(1, -48, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), ZIndex = 3 }, 30)
		UIKit.corner(plus, 21)
		plus.Name = "Plus"
	end
	return value, UIKit.counter(value), f
end

function UIKit.pill(screen: Instance, icon: string, c: any, position: UDim2, width: number?): TextLabel
	local label = UIKit.currency(screen, icon, c, position, nil, width)
	return label
end

function UIKit.menuButton(screen: Instance, text: string, c: any, position: UDim2, onClick: () -> ()): TextButton
	return UIKit.button(screen, text, c, onClick, { Size = UDim2.fromOffset(130, 54), Position = position }, 22)
end

-- Progress bar with label.
function UIKit.bar(parent: Instance, c: any, position: UDim2, size: UDim2, anchor: Vector2?)
	local col = color(c)
	local f = UIKit.frame(parent, { Size = size, Position = position, AnchorPoint = anchor or Vector2.zero, BackgroundColor3 = UIKit.Theme.Dark, BackgroundTransparency = 0.1, ZIndex = 2 })
	UIKit.corner(f, 14)
	UIKit.stroke(f, darker(col, 0.3), 3)
	UIKit.shadow(f, 14, 4)
	local fill = UIKit.frame(f, { Size = UDim2.fromScale(0.02, 1), BackgroundColor3 = col, ZIndex = 3 })
	UIKit.corner(fill, 14)
	UIKit.gradient(fill, lighter(col, 0.35), darker(col, 0.15))
	local text = UIKit.label(f, "", { Size = UDim2.new(1, -16, 0.78, 0), Position = UDim2.new(0, 8, 0.11, 0), ZIndex = 4, MaxText = 24 })
	local api = {}
	function api.set(ratio: number, label: string?)
		TweenService:Create(fill, TweenInfo.new(0.2), { Size = UDim2.fromScale(math.clamp(ratio, 0.02, 1), 1) }):Play()
		if label then
			text.Text = label
		end
	end
	api.Frame = f
	api.Fill = fill
	api.Text = text
	return api
end

-- Toasts: pop in under the top bar, stacked.
local toastHolder: Frame? = nil
local TOAST_ICONS = { gold = "\u{2B50}", good = "\u{2705}", bad = "\u{26A0}\u{FE0F}", accent = "\u{1F514}", primary = "\u{2728}" }
function UIKit.toast(text: string, c: any?)
	local screen = UIKit.screen("Toasts", 50)
	if not toastHolder then
		local h = UIKit.frame(screen, {
			Name = "Holder",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(460, 420),
			Position = UDim2.new(0.5, 0, 0, 110),
			AnchorPoint = Vector2.new(0.5, 0),
		})
		local list = Instance.new("UIListLayout")
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.Padding = UDim.new(0, 8)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = h
		toastHolder = h
	end
	-- never stack more than 4 toasts; drop exact repeats that are still on screen
	local shown = {}
	for _, child in (toastHolder :: Frame):GetChildren() do
		if child:IsA("Frame") then
			table.insert(shown, child)
			if child:GetAttribute("Text") == text then
				return
			end
		end
	end
	table.sort(shown, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	while #shown >= 4 do
		table.remove(shown, 1):Destroy()
	end
	local col = color(c or "accent")
	local f = UIKit.frame(toastHolder :: Frame, {
		Size = UDim2.fromOffset(450, #text > 34 and 68 or 52),
		BackgroundColor3 = UIKit.Theme.Dark,
		BackgroundTransparency = 0.05,
		LayoutOrder = math.floor(os.clock() * 1000),
		ClipsDescendants = true,
	})
	f:SetAttribute("Text", text)
	UIKit.corner(f, 14)
	UIKit.stroke(f, col, 2.5)
	local accent = UIKit.frame(f, { Size = UDim2.new(0, 50, 1, 0), BackgroundColor3 = col })
	UIKit.corner(accent, 14)
	UIKit.label(accent, TOAST_ICONS[c or "accent"] or "\u{2728}", { Size = UDim2.fromScale(0.76, 0.76), Position = UDim2.fromScale(0.12, 0.12), MaxText = 26 }, 0)
	UIKit.label(f, text, { Size = UDim2.new(1, -70, 1, -12), Position = UDim2.new(0, 60, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Font = UIKit.Theme.BodyFont, MaxText = 22 })
	UIKit.sound("ping", 0.3, 1.2)
	local sc = Instance.new("UIScale")
	sc.Scale = 0.6
	sc.Parent = f
	TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(3.2, function()
		local t = TweenService:Create(f, TweenInfo.new(0.25), { BackgroundTransparency = 1, Size = UDim2.fromOffset(450, 0) })
		t:Play()
		t.Completed:Wait()
		f:Destroy()
	end)
end

Net.event("Toast").OnClientEvent:Connect(function(text, c)
	UIKit.toast(text, c)
end)

-- Confetti burst for big moments (win, escape, rebirth). Pure UI, ~1.5s, cleans itself up.
local CONFETTI = { Color3.fromRGB(255, 90, 110), Color3.fromRGB(255, 210, 70), Color3.fromRGB(90, 220, 255), Color3.fromRGB(120, 255, 140), Color3.fromRGB(200, 120, 255) }
function UIKit.confetti(count: number?)
	local screen = UIKit.screen("Confetti", 70)
	for _ = 1, count or 60 do
		local w = math.random(8, 16)
		local piece = UIKit.frame(screen, {
			Size = UDim2.fromOffset(w, math.floor(w * 0.6)),
			Position = UDim2.new(0.5, math.random(-60, 60), 0.55, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = CONFETTI[math.random(1, #CONFETTI)],
			Rotation = math.random(0, 360),
		})
		local up = TweenService:Create(piece, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(math.random(5, 95) / 100, 0, math.random(5, 35) / 100, 0),
			Rotation = piece.Rotation + math.random(-180, 180),
		})
		up:Play()
		task.delay(0.5, function()
			local down = TweenService:Create(piece, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = piece.Position + UDim2.fromScale(math.random(-10, 10) / 100, 0.75),
				Rotation = piece.Rotation + math.random(-360, 360),
				BackgroundTransparency = 1,
			})
			down:Play()
			task.delay(1.15, function()
				piece:Destroy()
			end)
		end)
	end
	UIKit.sound("ping", 0.5, 1.3)
end

-- Panels -------------------------------------------------------------------------
local openPanel: any = nil

export type Panel = { Frame: Frame, Content: ScrollingFrame, open: () -> (), close: () -> (), toggle: () -> (), isOpen: () -> boolean }

function UIKit.panel(screen: ScreenGui, title: string, size: UDim2?, grid: Vector2?, icon: string?): Panel
	local frame = UIKit.frame(screen, {
		Name = title .. "Panel",
		Size = size or UDim2.fromOffset(720, 480),
		Position = UDim2.fromScale(0.5, 0.53),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UIKit.Theme.Panel,
		Visible = false,
		ZIndex = 10,
	})
	UIKit.corner(frame, 22)
	UIKit.stroke(frame, darker(UIKit.Theme.Primary, 0.35), 4)
	UIKit.gradient(frame, lighter(UIKit.Theme.Panel, 0.08), darker(UIKit.Theme.Panel, 0.25))
	local pop = Instance.new("UIScale")
	pop.Parent = frame
	UIKit.shadow(frame, 22, 8)

	local header = UIKit.frame(frame, { Size = UDim2.new(1, -24, 0, 62), Position = UDim2.fromOffset(12, -22), BackgroundColor3 = UIKit.Theme.Primary, ZIndex = 11 })
	UIKit.corner(header, 18)
	UIKit.stroke(header, darker(UIKit.Theme.Primary, 0.55), 4)
	UIKit.gradient(header, Color3.new(1, 1, 1), Color3.fromRGB(185, 185, 185))
	gloss(header, 16)
	UIKit.label(header, (icon and (icon .. "  ") or "") .. title, { Size = UDim2.new(1, -110, 0, 40), Position = UDim2.new(0, 20, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, MaxText = 38 }, 3)

	local content = Instance.new("ScrollingFrame")
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.Size = UDim2.new(1, -28, 1, -64)
	content.Position = UDim2.fromOffset(14, 52)
	content.ScrollBarThickness = 8
	content.ScrollBarImageColor3 = UIKit.Theme.Primary
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.CanvasSize = UDim2.new()
	content.ZIndex = 11
	content.Parent = frame
	if grid then
		local g = Instance.new("UIGridLayout")
		g.CellSize = UDim2.fromOffset(grid.X, grid.Y)
		g.CellPadding = UDim2.fromOffset(14, 16)
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.HorizontalAlignment = Enum.HorizontalAlignment.Center
		g.Parent = content
	else
		local l = Instance.new("UIListLayout")
		l.Padding = UDim.new(0, 10)
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.HorizontalAlignment = Enum.HorizontalAlignment.Center
		l.Parent = content
	end
	UIKit.padding(content, 10)

	local panel: any = {}
	panel.Frame = frame
	panel.Content = content

	function panel.isOpen()
		return frame.Visible
	end
	function panel.close()
		if not frame.Visible then
			return
		end
		local t = TweenService:Create(pop, TweenInfo.new(0.1), { Scale = 0.85 })
		t:Play()
		t.Completed:Wait()
		frame.Visible = false
		if openPanel == panel then
			openPanel = nil
		end
	end
	function panel.open()
		if openPanel and openPanel ~= panel then
			openPanel.close()
		end
		openPanel = panel
		pop.Scale = 0.8
		frame.Visible = true
		UIKit.sound("swoosh", 0.3)
		TweenService:Create(pop, TweenInfo.new(0.28, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	function panel.toggle()
		if frame.Visible then
			panel.close()
		else
			panel.open()
		end
	end

	local close = UIKit.button(frame, "\u{2715}", "bad", function()
		panel.close()
	end, { Size = UDim2.fromOffset(52, 52), Position = UDim2.new(1, -30, 0, -30), ZIndex = 13 }, 26)
	UIKit.corner(close, 26)
	return panel
end

-- Shop card. info.State: "buy" | "owned" | "equipped" | "locked" | "maxed"
function UIKit.card(parent: Instance, info: { [string]: any })
	local col = color(info.Color or "primary")
	local f = UIKit.frame(parent, { BackgroundColor3 = UIKit.Theme.Dark, LayoutOrder = info.Order or 0, ZIndex = 12 })
	UIKit.corner(f, 16)
	UIKit.stroke(f, darker(col, 0.25), 3)
	UIKit.gradient(f, UIKit.Theme.Dark:Lerp(col, 0.3), UIKit.Theme.Dark)
	local bubble = UIKit.frame(f, { Size = UDim2.new(0.4, 0, 0.4, 0), Position = UDim2.new(0.5, 0, 0.06, 0), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = col, ZIndex = 13 })
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = bubble
	UIKit.corner(bubble, 200)
	UIKit.stroke(bubble, darker(col, 0.5), 3)
	UIKit.gradient(bubble, Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170))
	UIKit.label(bubble, info.Icon or "\u{2728}", { Size = UDim2.fromScale(0.72, 0.72), Position = UDim2.fromScale(0.14, 0.14), ZIndex = 14, MaxText = 48 }, 0)
	local title = UIKit.label(f, info.Title, { Size = UDim2.new(1, -14, 0.12, 0), Position = UDim2.new(0, 7, 0.49, 0), ZIndex = 13, MaxText = 26 })
	if info.Desc then
		UIKit.label(f, info.Desc, {
			Size = UDim2.new(1, -16, 0.15, 0),
			Position = UDim2.new(0, 8, 0.62, 0),
			Font = UIKit.Theme.BodyFont,
			TextColor3 = UIKit.Theme.Muted,
			TextWrapped = true,
			ZIndex = 13,
			MaxText = 16,
		}, 1)
	end
	local state = info.State or "buy"
	local btnColor = (state == "equipped" and "good") or (state == "owned" and "accent") or ((state == "locked" or state == "maxed") and "disabled") or col
	local btn = UIKit.button(f, info.Price, btnColor, info.OnBuy, { Size = UDim2.new(1, -16, 0.17, 0), Position = UDim2.new(0, 8, 0.8, 0), ZIndex = 13 }, 20)
	if info.Badge then
		local badge = UIKit.frame(f, { Size = UDim2.fromOffset(78, 26), Position = UDim2.new(1, -4, 0, -10), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = UIKit.Theme.Bad, ZIndex = 15, Rotation = 6 })
		UIKit.corner(badge, 8)
		UIKit.stroke(badge, darker(UIKit.Theme.Bad, 0.5), 2)
		UIKit.label(badge, info.Badge, { ZIndex = 16, MaxText = 16 }, 1.5)
	end
	return { Frame = f, Button = btn, Title = title }
end

-- Purchases --------------------------------------------------------------------
function UIKit.promptPass(name: string)
	local id = Config.GamePasses[name]
	if not id or id <= 0 then
		UIKit.toast("This pass isn't set up yet (add its ID in Config).", "bad")
		return
	end
	if player:GetAttribute("Pass_" .. name) then
		UIKit.toast("You already own this!", "good")
		return
	end
	MarketplaceService:PromptGamePassPurchase(player, id)
end

function UIKit.promptProduct(name: string)
	local id = Config.Products[name]
	if not id or id <= 0 then
		UIKit.toast("This item isn't set up yet (add its ID in Config).", "bad")
		return
	end
	MarketplaceService:PromptProductPurchase(player, id)
end

function UIKit.robux(price: number?): string
	return price and ("\u{E002} " .. tostring(price)) or "\u{E002} Buy"
end

-- Cinematic letterbox bars.
local bars: { Frame }? = nil
function UIKit.letterbox(show: boolean)
	local screen = UIKit.screen("Letterbox", 40)
	if not bars then
		local top = UIKit.frame(screen, { BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.new(1, 0, 0, 0) })
		local bottom = UIKit.frame(screen, {
			BackgroundColor3 = Color3.new(0, 0, 0),
			Size = UDim2.new(1, 0, 0, 0),
			Position = UDim2.fromScale(0, 1),
			AnchorPoint = Vector2.new(0, 1),
		})
		bars = { top, bottom }
	end
	local h = show and UDim2.new(1, 0, 0.11, 0) or UDim2.new(1, 0, 0, 0)
	for _, b in bars :: { Frame } do
		TweenService:Create(b, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Size = h }):Play()
	end
end

-- Standard store builder: list of { kind = "pass"|"product", name, icon, badge }
function UIKit.storeCards(content: Instance, list: { any })
	for _, c in content:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for i, entry in list do
		local isPass = entry.kind == "pass"
		local info = isPass and Config.PassInfo[entry.name] or Config.ProductInfo[entry.name]
		if info then
			local owned = isPass and player:GetAttribute("Pass_" .. entry.name)
			UIKit.card(content, {
				Title = info.Title,
				Desc = info.Desc,
				Price = owned and "OWNED" or UIKit.robux(info.Price),
				Color = info.Color,
				Order = i,
				Icon = entry.icon,
				Badge = (not owned) and entry.badge or nil,
				State = owned and "owned" or "buy",
				OnBuy = function()
					if isPass then
						UIKit.promptPass(entry.name)
					else
						UIKit.promptProduct(entry.name)
					end
				end,
			})
		end
	end
end

return UIKit
