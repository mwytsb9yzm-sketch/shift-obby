-- MapKit: helpers for building good-looking maps from code.
-- Includes moving/spinning platforms that actually carry players (velocity is set
-- each frame, the same trick conveyor belts use), kill bricks, signs, lights,
-- camera shots for the intro "establishing shot", and colour-graded zones.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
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
	l.Shadows = true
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
	if brightness ~= 0 then
		MapKit.light(p, "Point", p.Color, brightness or 1.5, range or 14)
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
type Mover = { part: BasePart, origin: CFrame, offset: Vector3, period: number, phase: number, spin: Vector3? }
local movers: { Mover } = {}
local moverConnection: RBXScriptConnection? = nil

local function startMovers()
	if moverConnection then
		return
	end
	moverConnection = RunService.Heartbeat:Connect(function(dt)
		local t = os.clock()
		for _, m in movers do
			if m.part.Parent then
				local old = m.part.Position
				local cf = m.origin
				if m.offset.Magnitude > 0 then
					local alpha = (math.sin((t / m.period + m.phase) * math.pi * 2) + 1) / 2
					cf = cf + m.offset * alpha
				end
				if m.spin then
					cf = cf * CFrame.Angles(m.spin.X * t, m.spin.Y * t, m.spin.Z * t)
				end
				m.part.CFrame = cf
				if dt > 0 then
					m.part.AssemblyLinearVelocity = (m.part.Position - old) / dt
				end
				if m.spin then
					m.part.AssemblyAngularVelocity = m.origin:VectorToWorldSpace(m.spin)
				end
			end
		end
	end)
end

function MapKit.mover(part: BasePart, offset: Vector3, period: number, phase: number?)
	table.insert(movers, { part = part, origin = part.CFrame, offset = offset, period = period, phase = phase or 0 })
	startMovers()
end

-- spin = radians per second around local X/Y/Z
function MapKit.spinner(part: BasePart, spin: Vector3)
	table.insert(movers, { part = part, origin = part.CFrame, offset = Vector3.zero, period = 1, phase = 0, spin = spin })
	startMovers()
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
