-- Shift Obby world: 40 procedurally laid-out stages climbing into the sky.
-- Parts tagged "Sun" are solid only in the Sun world and "Moon" parts only in
-- the Moon world (switched on each player's own client). Kill parts are lethal
-- in both worlds and checked on the server.
--
-- Lighting: the glowing mist below the course lights everything from
-- underneath. It also marks the danger zone in one colour, so players read
-- "don't fall" without needing words.
local CollectionService = game:GetService("CollectionService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)

local World = {}

local SUN = Color3.fromRGB(255, 185, 80)
local SUN_DARK = Color3.fromRGB(230, 120, 50)
local MOON = Color3.fromRGB(120, 150, 255)
local MOON_DARK = Color3.fromRGB(80, 70, 200)
local STONE = Color3.fromRGB(235, 225, 210)
local DANGER = Color3.fromRGB(255, 60, 90)

local rng = Random.new(20261220)
local stageFolders: { Folder } = {}
local current: Folder

local function plat(cf: CFrame, size: Vector3, world: string?): (BasePart, BasePart?)
	local color = STONE
	local material = Enum.Material.Marble
	if world == "Sun" then
		color, material = SUN, Enum.Material.SmoothPlastic
	elseif world == "Moon" then
		color, material = MOON, Enum.Material.Glass
	end
	local p = MapKit.part({ Size = size, CFrame = cf, Color = color, Material = material, Parent = current })
	local trim: BasePart? = nil
	if world then
		CollectionService:AddTag(p, world)
		p:SetAttribute("World", world)
		-- glowing edge so the platform's world reads instantly
		trim = MapKit.neon({
			Size = Vector3.new(size.X + 0.2, 0.25, size.Z + 0.2),
			CFrame = cf * CFrame.new(0, size.Y / 2, 0),
			Color = world == "Sun" and SUN_DARK or MOON_DARK,
			CanCollide = false,
			Parent = current,
		}, 0)
		trim.CastShadow = false
		CollectionService:AddTag(trim :: BasePart, world .. "Trim")
	end
	return p, trim
end

local function killPart(cf: CFrame, size: Vector3): BasePart
	local p = MapKit.neon({ Size = size, CFrame = cf, Color = DANGER, Parent = current }, 0)
	MapKit.kill(p)
	return p
end

-- Segment builders. Each takes a start CFrame (standing point, facing -Z of cf)
-- and returns the CFrame where the next checkpoint goes.
local Segments = {}

function Segments.jumps(cf: CFrame, d: number): CFrame
	local n = 5
	local size = 7 - d * 3
	for i = 1, n do
		local gap = 8 + d * 4
		cf = cf * CFrame.new(rng:NextNumber(-4, 4) * d, rng:NextNumber(0, 1.5), -gap)
		plat(cf, Vector3.new(size, 1, size))
	end
	return cf * CFrame.new(0, 0, -10)
end

function Segments.shiftHop(cf: CFrame, d: number): CFrame
	local world = "Sun"
	for i = 1, 7 do
		cf = cf * CFrame.new(rng:NextNumber(-2, 2), 0.5, -(6 + d * 2))
		plat(cf, Vector3.new(5.5 - d * 1.5, 1, 5.5 - d * 1.5), world)
		world = world == "Sun" and "Moon" or "Sun"
	end
	return cf * CFrame.new(0, 0, -10)
end

function Segments.movers(cf: CFrame, d: number): CFrame
	for i = 1, 3 do
		cf = cf * CFrame.new(0, 0, -11)
		local p, trim = plat(cf, Vector3.new(7, 1, 7), (i == 2 and d > 0.3) and "Moon" or nil)
		local offset = cf:VectorToWorldSpace(Vector3.new(16, 0, 0))
		local period = 3.4 - d * 1.4
		for _, part in { p, trim } do
			if part then
				part.Position -= offset / 2
				MapKit.mover(part, offset, period, i * 0.3)
			end
		end
	end
	return cf * CFrame.new(0, 0, -11)
end

function Segments.spinner(cf: CFrame, d: number): CFrame
	local length = 34
	local mid = cf * CFrame.new(0, 0, -length / 2 - 4)
	plat(mid, Vector3.new(10, 1, length))
	for i = 1, 2 do
		local center = mid * CFrame.new(0, 2.6, -length / 2 + i * (length / 3))
		local hub = MapKit.part({ Size = Vector3.new(2, 4, 2), CFrame = center * CFrame.new(0, -0.6, 0), Color = Color3.fromRGB(60, 50, 70), Material = Enum.Material.Metal, Parent = current })
		hub.CanCollide = false
		-- spinning bars animate on the client, so they kill on the client too
		local bar = MapKit.neon({ Size = Vector3.new(16, 1, 1), CFrame = center, Color = DANGER, CanCollide = false, Parent = current }, 0)
		MapKit.clientKill(bar)
		MapKit.spinner(bar, Vector3.new(0, (i % 2 == 0 and 1 or -1) * (1.6 + d * 1.6), 0))
	end
	return mid * CFrame.new(0, 0, -length / 2 - 6)
end

function Segments.lavaBridge(cf: CFrame, d: number): CFrame
	local length = 40
	local mid = cf * CFrame.new(0, -3, -length / 2 - 4)
	killPart(mid, Vector3.new(14, 1, length))
	local world = "Sun"
	for i = 1, 8 do
		local plankCF = cf * CFrame.new(0, 0, -4 - i * (length / 8) + 2)
		plat(plankCF, Vector3.new(4 - d, 1, 3.4), world)
		if i % 2 == 0 or d > 0.5 then
			world = world == "Sun" and "Moon" or "Sun"
		end
	end
	return cf * CFrame.new(0, 0, -length - 10)
end

function Segments.ghostWalls(cf: CFrame, d: number): CFrame
	local length = 44
	local mid = cf * CFrame.new(0, 0, -length / 2 - 4)
	plat(mid, Vector3.new(10, 1, length))
	local world = "Moon"
	for i = 1, 4 do
		local wallCF = mid * CFrame.new(0, 5.5, -length / 2 + i * (length / 5))
		local w = plat(wallCF, Vector3.new(10, 10, 1.2), world)
		w.Transparency = 0.15
		world = world == "Sun" and "Moon" or "Sun"
	end
	-- low kill strips force you to keep moving through the shifting walls
	if d > 0.4 then
		killPart(mid * CFrame.new(0, 0.6, length / 2 - 8), Vector3.new(4, 0.2, 2))
	end
	return mid * CFrame.new(0, 0, -length / 2 - 6)
end

function Segments.climb(cf: CFrame, d: number): CFrame
	cf = cf * CFrame.new(0, 0, -8)
	local truss = Instance.new("TrussPart")
	truss.Anchored = true
	truss.Size = Vector3.new(2, 16, 2)
	truss.CFrame = cf * CFrame.new(0, 8, 0)
	truss.Color = Color3.fromRGB(80, 70, 90)
	truss.Parent = current
	cf = cf * CFrame.new(0, 16, -4)
	plat(cf, Vector3.new(6, 1, 6), d > 0.5 and "Sun" or nil)
	cf = cf * CFrame.new(0, 0.5, -9)
	plat(cf, Vector3.new(5, 1, 5), d > 0.5 and "Moon" or nil)
	return cf * CFrame.new(0, 0, -10)
end

function Segments.conveyor(cf: CFrame, d: number): CFrame
	local length = 36
	local mid = cf * CFrame.new(0, 0, -length / 2 - 4)
	local belt = MapKit.part({ Size = Vector3.new(8, 1, length), CFrame = mid, Color = Color3.fromRGB(50, 45, 60), Material = Enum.Material.DiamondPlate, Parent = current })
	belt.AssemblyLinearVelocity = mid:VectorToWorldSpace(Vector3.new(0, 0, 9 + d * 8))
	for i = 1, 6 do
		local stripe = MapKit.neon({ Size = Vector3.new(8.1, 0.1, 0.6), CFrame = mid * CFrame.new(0, 0.55, -length / 2 + i * (length / 7)), Color = SUN_DARK, CanCollide = false, Parent = current }, 0)
		stripe.CastShadow = false
	end
	killPart(mid * CFrame.new(0, -4, 0), Vector3.new(16, 1, length + 8))
	return mid * CFrame.new(0, 0, -length / 2 - 6)
end

local ORDER = { "jumps", "shiftHop", "movers", "lavaBridge", "spinner", "ghostWalls", "climb", "conveyor" }

local function checkpoint(cf: CFrame, stage: number, folder: Instance): BasePart
	local pad = MapKit.part({
		Name = "Checkpoint",
		Size = Vector3.new(12, 1, 12),
		CFrame = cf,
		Color = Color3.fromRGB(250, 245, 235),
		Material = Enum.Material.Marble,
		Parent = folder,
	})
	pad:SetAttribute("Stage", stage)
	local ring = MapKit.neon({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 9, 9), CFrame = cf * CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(120, 255, 170), CanCollide = false, Parent = folder }, 1.5, 14)
	ring.CastShadow = false
	local post = MapKit.part({ Size = Vector3.new(6, 3, 0.5), CFrame = cf * CFrame.new(0, 4, 5.5), Color = Color3.fromRGB(30, 28, 40), Parent = folder })
	MapKit.sign(post, tostring(stage), Color3.fromRGB(255, 255, 255), Enum.NormalId.Front)
	MapKit.sign(post, tostring(stage), Color3.fromRGB(255, 255, 255), Enum.NormalId.Back)
	MapKit.beam(cf.Position + Vector3.new(0, 0.6, 0), cf.Position + Vector3.new(0, 40, 0), Color3.fromRGB(140, 255, 190), 7, 0.8, folder)
	return pad
end

function World.build()
	local result = { Checkpoints = {} }
	local root = MapKit.root()
	local cps = MapKit.folder("Checkpoints", root)

	-- Spawn island
	local start = CFrame.new(0, 20, 0)
	MapKit.part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 50, 50), CFrame = start * CFrame.new(0, -2, 6) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(240, 230, 215), Material = Enum.Material.Marble })
	MapKit.part({ Shape = Enum.PartType.Ball, Size = Vector3.new(46, 30, 46), CFrame = start * CFrame.new(0, -16, 6), Color = Color3.fromRGB(150, 130, 120), Material = Enum.Material.Rock, CanCollide = false })
	local spawn = MapKit.part({ ClassName = "SpawnLocation", Size = Vector3.new(10, 1, 10), CFrame = start * CFrame.new(0, 0.5, 12), Color = Color3.fromRGB(255, 220, 150), Material = Enum.Material.Marble }) :: SpawnLocation
	spawn.Duration = 0
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	-- sun & moon pillars at the start explain the twist visually
	local sunOrb = MapKit.neon({ Shape = Enum.PartType.Ball, Size = Vector3.one * 5, CFrame = start * CFrame.new(-16, 12, 10), Color = SUN, CanCollide = false }, 3, 40)
	MapKit.part({ Size = Vector3.new(2, 10, 2), CFrame = start * CFrame.new(-16, 5, 10), Color = STONE, Material = Enum.Material.Marble })
	local moonOrb = MapKit.neon({ Shape = Enum.PartType.Ball, Size = Vector3.one * 5, CFrame = start * CFrame.new(16, 12, 10), Color = MOON, CanCollide = false }, 3, 40)
	MapKit.part({ Size = Vector3.new(2, 10, 2), CFrame = start * CFrame.new(16, 5, 10), Color = STONE, Material = Enum.Material.Marble })
	MapKit.particles(sunOrb, SUN, 10)
	MapKit.particles(moonOrb, MOON, 10)
	local board = MapKit.part({ Size = Vector3.new(22, 7, 0.6), CFrame = start * CFrame.new(0, 6, 22) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(30, 28, 40) })
	MapKit.sign(board, "PRESS Q (or tap SHIFT)\nto swap Sun and Moon worlds", Color3.new(1, 1, 1), Enum.NormalId.Back)

	local cf = start
	result.Checkpoints[1] = checkpoint(cf, 1, cps)
	for stage = 1, Config.TotalStages do
		current = MapKit.folder("Stage" .. stage, root)
		table.insert(stageFolders, current)
		local d = math.clamp((stage - 1) / (Config.TotalStages - 1), 0, 1)
		local kind = (stage == 1 and "jumps") or (stage == 2 and "shiftHop") or ORDER[((stage - 1) % #ORDER) + 1]
		local startCF = cf * CFrame.new(0, 0, -6)
		local endCF = Segments[kind](startCF, d)
		-- turn a little and climb so the course spirals up into the sky
		cf = CFrame.new(endCF.Position + Vector3.new(0, 2, 0)) * (endCF - endCF.Position) * CFrame.Angles(0, math.rad(rng:NextNumber(-25, 25)), 0)
		-- glowing mist under the stage (lethal), lighting the course from below
		local span = (startCF.Position - cf.Position)
		local midPos = (startCF.Position + cf.Position) / 2
		local mist = MapKit.part({
			Size = Vector3.new(70, 1, span.Magnitude + 40),
			CFrame = CFrame.lookAt(midPos - Vector3.new(0, 26, 0), midPos - Vector3.new(0, 26, 0) + Vector3.new(span.X, 0, span.Z) * -1),
			Color = stage % 2 == 0 and Color3.fromRGB(255, 120, 150) or Color3.fromRGB(150, 120, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.75,
			CanCollide = false,
			Parent = current,
		})
		mist.CastShadow = false
		MapKit.kill(mist)
		if stage % 8 == 0 then
			MapKit.light(mist, "Surface", mist.Color, 1.2, 24, { Face = Enum.NormalId.Top, Angle = 90 })
		end
		if stage < Config.TotalStages then
			result.Checkpoints[stage + 1] = checkpoint(cf, stage + 1, cps)
		end
	end

	-- Sky dressing: cloud banks below and floating islands around the climb.
	-- Big soft shapes in the mid-ground give scale and depth (layering like a matte painting).
	local decor = MapKit.folder("Decor", root)
	local drng = Random.new(7)
	for i = 1, 26 do
		local p = start.Position:Lerp(cf.Position, i / 26) + Vector3.new(drng:NextNumber(-90, 90), drng:NextNumber(-60, -35), drng:NextNumber(-90, 90))
		for k = 1, 3 do
			MapKit.part({ Shape = Enum.PartType.Ball, Size = Vector3.new(drng:NextNumber(26, 44), drng:NextNumber(12, 18), drng:NextNumber(26, 44)), Position = p + Vector3.new(k * 14 - 28, drng:NextNumber(-3, 3), drng:NextNumber(-8, 8)), Color = Color3.fromRGB(255, 245, 240), Material = Enum.Material.SmoothPlastic, Transparency = 0.15, CanCollide = false, CastShadow = false, Parent = decor })
		end
	end
	for i = 1, 10 do
		local p = start.Position:Lerp(cf.Position, i / 10) + Vector3.new(drng:NextNumber(-120, 120), drng:NextNumber(-10, 30), drng:NextNumber(-120, 120))
		if (p - start.Position:Lerp(cf.Position, i / 10)).Magnitude > 60 then
			local r = drng:NextNumber(10, 18)
			MapKit.part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, r * 2, r * 2), CFrame = CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(120, 170, 80), Material = Enum.Material.Grass, CanCollide = false, Parent = decor })
			MapKit.part({ Shape = Enum.PartType.Ball, Size = Vector3.new(r * 1.8, r * 1.6, r * 1.8), Position = p - Vector3.new(0, r * 0.7, 0), Color = Color3.fromRGB(150, 120, 100), Material = Enum.Material.Rock, CanCollide = false, Parent = decor })
			MapKit.part({ Size = Vector3.new(1.2, 7, 1.2), Position = p + Vector3.new(0, 5, 0), Color = Color3.fromRGB(110, 80, 60), Material = Enum.Material.Wood, CanCollide = false, Parent = decor })
			MapKit.part({ Shape = Enum.PartType.Ball, Size = Vector3.new(7, 6, 7), Position = p + Vector3.new(0, 10, 0), Color = Color3.fromRGB(255, 170, 190), Material = Enum.Material.LeafyGrass, CanCollide = false, Parent = decor })
		end
	end

	-- Finish platform with trophy (the payoff shot)
	local finishCF = cf * CFrame.new(0, 0, -10)
	local finish = MapKit.part({ Name = "Finish", Size = Vector3.new(30, 2, 30), CFrame = finishCF, Color = Color3.fromRGB(255, 225, 140), Material = Enum.Material.Marble })
	local trophy = MapKit.neon({ Size = Vector3.new(4, 7, 4), CFrame = finishCF * CFrame.new(0, 6, 0), Color = Color3.fromRGB(255, 210, 80), CanCollide = false }, 5, 50)
	MapKit.spinner(trophy, Vector3.new(0, 1, 0))
	MapKit.particles(trophy, Color3.fromRGB(255, 230, 120), 30)
	MapKit.billboard(trophy, "YOU MADE IT!", Color3.fromRGB(255, 220, 120), Vector2.new(12, 3), 7)
	result.Finish = finish
	result.FinishSensor = MapKit.part({ Size = Vector3.new(30, 8, 30), CFrame = finishCF * CFrame.new(0, 4, 0), Transparency = 1, CanCollide = false })

	-- Establishing shots
	MapKit.cameraShot(1, CFrame.lookAt(start.Position + Vector3.new(40, 30, 50), start.Position), CFrame.lookAt(start.Position + Vector3.new(20, 12, 34), start.Position + Vector3.new(0, 6, 0)), 4.5, "Two worlds. One path.")
	local cp5 = result.Checkpoints[3].Position
	MapKit.cameraShot(2, CFrame.lookAt(cp5 + Vector3.new(-30, 14, 10), cp5 + Vector3.new(0, 0, -30)), CFrame.lookAt(cp5 + Vector3.new(-14, 8, -6), cp5 + Vector3.new(0, 0, -40)), 3.5, "Swap between Sun and Moon to find the way")
	MapKit.cameraShot(3, CFrame.lookAt(finishCF.Position + Vector3.new(30, 20, 40), finishCF.Position), CFrame.lookAt(finishCF.Position + Vector3.new(10, 10, 20), finishCF.Position + Vector3.new(0, 6, 0)), 4, "Reach the top. Claim the trophy.")

	return result
end

return World
