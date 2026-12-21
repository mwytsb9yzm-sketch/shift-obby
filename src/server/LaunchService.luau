-- LaunchService: the "live game" features every published Roblox game needs.
--   * Codes:     Config.Codes = { LAUNCH = 250 } -> players redeem once each (case-insensitive)
--   * Badges:    Config.Badges = { Welcome = 0, ... } (0 = not set up yet, skipped safely)
--   * Analytics: onboarding funnel + economy events for the Creator Dashboard
--   * Settings:  per-player settings (low graphics, sound, guide) saved with their data
-- Every Roblox API call is wrapped in pcall, so a missing ID or a Roblox outage
-- never breaks gameplay.
local Players = game:GetService("Players")
local BadgeService = game:GetService("BadgeService")

local Net = require(game:GetService("ReplicatedStorage").Shared.Net)
local DataService = require(script.Parent.DataService)

local Launch = {}

local cfg: any = {}
local funnelDone: { [Player]: { [number]: boolean } } = {}

local SETTINGS = { LowGraphics = "boolean", Sound = "boolean", Guide = "boolean" }

function Launch.ExtendTemplate(template)
	template.RedeemedCodes = template.RedeemedCodes or {}
	template.Settings = template.Settings or { LowGraphics = false, Sound = true, Guide = true }
	template.Badges = template.Badges or {}
	return template
end

-- Award a badge by its Config.Badges name (once per player; no-op if the ID is 0)
function Launch.badge(player: Player, name: string)
	local id = cfg.Badges and cfg.Badges[name]
	local data = DataService.Get(player)
	if not id or id <= 0 or not data or data.Badges[name] then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			BadgeService:AwardBadge(player.UserId, id)
		end)
		if ok then
			data.Badges[name] = true
		else
			warn("[Launch] Badge", name, "failed:", err)
		end
	end)
end

-- Onboarding funnel (Creator Dashboard > Analytics > Funnels). Steps must be
-- logged in order 1, 2, 3... and only once per session.
function Launch.funnel(player: Player, step: number, stepName: string)
	local done = funnelDone[player]
	if not done or done[step] then
		return
	end
	done[step] = true
	pcall(function()
		game:GetService("AnalyticsService"):LogOnboardingFunnelStepEvent(player, step, stepName)
	end)
end

-- Economy events (Creator Dashboard > Analytics > Economy): where currency comes from and goes
function Launch.economy(player: Player, isSource: boolean, amount: number, reason: string, sku: string?)
	local data = DataService.Get(player)
	if not data or not cfg.Currency or amount <= 0 then
		return
	end
	pcall(function()
		game:GetService("AnalyticsService"):LogEconomyEvent(
			player,
			isSource and Enum.AnalyticsEconomyFlowType.Source or Enum.AnalyticsEconomyFlowType.Sink,
			cfg.Currency,
			amount,
			tonumber(data[cfg.Currency]) or 0,
			reason,
			sku
		)
	end)
end

function Launch.Init(gameConfig)
	cfg = {
		Codes = gameConfig.Codes or {},
		Badges = gameConfig.Badges or {},
		Currency = gameConfig.Rewards and gameConfig.Rewards.Currency,
	}

	Net.func("RedeemCode").OnServerInvoke = function(player: Player, code: any)
		local data = DataService.Get(player)
		if not data then
			return false, "Data still loading"
		end
		if type(code) ~= "string" or #code == 0 or #code > 30 then
			return false, "Type a code first"
		end
		local key = string.upper((code:gsub("%s", "")))
		local amount = cfg.Codes[key]
		if not amount then
			return false, "That code doesn't exist (or expired)"
		end
		if data.RedeemedCodes[key] then
			return false, "You already used this code"
		end
		data.RedeemedCodes[key] = true
		DataService.Touch(player, "RedeemedCodes")
		DataService.Increment(player, cfg.Currency, amount)
		Launch.economy(player, true, amount, "Gameplay", "Code_" .. key)
		return true, "Code redeemed: +" .. amount .. "!"
	end

	Net.func("SaveSettings").OnServerInvoke = function(player: Player, settings: any)
		local data = DataService.Get(player)
		if not data or type(settings) ~= "table" then
			return false
		end
		local clean = {}
		for k, kind in SETTINGS do
			local v = settings[k]
			if type(v) == kind then
				clean[k] = v
			else
				clean[k] = data.Settings[k]
			end
		end
		DataService.Set(player, "Settings", clean)
		return true
	end

	local function setup(player: Player)
		funnelDone[player] = {}
		Launch.funnel(player, 1, "Joined")
		task.spawn(function()
			if DataService.WaitFor(player, 30) then
				Launch.funnel(player, 2, "Data loaded")
				Launch.badge(player, "Welcome")
			end
		end)
	end
	Players.PlayerAdded:Connect(setup)
	for _, p in Players:GetPlayers() do
		setup(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		funnelDone[p] = nil
	end)
end

return Launch
