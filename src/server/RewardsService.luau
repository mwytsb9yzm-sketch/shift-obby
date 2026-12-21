-- RewardsService: free rewards that bring players back and keep them playing.
--   * Playtime gifts: unlock after N minutes in this session (claim in the Gifts menu).
--   * Daily login streak: a 7-day calendar; missing a day resets it.
-- Everything is validated on the server (the client only shows timers).
--
-- Config (per game):
--   Rewards = {
--     Currency = "Coins",                       -- data key the amounts go to
--     Playtime = { { Minutes = 2, Amount = 50 }, { Minutes = 10, Boost = "Coins2x", Seconds = 300 }, ... },
--     Daily = { 100, 150, 200, 300, 400, 500, 1000 }, -- or nil to disable
--   }
local Players = game:GetService("Players")

local Net = require(game:GetService("ReplicatedStorage").Shared.Net)
local DataService = require(script.Parent.DataService)
local Monetization = require(script.Parent.MonetizationService)

local Rewards = {}

local cfg: any = nil
local claimed: { [Player]: { [number]: boolean } } = {}

function Rewards.ExtendTemplate(template)
	template.LoginDay = template.LoginDay or 0
	template.LoginStreak = template.LoginStreak or 0
	return template
end

local function today(): number
	return math.floor(os.time() / 86400)
end

local function grant(player: Player, reward): string
	if reward.Boost then
		Monetization.AddBoost(player, reward.Boost, reward.Seconds or 300)
		return string.format("%d min boost!", math.floor((reward.Seconds or 300) / 60))
	end
	DataService.Increment(player, cfg.Currency, reward.Amount or 0)
	return "+" .. tostring(reward.Amount or 0)
end

-- Login state for the client: LoginClaimable (bool) and LoginStreak (the day it would be)
local function refreshLogin(player: Player)
	local data = DataService.Get(player)
	if not data or not cfg.Daily then
		return
	end
	local d = today()
	local claimable = data.LoginDay ~= d
	local nextStreak = (data.LoginDay == d - 1) and data.LoginStreak + 1 or 1
	if not claimable then
		nextStreak = data.LoginStreak
	end
	if nextStreak > #cfg.Daily then
		nextStreak = 1
	end
	player:SetAttribute("LoginClaimable", claimable)
	player:SetAttribute("LoginDayIndex", nextStreak)
end

local function setup(player: Player)
	player:SetAttribute("JoinTime", os.time())
	claimed[player] = {}
	task.spawn(function()
		DataService.WaitFor(player, 30)
		refreshLogin(player)
	end)
end

function Rewards.Init(gameConfig)
	cfg = gameConfig.Rewards
	assert(cfg and cfg.Currency, "Config.Rewards.Currency is required")
	cfg.Playtime = cfg.Playtime or {}

	Net.func("ClaimPlaytime").OnServerInvoke = function(player: Player, index: any)
		if typeof(index) ~= "number" then
			return false, "Bad request"
		end
		local reward = cfg.Playtime[index]
		local mine = claimed[player]
		if not reward or not mine then
			return false, "Unknown gift"
		end
		if mine[index] then
			return false, "Already claimed"
		end
		local joined = player:GetAttribute("JoinTime") or os.time()
		if os.time() - joined < reward.Minutes * 60 - 2 then
			return false, "Not ready yet"
		end
		if not DataService.Get(player) then
			return false, "Data still loading"
		end
		mine[index] = true
		player:SetAttribute("Gift_" .. index, true)
		return true, "Gift opened: " .. grant(player, reward)
	end

	Net.func("ClaimLogin").OnServerInvoke = function(player: Player)
		local data = DataService.Get(player)
		if not cfg.Daily or not data then
			return false, "Not available"
		end
		local d = today()
		if data.LoginDay == d then
			return false, "Come back tomorrow!"
		end
		local streak = (data.LoginDay == d - 1) and data.LoginStreak + 1 or 1
		if streak > #cfg.Daily then
			streak = 1
		end
		DataService.Set(player, "LoginStreak", streak)
		DataService.Set(player, "LoginDay", d)
		local amount = cfg.Daily[streak]
		DataService.Increment(player, cfg.Currency, amount)
		refreshLogin(player)
		return true, string.format("Day %d reward: +%d!", streak, amount)
	end

	Players.PlayerAdded:Connect(setup)
	for _, p in Players:GetPlayers() do
		setup(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		claimed[p] = nil
	end)
end

return Rewards
