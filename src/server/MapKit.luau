-- MapKit: helpers for building good-looking maps from code.
-- Includes moving/spinning platforms that actually carry players (velocity is set
-- each frame, the same trick conveyor belts use), kill bricks, signs, lights,
-- camera shots for the intro "establishing shot", and colour-graded zones.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local MapKit = {}

local mapFolder: Folder? = nil

function MapKit.folder(name: string, parent: Instance?): Folder
	parent = parent or workspace
	local f = (parent :: Instance):FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f :: Folder
end

function MapKit.root(): Folder
	if not mapFolder then
		mapFolder = MapKit.folder("Map", workspace)
	end
	return mapFolder :: Folder
end

local function apply(inst: Instance, props: { [string]: any }, skip: { [string]: boolean })
	for k, v in props do
		if not skip[k] then
			(inst :: any)[k] = v
		end
	end
end

local SKIP = { Parent = true, Position = true, Rotation = true, Corner = true }

-- MapKit.part({ Size = Vector3, CFrame or Position, Color, Material, ... })
function MapKit.part(props: { [string]: any }): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	local skip = table.clone(SKIP)
	skip.ClassName = true
	apply(p, props, skip)
	if props.Position and not props.CFrame then
		local rot = props.Rotation or Vector3.zero
		p.CFrame = CFrame.new(props.Position) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
	end
	if props.CastShadow == nil then
		local s = p.Size
		if p.Material == Enum.Material.Neon or p.Transparency > 0.3 or math.min(s.X, s.Y, s.Z) < 0.6 or (s.X * s.Y * s.Z) < 6 then
			p.CastShadow = false
		end
	end
	p.Parent = props.Parent or MapKit.root()
	return p
end

