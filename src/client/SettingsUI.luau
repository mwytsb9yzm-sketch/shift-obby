-- SettingsUI: gear button (top-right) with
--   * Low graphics: turns off particles, light beams and heavy post effects
--     (for older phones; a big share of Roblox players are on low-end mobile)
--   * Sound effects on/off
--   * Guide path on/off
--   * Redeem a code
-- Settings are saved with the player's data, so they stick between sessions.
local Lighting = game:GetService("Lighting")

local Net = require(game:GetService("ReplicatedStorage").Shared.Net)
local UIKit = require(script.Parent.UIKit)
local ClientState = require(script.Parent.ClientState)
local Guide = require(script.Parent.Guide)

local SettingsUI = {}

local settings = { LowGraphics = false, Sound = true, Guide = true }
local saved: { [Instance]: any } = setmetatable({}, { __mode = "k" })
local lowConn: RBXScriptConnection? = nil

local function lowGfxOne(inst: Instance, low: boolean)
	if inst:IsA("ParticleEmitter") or (inst:IsA("Beam") and inst.Name ~= "GuideBeam") then
		if low then
			if saved[inst] == nil then
				saved[inst] = inst.Enabled
			end
			inst.Enabled = false
		elseif saved[inst] ~= nil then
			inst.Enabled = saved[inst]
			saved[inst] = nil
		end
	end
end

local function applyGraphics()
	local low = settings.LowGraphics
	for _, d in workspace:GetDescendants() do
		lowGfxOne(d, low)
	end
	for _, e in Lighting:GetChildren() do
		if e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect") then
			if low then
				if saved[e] == nil then
					saved[e] = e.Enabled
				end
				e.Enabled = false
			elseif saved[e] ~= nil then
				e.Enabled = saved[e]
				saved[e] = nil
			end
		end
	end
	if lowConn then
		lowConn:Disconnect()
		lowConn = nil
	end
	if low then
		-- effects spawned later (new rounds, purchases) are switched off too
		lowConn = workspace.DescendantAdded:Connect(function(d)
			lowGfxOne(d, true)
		end)
	end
end

local function apply()
	UIKit.muted = not settings.Sound
	Guide.enabled = settings.Guide
	applyGraphics()
end

local function toggleRow(parent: Instance, order: number, icon: string, text: string, key: string)
	local row = UIKit.frame(parent, { Size = UDim2.new(1, -20, 0, 64), BackgroundColor3 = UIKit.Theme.Dark, LayoutOrder = order, ZIndex = 12 })
	UIKit.corner(row, 14)
	UIKit.label(row, icon .. "  " .. text, { Size = UDim2.new(0.62, 0, 0, 34), Position = UDim2.new(0, 16, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 13, MaxText = 26 }, 2)
	local button
	button = UIKit.button(row, "", "good", function()
		settings[key] = not settings[key]
		apply()
		SettingsUI.refresh()
		Net.func("SaveSettings"):InvokeServer(settings)
	end, { Size = UDim2.new(0.3, 0, 0, 46), Position = UDim2.new(1, -12, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), ZIndex = 13 }, 22)
	return button
end

local buttons: { [string]: TextButton } = {}

function SettingsUI.refresh()
	for key, b in buttons do
		local on = settings[key]
		b.Text = on and "ON" or "OFF"
		UIKit.setButtonColor(b, on and "good" or "disabled")
	end
end

function SettingsUI.start(menu: ScreenGui)
	local panel = UIKit.panel(menu, "Settings", UDim2.fromOffset(560, 470), nil, "\u{2699}\u{FE0F}")
	buttons.LowGraphics = toggleRow(panel.Content, 1, "\u{1F4F1}", "Low graphics", "LowGraphics")
	buttons.Sound = toggleRow(panel.Content, 2, "\u{1F50A}", "Sound effects", "Sound")
	buttons.Guide = toggleRow(panel.Content, 3, "\u{1F9ED}", "Guide path", "Guide")

	-- Codes: the classic "follow us for codes" growth loop
	local codeRow = UIKit.frame(panel.Content, { Size = UDim2.new(1, -20, 0, 64), BackgroundColor3 = UIKit.Theme.Dark, LayoutOrder = 4, ZIndex = 12 })
	UIKit.corner(codeRow, 14)
	local box = Instance.new("TextBox")
	box.Name = "CodeBox"
	box.PlaceholderText = "Enter code"
	box.Text = ""
	box.ClearTextOnFocus = false
	box.Font = UIKit.Theme.BodyFont
	box.TextScaled = true
	box.TextColor3 = Color3.new(1, 1, 1)
	box.PlaceholderColor3 = UIKit.Theme.Muted
	box.BackgroundColor3 = Color3.fromRGB(10, 10, 16)
	box.Size = UDim2.new(0.62, -10, 0, 44)
	box.Position = UDim2.new(0, 12, 0.5, 0)
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.ZIndex = 13
	box.Parent = codeRow
	UIKit.corner(box, 10)
	UIKit.padding(box, 8)
	UIKit.button(codeRow, "\u{1F381} Redeem", "gold", function()
		local ok, msg = Net.func("RedeemCode"):InvokeServer(box.Text)
		UIKit.toast(msg or "", ok and "gold" or "bad")
		if ok then
			box.Text = ""
			UIKit.confetti(40)
		end
	end, { Size = UDim2.new(0.34, 0, 0, 46), Position = UDim2.new(1, -12, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), ZIndex = 13 }, 22)

	local gear = UIKit.button(menu, "\u{2699}\u{FE0F}", Color3.fromRGB(120, 125, 140), panel.toggle, {
		Size = UDim2.fromOffset(60, 60),
		Position = UDim2.new(1, -24, 0, 24),
		AnchorPoint = Vector2.new(1, 0),
	}, 30)
	UIKit.corner(gear, 30)

	ClientState.watch("Settings", function(v)
		if type(v) == "table" then
			for k in settings do
				if type(v[k]) == "boolean" then
					settings[k] = v[k]
				end
			end
			apply()
			SettingsUI.refresh()
		end
	end)
	SettingsUI.refresh()
	return panel
end

return SettingsUI
