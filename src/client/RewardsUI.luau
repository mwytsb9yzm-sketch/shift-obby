-- RewardsUI: the Gifts menu (playtime gifts) and the daily login calendar.
-- A red badge on the Gifts tile shows how many gifts are ready, which is what
-- pulls players back into the menu (and keeps them in the game a bit longer).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Format)
local UIKit = require(script.Parent.UIKit)

local RewardsUI = {}

local player = Players.LocalPlayer

local function rewardText(r, icon: string): string
	if r.Boost then
		return "\u{26A1} " .. math.floor((r.Seconds or 300) / 60) .. " min 2x"
	end
	return icon .. " " .. Format.short(r.Amount or 0)
end

local function badge(parent: GuiObject): (TextLabel)
	local b = UIKit.label(parent, "", {
		Size = UDim2.fromOffset(30, 30),
		Position = UDim2.new(1, -18, 0, -12),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromRGB(235, 50, 60),
		ZIndex = 8,
		Visible = false,
		MaxText = 20,
	}, 0)
	UIKit.corner(b, 15)
	UIKit.stroke(b, Color3.new(1, 1, 1), 2)
	return b
end

-- menu: the Menus ScreenGui; position: where the Gifts tile goes; icon: currency emoji
function RewardsUI.start(menu: ScreenGui, position: UDim2, icon: string)
	local cfg = Config.Rewards
	if not cfg then
		return
	end
	local gifts = UIKit.panel(menu, "Gifts", UDim2.fromOffset(720, 480), Vector2.new(200, 240), "\u{1F381}")
	local tile = UIKit.tile(menu, "\u{1F381}", "Gifts", "good", position, gifts.toggle)
	local tileBadge = badge(tile)

	local cards = {}
	local function rebuild()
		for _, c in gifts.Content:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		cards = {}
		for i, r in cfg.Playtime do
			local card = UIKit.card(gifts.Content, {
				Title = rewardText(r, icon),
				Desc = r.Minutes .. " min of play",
				Price = "...",
				Color = r.Boost and "gold" or "good",
				Icon = r.Boost and "\u{26A1}" or "\u{1F381}",
				Order = i,
				State = "locked",
				OnBuy = function()
					local ok, msg = Net.func("ClaimPlaytime"):InvokeServer(i)
					UIKit.toast(msg or "", ok and "gold" or "bad")
				end,
			})
			cards[i] = card
		end
	end
	rebuild()

	-- live timers (once a second)
	task.spawn(function()
		while true do
			local joined = player:GetAttribute("JoinTime") or os.time()
			local played = os.time() - joined
			local ready = 0
			for i, r in cfg.Playtime do
				local card = cards[i]
				local button = card and card.Button
				if button then
					local done = player:GetAttribute("Gift_" .. i) == true
					local left = r.Minutes * 60 - played
					if done then
						button.Text = "OPENED"
						UIKit.setButtonColor(button, "disabled")
					elseif left <= 0 then
						ready += 1
						button.Text = "CLAIM!"
						UIKit.setButtonColor(button, "good")
					else
						button.Text = "\u{23F3} " .. Format.time(left)
						UIKit.setButtonColor(button, "disabled")
					end
				end
			end
			tileBadge.Visible = ready > 0
			tileBadge.Text = tostring(ready)
			task.wait(1)
		end
	end)

	-- Daily login calendar: pops up once when today's reward is waiting
	if not cfg.Daily then
		return
	end
	local daily = UIKit.panel(menu, "Daily Reward", UDim2.fromOffset(760, 380), nil, "\u{1F4C5}")
	local row = UIKit.frame(daily.Content, { Size = UDim2.new(1, -10, 0, 150), BackgroundTransparency = 1, ZIndex = 12, LayoutOrder = 1 })
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = row
	local dayFrames = {}
	for d, amount in cfg.Daily do
		local f = UIKit.frame(row, { Size = UDim2.fromOffset(88, 140), BackgroundColor3 = UIKit.Theme.Dark, LayoutOrder = d, ZIndex = 12 })
		UIKit.corner(f, 14)
		UIKit.stroke(f, UIKit.Theme.Muted, 2)
		UIKit.label(f, "Day " .. d, { Size = UDim2.new(1, -8, 0, 26), Position = UDim2.fromOffset(4, 6), ZIndex = 13, MaxText = 20 }, 1)
		UIKit.label(f, d == #cfg.Daily and "\u{1F48E}" or icon, { Size = UDim2.new(1, -20, 0, 50), Position = UDim2.fromOffset(10, 36), ZIndex = 13, MaxText = 44 }, 0)
		UIKit.label(f, Format.short(amount), { Size = UDim2.new(1, -8, 0, 28), Position = UDim2.fromOffset(4, 98), ZIndex = 13, TextColor3 = UIKit.Theme.Gold, MaxText = 24 }, 2)
		dayFrames[d] = f
	end
	local claimButton = UIKit.button(daily.Content, "\u{1F381} CLAIM", "good", function()
		local ok, msg = Net.func("ClaimLogin"):InvokeServer()
		UIKit.toast(msg or "", ok and "gold" or "bad")
		if ok then
			UIKit.sound("ping", 0.6, 0.9)
			daily.close()
		end
	end, { Size = UDim2.new(1, -20, 0, 66), ZIndex = 12, LayoutOrder = 2 }, 30)

	local function refreshDaily()
		local idx = player:GetAttribute("LoginDayIndex") or 1
		local claimable = player:GetAttribute("LoginClaimable") == true
		for d, f in dayFrames do
			local st = f:FindFirstChildOfClass("UIStroke")
			local isToday = d == idx
			local past = d < idx or (isToday and not claimable)
			f.BackgroundColor3 = isToday and UIKit.Theme.Good:Lerp(UIKit.Theme.Dark, 0.55) or (past and UIKit.Theme.Dark:Lerp(Color3.new(0, 0, 0), 0.3) or UIKit.Theme.Dark)
			if st then
				st.Color = isToday and UIKit.Theme.Good or UIKit.Theme.Muted
				st.Thickness = isToday and 4 or 2
			end
			f.BackgroundTransparency = past and not isToday and 0.4 or 0
		end
		claimButton.Text = claimable and "\u{1F381} CLAIM" or "Come back tomorrow!"
		UIKit.setButtonColor(claimButton, claimable and "good" or "disabled")
	end
	player:GetAttributeChangedSignal("LoginDayIndex"):Connect(refreshDaily)
	player:GetAttributeChangedSignal("LoginClaimable"):Connect(function()
		refreshDaily()
		if player:GetAttribute("LoginClaimable") then
			task.delay(4, daily.open) -- after the intro, not over it
		end
	end)
	refreshDaily()
	if player:GetAttribute("LoginClaimable") then
		task.delay(4, daily.open)
	end
end

return RewardsUI
