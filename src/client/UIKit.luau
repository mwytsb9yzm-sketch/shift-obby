-- UIKit: polished, consistent UI built from code (rounded panels, gradient
-- buttons with springy hover, toasts, shop cards, purchase prompts).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Config)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local UIKit = {}

UIKit.Theme = {
	Primary = Color3.fromRGB(255, 170, 60),
	Accent = Color3.fromRGB(90, 200, 255),
	Dark = Color3.fromRGB(24, 22, 38),
	Panel = Color3.fromRGB(36, 33, 56),
	Text = Color3.fromRGB(255, 255, 255),
	Good = Color3.fromRGB(90, 220, 120),
	Bad = Color3.fromRGB(240, 80, 90),
	Gold = Color3.fromRGB(255, 205, 70),
	Font = Enum.Font.FredokaOne,
	BodyFont = Enum.Font.GothamBold,
}

local COLOR_NAMES = {
	gold = "Gold",
	good = "Good",
	bad = "Bad",
	accent = "Accent",
	primary = "Primary",
}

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

-- Sounds (built into every Roblox client, no uploads needed) -------------
local SOUNDS = {
	click = "rbxasset://sounds/button.wav",
	ping = "rbxasset://sounds/electronicpingshort.wav",
	swoosh = "rbxasset://sounds/swoosh.wav",
	land = "rbxasset://sounds/action_jump_land.mp3",
	splash = "rbxasset://sounds/impact_water.mp3",
}

