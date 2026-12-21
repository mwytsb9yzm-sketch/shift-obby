-- MonetizationService: game passes, developer products and timed boosts.
-- * Pass ownership is mirrored to player attributes: player:GetAttribute("Pass_VIP")
-- * Developer products go through a safe ProcessReceipt: each purchase is granted
--   once, recorded in the player's save, and only confirmed after the save succeeds.
-- * Boosts are stored as expiry timestamps (data.Boosts[name] = os.time() + seconds)
--   and mirrored to attributes: player:GetAttribute("Boost_Coins2x")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)

local Monetization = {}
Monetization.PassGranted = Instance.new("BindableEvent") -- (player, passName)
Monetization.ProductHandlers = {} :: { [string]: (Player) -> () }
Monetization.PassHandlers = {} :: { [string]: (Player) -> () }

local config
local passNameById: { [number]: string } = {}
local productNameById: { [number]: string } = {}
local toast: RemoteEvent

local MAX_RECEIPTS = 60

function Monetization.ExtendTemplate(template)
	template.Receipts = template.Receipts or {}
	template.Boosts = template.Boosts or {}
	template.GiftedPasses = template.GiftedPasses or {}
	template.RobuxSpent = template.RobuxSpent or 0
	return template
end

function Monetization.HasPass(player: Player, name: string): boolean
	return player:GetAttribute("Pass_" .. name) == true
end

function Monetization.BoostActive(player: Player, name: string): boolean
	local data = DataService.Get(player)
	local expiry = data and data.Boosts and data.Boosts[name]
	return expiry ~= nil and expiry > os.time()
end

function Monetization.AddBoost(player: Player, name: string, seconds: number)
	local data = DataService.Get(player)
	if not data then
		return
	end
	local now = os.time()
	local current = data.Boosts[name] or 0
	data.Boosts[name] = math.max(current, now) + seconds
	player:SetAttribute("Boost_" .. name, data.Boosts[name])
	DataService.Touch(player, "Boosts")
end

local function grantPass(player: Player, name: string)
	if player:GetAttribute("Pass_" .. name) then
		return
	end
	player:SetAttribute("Pass_" .. name, true)
	local handler = Monetization.PassHandlers[name]
	if handler then
		task.spawn(handler, player)
	end
	Monetization.PassGranted:Fire(player, name)
end
Monetization.GrantPass = grantPass

local function checkPasses(player: Player)
	local data = DataService.WaitFor(player)
	if not data then
		return
	end
	for name, expiry in data.Boosts do
		if expiry > os.time() then
			player:SetAttribute("Boost_" .. name, expiry)
		end
	end
	for name, id in config.GamePasses do
		local owns = data.GiftedPasses[name] == true
		if not owns and id > 0 then
			local ok, result = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
			owns = ok and result == true
		end
		if not owns and RunService:IsStudio() and config.StudioOwnsAllPasses then
			owns = true
		end
		if owns then
			grantPass(player, name)
		end
	end
end

local function processReceipt(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = DataService.WaitFor(player, 10)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if data.Receipts[info.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local name = productNameById[info.ProductId]
	local handler = name and Monetization.ProductHandlers[name]
	if not handler then
		warn("[Monetization] No handler for product", info.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, err = pcall(handler, player)
	if not ok then
		warn("[Monetization] Product handler failed:", err)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	data.Receipts[info.PurchaseId] = os.time()
	data.RobuxSpent += info.CurrencySpent or 0
	-- keep the receipt list small
	local count = 0
	local oldestKey, oldestTime = nil, math.huge
	for k, t in data.Receipts do
		count += 1
		if t < oldestTime then
			oldestKey, oldestTime = k, t
		end
	end
	if count > MAX_RECEIPTS and oldestKey then
		data.Receipts[oldestKey] = nil
	end
	if not DataService.Save(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	toast:FireClient(player, "Thanks for your purchase!", "gold")
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function Monetization.Init(gameConfig)
	config = gameConfig
	toast = Net.event("Toast")
	for name, id in config.GamePasses do
		if id > 0 then
			passNameById[id] = name
		end
	end
	for name, id in config.Products do
		if id > 0 then
			productNameById[id] = name
		end
	end

	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local name = passNameById[passId]
		if purchased and name then
			grantPass(player, name)
			toast:FireClient(player, "Unlocked " .. (config.PassInfo[name] and config.PassInfo[name].Title or name) .. "!", "gold")
		end
	end)

	Players.PlayerAdded:Connect(checkPasses)
	for _, p in Players:GetPlayers() do
		task.spawn(checkPasses, p)
	end
end

return Monetization