function MapKit.model(name: string, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent or MapKit.root()
	return m
end

-- Practical light inside a part. kind = "Point" | "Spot" | "Surface"
function MapKit.light(parent: Instance, kind: string, color: Color3, brightness: number, range: number, extra: { [string]: any }?): Light
	local l = Instance.new(kind .. "Light") :: Light
	l.Color = color
	l.Brightness = brightness
	;(l :: any).Range = range
	l.Shadows = false -- shadow-casting lights are the #1 cost in Future lighting; opt in per light
	if extra then
		apply(l, extra, {})
	end
	l.Parent = parent
	return l
end

-- Glowing neon part with a matching light: these are the "motivated" light
-- sources that justify where light falls in the scene.
function MapKit.neon(props: { [string]: any }, brightness: number?, range: number?): BasePart
	props.Material = Enum.Material.Neon
	local p = MapKit.part(props)
	if brightness and brightness > 0 then
		MapKit.light(p, "Point", p.Color, brightness, range or 14)
	end
	return p
end

function MapKit.sign(part: BasePart, text: string, textColor: Color3?, face: Enum.NormalId?, font: Enum.Font?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Brightness = 2
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = font or Enum.Font.FredokaOne
	label.TextColor3 = textColor or Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = 0.3
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = part
	return label
end

function MapKit.billboard(part: BasePart, text: string, color: Color3?, studs: Vector2?, offset: number?): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale((studs or Vector2.new(8, 2)).X, (studs or Vector2.new(8, 2)).Y)
	gui.StudsOffset = Vector3.new(0, offset or 4, 0)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = part
	return label
end

function MapKit.particles(parent: Instance, color: Color3, rate: number?, extra: { [string]: any }?): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.Rate = rate or 8
	e.Lifetime = NumberRange.new(1.5, 3)
	e.Speed = NumberRange.new(1, 3)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	if extra then
		apply(e, extra, {})
	end
	e.Parent = parent
	return e
end

-- Intro camera shots, played by the client's Cinematic module on first join.
function MapKit.cameraShot(order: number, from: CFrame, to: CFrame, duration: number, caption: string?)
	local folder = MapKit.folder("CameraShots", workspace)
	local shot = Instance.new("Configuration")
	shot.Name = "Shot" .. order
	shot:SetAttribute("Order", order)
	shot:SetAttribute("From", from)
	shot:SetAttribute("To", to)
	shot:SetAttribute("Duration", duration)
	shot:SetAttribute("Caption", caption or "")
	shot.Parent = folder
end

-- Colour-graded zone. When a player walks in, their screen grading tweens to this
-- look (a "colour script", like each act of an animated film having its palette).
function MapKit.zone(name: string, cf: CFrame, size: Vector3, grade: { [string]: any }): BasePart
	local folder = MapKit.folder("Zones", workspace)
	local z = MapKit.part({
		Name = name,
		CFrame = cf,
		Size = size,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = folder,
	})
	for k, v in grade do
		z:SetAttribute(k, v)
	end
	return z
end

-- Moving / spinning platforms ---------------------------------------------
-- Motion runs on each client (see client/Animator.luau): smooth, synced to the
-- server clock, and no per-frame network traffic.
function MapKit.mover(part: BasePart, offset: Vector3, period: number, phase: number?)
	part:SetAttribute("AnimOrigin", part.CFrame)
	part:SetAttribute("AnimOffset", offset)
	part:SetAttribute("AnimPeriod", period)
	part:SetAttribute("AnimPhase", phase or 0)
	CollectionService:AddTag(part, "Animated")
end

-- spin = radians per second around local X/Y/Z
function MapKit.spinner(part: BasePart, spin: Vector3)
	part:SetAttribute("AnimOrigin", part.CFrame)
	part:SetAttribute("AnimSpin", spin)
	CollectionService:AddTag(part, "Animated")
end

function MapKit.bob(part: BasePart, studs: number, phase: number?)
	part:SetAttribute("AnimOrigin", part.CFrame)
	part:SetAttribute("AnimBob", studs)
	part:SetAttribute("AnimPhase", phase or math.random())
	CollectionService:AddTag(part, "Animated")
end

-- A part that kills on touch on the client (for parts that move client-side).
function MapKit.clientKill(part: BasePart)
	CollectionService:AddTag(part, "ClientKill")
end

-- Light shaft: a soft glowing beam between two points (god rays / spotlights).
function MapKit.beam(from: Vector3, to: Vector3, color: Color3, width: number, transparency: number?, parent: Instance?): Beam
	local holder = MapKit.part({ Size = Vector3.one * 0.2, Position = from, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = parent })
	local a0 = Instance.new("Attachment")
	a0.Parent = holder
	local a1 = Instance.new("Attachment")
	a1.Position = holder.CFrame:PointToObjectSpace(to)
	a1.Parent = holder
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Color = ColorSequence.new(color)
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Width0 = width * 0.6
	b.Width1 = width
	b.FaceCamera = true
	b.Segments = 1
	b.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, transparency or 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	b.Parent = holder
	return b
end

-- Outline glow on an interactable (use sparingly: max ~30 per client).
function MapKit.highlight(target: Instance, color: Color3, fill: number?): Highlight
	local h = Instance.new("Highlight")
	h.FillColor = color
	h.FillTransparency = fill or 0.85
	h.OutlineColor = color
	h.OutlineTransparency = 0.1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = target
	return h
end

-- Floating ambient motes (fireflies, embers, dust) over an area.
function MapKit.motes(center: Vector3, size: Vector3, color: Color3, rate: number, parent: Instance?)
	local area = MapKit.part({ Size = size, Position = center, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = parent })
	local e = Instance.new("ParticleEmitter")
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Rate = rate
	e.Lifetime = NumberRange.new(4, 7)
	e.Speed = NumberRange.new(0.3, 1.2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.25), NumberSequenceKeypoint.new(0.8, 0.25), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = area
	return e
end

-- Kill bricks ----------------------------------------------------------------
local killHooked = false
function MapKit.kill(part: BasePart)
	CollectionService:AddTag(part, "Kill")
	if killHooked then
		return
	end
	killHooked = true
	local function hook(p: Instance)
		if p:IsA("BasePart") then
			p.Touched:Connect(function(hit)
				local character = hit.Parent
				local hum = character and character:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 and Players:GetPlayerFromCharacter(character) then
					hum.Health = 0
				end
			end)
		end
	end
	for _, p in CollectionService:GetTagged("Kill") do
		hook(p)
	end
	CollectionService:GetInstanceAddedSignal("Kill"):Connect(hook)
end

-- Helper: player from any touching part.
function MapKit.playerFromHit(hit: BasePart): Player?
	local model = hit:FindFirstAncestorOfClass("Model")
	if not model then
		return nil
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	return Players:GetPlayerFromCharacter(model)
end

return MapKit
