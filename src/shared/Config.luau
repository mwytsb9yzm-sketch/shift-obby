-- Shift Obby: Sun & Moon — configuration.
-- Paste your Game Pass / Developer Product IDs below (0 = not set up yet).
local Config = {}

Config.GameName = "Shift Obby"
Config.DataStore = "ShiftObby_v1"
Config.StudioOwnsAllPasses = false

Config.TotalStages = 40
Config.ShiftCooldown = 0.3
Config.SkipOfferDeaths = 4 -- offer a skip after dying this many times on one stage

Config.GamePasses = {
	VIP = 0,
	RainbowTrail = 0,
	SpeedCoil = 0,
	GravityCoil = 0,
	DoubleCoins = 0,
}

Config.PassInfo = {
	VIP = { Title = "VIP", Desc = "2x coins, gold name tag, VIP trail", Price = 249, Color = Color3.fromRGB(255, 205, 70) },
	RainbowTrail = { Title = "Rainbow Trail", Desc = "A shimmering rainbow trail", Price = 99, Color = Color3.fromRGB(255, 120, 200) },
	SpeedCoil = { Title = "Speed Coil", Desc = "Run 50% faster while held", Price = 149, Color = Color3.fromRGB(90, 200, 255) },
	GravityCoil = { Title = "Gravity Coil", Desc = "Jump much higher while held", Price = 199, Color = Color3.fromRGB(170, 120, 255) },
	DoubleCoins = { Title = "2x Coins", Desc = "Double coins from every stage", Price = 149, Color = Color3.fromRGB(255, 220, 90) },
}

Config.Products = {
	SkipStage = 0,
	Skip5 = 0,
	CoinsSmall = 0,
	CoinsLarge = 0,
}

Config.ProductInfo = {
	SkipStage = { Title = "Skip Stage", Desc = "Jump to the next checkpoint", Price = 19, Color = Color3.fromRGB(120, 230, 140) },
	Skip5 = { Title = "Skip 5 Stages", Desc = "Best value skip", Price = 69, Color = Color3.fromRGB(90, 210, 120) },
	CoinsSmall = { Title = "500 Coins", Desc = "Unlock trails faster", Price = 35, Color = Color3.fromRGB(255, 220, 90) },
	CoinsLarge = { Title = "4,000 Coins", Desc = "Unlock every trail", Price = 199, Color = Color3.fromRGB(255, 190, 60) },
}

-- Cosmetic trails bought with coins.
Config.Trails = {
	{ Name = "Sunbeam", Cost = 0, A = Color3.fromRGB(255, 220, 120), B = Color3.fromRGB(255, 140, 60) },
	{ Name = "Moonlight", Cost = 150, A = Color3.fromRGB(170, 200, 255), B = Color3.fromRGB(90, 110, 255) },
	{ Name = "Ember", Cost = 400, A = Color3.fromRGB(255, 90, 40), B = Color3.fromRGB(255, 220, 60) },
	{ Name = "Aqua", Cost = 700, A = Color3.fromRGB(80, 240, 255), B = Color3.fromRGB(40, 120, 255) },
	{ Name = "Toxic", Cost = 1100, A = Color3.fromRGB(160, 255, 80), B = Color3.fromRGB(30, 160, 60) },
	{ Name = "Nebula", Cost = 1800, A = Color3.fromRGB(230, 120, 255), B = Color3.fromRGB(70, 40, 160) },
	{ Name = "Eclipse", Cost = 3000, A = Color3.fromRGB(255, 255, 255), B = Color3.fromRGB(20, 20, 30) },
}

function Config.stageCoins(stage: number): number
	return 5 + stage * 2
end
Config.FinishCoins = 500

-- Free rewards (RewardsService): playtime gifts this session + 7-day login streak.
-- Keep these well below the Robux packs so paying still feels worth it.
Config.Rewards = {
	Currency = "Coins",
	Playtime = { { Minutes = 2, Amount = 20 }, { Minutes = 5, Amount = 40 }, { Minutes = 10, Amount = 60 }, { Minutes = 15, Amount = 80 }, { Minutes = 25, Amount = 120 }, { Minutes = 40, Amount = 200 } },
	Daily = { 25, 40, 60, 80, 100, 150, 300 },
}

-- Redeem codes (Settings > code box). Codes are case-insensitive, one use per player.
-- Add new ones for updates/milestones and post them on your group/socials.
Config.Codes = { LAUNCH = 150, SHIFT = 100 }

-- Badge IDs from the Creator Dashboard (Associated Items > Badges). 0 = not created yet (skipped).
Config.Badges = { Welcome = 0, Stage10 = 0, Finished = 0 }

return Config