function UIKit.sound(name: string, volume: number?, pitch: number?)
	local s = Instance.new("Sound")
	s.SoundId = SOUNDS[name] or name
	s.Volume = volume or 0.5
	s.PlaybackSpeed = pitch or 1
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
	task.delay(5, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

-- Primitives -------------------------------------------------------------
function UIKit.corner(inst: Instance, radius: number?)
	local c = Instance.new("UICorner")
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

function UIKit.label(parent: Instance, text: string, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = UIKit.Theme.Text
	l.Font = UIKit.Theme.Font
	l.TextScaled = true
	l.Size = UDim2.fromScale(1, 1)
	if props then
		for k, v in props do
			(l :: any)[k] = v
		end
	end
	local s = Instance.new("UIStroke")
	s.Thickness = 1.5
	s.Transparency = 0.35
	s.Parent = l
	l.Parent = parent
	return l
end

-- Springy gradient button.
function UIKit.button(parent: Instance, text: string, c: any, onClick: () -> (), props: { [string]: any }?): TextButton
	local base = color(c)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BackgroundColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = UIKit.Theme.Font
	b.TextScaled = true
	b.BorderSizePixel = 0
	b.Size = UDim2.fromOffset(160, 50)
	if props then
		for k, v in props do
			(b :: any)[k] = v
		end
	end
	UIKit.corner(b, 12)
	UIKit.gradient(b, base:Lerp(Color3.new(1, 1, 1), 0.25), base:Lerp(Color3.new(0, 0, 0), 0.2))
	UIKit.stroke(b, base:Lerp(Color3.new(0, 0, 0), 0.55), 3)
	local ts = Instance.new("UIStroke")
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	ts.Thickness = 2
	ts.Transparency = 0.2
	ts.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.15, 0)
	pad.PaddingBottom = UDim.new(0.15, 0)
	pad.PaddingLeft = UDim.new(0.06, 0)
	pad.PaddingRight = UDim.new(0.06, 0)
	pad.Parent = b
	local scale = Instance.new("UIScale")
	scale.Parent = b
	local info = TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	b.MouseEnter:Connect(function()
		TweenService:Create(scale, info, { Scale = 1.06 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(scale, info, { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(scale, info, { Scale = 0.94 }):Play()
	end)
	b.Activated:Connect(function()
		TweenService:Create(scale, info, { Scale = 1 }):Play()
		UIKit.sound("click", 0.4)
		onClick()
	end)
	b.Parent = parent
	return b
end

-- Toasts -----------------------------------------------------------------
local toastHolder: Frame? = nil
function UIKit.toast(text: string, c: any?)
	local screen = UIKit.screen("Toasts", 50)
	if not toastHolder then
		local h = UIKit.frame(screen, {
			Name = "Holder",
			BackgroundTransparency = 1,
			Size = UDim2.new(0, 420, 0, 300),
			Position = UDim2.new(0.5, 0, 0, 70),
			AnchorPoint = Vector2.new(0.5, 0),
		})
		local list = Instance.new("UIListLayout")
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.Padding = UDim.new(0, 6)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = h
		toastHolder = h
	end
	local col = color(c or "accent")
	local f = UIKit.frame(toastHolder :: Frame, {
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundColor3 = UIKit.Theme.Dark,
		BackgroundTransparency = 0.1,
		ClipsDescendants = true,
		LayoutOrder = math.floor(os.clock() * 100),
	})
	UIKit.corner(f, 10)
	UIKit.stroke(f, col, 2)
	UIKit.label(f, text, { TextColor3 = col, Size = UDim2.new(1, -20, 1, -10), Position = UDim2.fromOffset(10, 5) })
	UIKit.sound("ping", 0.3, 1.2)
	TweenService:Create(f, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.new(1, 0, 0, 44) }):Play()
	task.delay(3, function()
		local t = TweenService:Create(f, TweenInfo.new(0.25), { Size = UDim2.new(1, 0, 0, 0) })
		t:Play()
		t.Completed:Wait()
		f:Destroy()
	end)
end

Net.event("Toast").OnClientEvent:Connect(function(text, c)
	UIKit.toast(text, c)
end)

-- Panels -------------------------------------------------------------------
local openPanel: any = nil

export type Panel = { Frame: Frame, Content: ScrollingFrame, open: () -> (), close: () -> (), toggle: () -> (), isOpen: () -> boolean }

function UIKit.panel(screen: ScreenGui, title: string, size: UDim2?, grid: Vector2?): Panel
	local frame = UIKit.frame(screen, {
		Name = title .. "Panel",
		Size = size or UDim2.fromOffset(620, 420),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UIKit.Theme.Panel,
		Visible = false,
	})
	UIKit.corner(frame, 18)
	UIKit.stroke(frame, UIKit.Theme.Primary, 4)
	UIKit.gradient(frame, UIKit.Theme.Panel:Lerp(Color3.new(1, 1, 1), 0.06), UIKit.Theme.Panel:Lerp(Color3.new(0, 0, 0), 0.25))
	local aspect = Instance.new("UIScale")
	aspect.Parent = frame

	local header = UIKit.frame(frame, {
		Size = UDim2.new(1, 0, 0, 56),
		BackgroundColor3 = UIKit.Theme.Primary,
	})
	UIKit.corner(header, 18)
	UIKit.gradient(header, UIKit.Theme.Primary:Lerp(Color3.new(1, 1, 1), 0.2), UIKit.Theme.Primary:Lerp(Color3.new(0, 0, 0), 0.2))
	UIKit.label(header, title, { Size = UDim2.new(1, -120, 1, -12), Position = UDim2.fromOffset(20, 6), TextXAlignment = Enum.TextXAlignment.Left })

	local content = Instance.new("ScrollingFrame")
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.Size = UDim2.new(1, -24, 1, -72)
	content.Position = UDim2.fromOffset(12, 64)
	content.ScrollBarThickness = 6
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.CanvasSize = UDim2.new()
	content.Parent = frame
	if grid then
		local g = Instance.new("UIGridLayout")
		g.CellSize = UDim2.fromOffset(grid.X, grid.Y)
		g.CellPadding = UDim2.fromOffset(10, 10)
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.HorizontalAlignment = Enum.HorizontalAlignment.Center
		g.Parent = content
	else
		local l = Instance.new("UIListLayout")
		l.Padding = UDim.new(0, 8)
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = content
	end
	UIKit.padding(content, 6)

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
		local t = TweenService:Create(aspect, TweenInfo.new(0.12), { Scale = 0.85 })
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
		aspect.Scale = 0.85 * (frame:GetAttribute("FitScale") or 1)
		frame.Visible = true
		UIKit.sound("swoosh", 0.3)
		TweenService:Create(aspect, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = frame:GetAttribute("FitScale") or 1 }):Play()
	end
	function panel.toggle()
		if frame.Visible then
			panel.close()
		else
			panel.open()
		end
	end

	UIKit.button(header, "X", "bad", function()
		panel.close()
	end, { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -52, 0, 6) })

	-- shrink on small (phone) screens
	local camera = workspace.CurrentCamera
	local function fit()
		local vp = camera.ViewportSize
		local base = (size and size.X.Offset > 0) and size.X.Offset or 620
		local s = math.min(1, (vp.X - 20) / base, (vp.Y - 20) / ((size and size.Y.Offset > 0) and size.Y.Offset or 420))
		frame:SetAttribute("FitScale", s)
		if frame.Visible then
			aspect.Scale = s
		end
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	fit()
	return panel
end

-- A card for shop grids.
function UIKit.card(parent: Instance, info: { Title: string, Desc: string?, Price: string, Color: any?, Order: number?, OnBuy: () -> () }): { Frame: Frame, Button: TextButton, Title: TextLabel }
	local col = color(info.Color or "primary")
	local f = UIKit.frame(parent, { BackgroundColor3 = UIKit.Theme.Dark, LayoutOrder = info.Order or 0 })
	UIKit.corner(f, 14)
	UIKit.stroke(f, col, 3)
	UIKit.gradient(f, UIKit.Theme.Dark:Lerp(col, 0.18), UIKit.Theme.Dark)
	local title = UIKit.label(f, info.Title, { Size = UDim2.new(1, -16, 0.28, 0), Position = UDim2.new(0, 8, 0.05, 0), TextColor3 = col })
	if info.Desc then
		UIKit.label(f, info.Desc, {
			Size = UDim2.new(1, -16, 0.32, 0),
			Position = UDim2.new(0, 8, 0.34, 0),
			Font = UIKit.Theme.BodyFont,
			TextColor3 = Color3.fromRGB(220, 220, 235),
		})
	end
	local btn = UIKit.button(f, info.Price, col, info.OnBuy, { Size = UDim2.new(1, -16, 0.26, 0), Position = UDim2.new(0, 8, 0.7, 0) })
	return { Frame = f, Button = btn, Title = title }
end

-- HUD pill showing a value (coins, stage...).
function UIKit.pill(screen: ScreenGui, icon: string, c: any, position: UDim2, width: number?): TextLabel
	local col = color(c)
	local f = UIKit.frame(screen, {
		Size = UDim2.fromOffset(width or 200, 46),
		Position = position,
		BackgroundColor3 = UIKit.Theme.Dark,
		BackgroundTransparency = 0.15,
	})
	UIKit.corner(f, 23)
	UIKit.stroke(f, col, 3)
	local iconFrame = UIKit.frame(f, { Size = UDim2.fromOffset(46, 46), BackgroundColor3 = col })
	UIKit.corner(iconFrame, 23)
	UIKit.label(iconFrame, icon, { Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.15) })
	return UIKit.label(f, "0", { Size = UDim2.new(1, -62, 0.7, 0), Position = UDim2.new(0, 54, 0.15, 0), TextXAlignment = Enum.TextXAlignment.Left })
end

-- Side menu button with an emoji/short icon.
function UIKit.menuButton(screen: ScreenGui, text: string, c: any, position: UDim2, onClick: () -> ()): TextButton
	return UIKit.button(screen, text, c, onClick, { Size = UDim2.fromOffset(110, 52), Position = position })
end

-- Purchases ------------------------------------------------------------------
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

-- Price text: Robux symbol + price from Config.PassInfo / ProductInfo.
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

return UIKit
