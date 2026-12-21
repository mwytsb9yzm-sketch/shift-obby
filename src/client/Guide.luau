-- Guide: a glowing path from the player to "where to go next", plus a bouncing
-- marker over the target. New players who don't know what to do leave within
-- a minute; a leading line answers the question without any text.
--
-- Guide.set(target: BasePart?, color: Color3?) points at a part (nil hides it).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Guide = {}

local player = Players.LocalPlayer
local beam: Beam? = nil
local a0: Attachment? = nil
local a1: Attachment? = nil
local marker: BillboardGui? = nil
local markerLabel: TextLabel? = nil
local current: BasePart? = nil

local function ensure()
	if beam then
		return
	end
	local b = Instance.new("Beam")
	b.Name = "GuideBeam"
	b.FaceCamera = true
	b.Width0 = 0.6
	b.Width1 = 0.6
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Segments = 20
	b.CurveSize0 = 0
	b.CurveSize1 = 0
	-- dashes: a gradient that repeats along the beam reads like a moving path
	b.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.08, 0.25),
		NumberSequenceKeypoint.new(0.9, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam = b

	local gui = Instance.new("BillboardGui")
	gui.Name = "GuideMarker"
	gui.AlwaysOnTop = true
	gui.Size = UDim2.fromOffset(70, 70)
	gui.StudsOffset = Vector3.new(0, 5, 0)
	gui.LightInfluence = 0
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = "\u{2B07}\u{FE0F}"
	l.TextScaled = true
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Parent = gui
	marker = gui
	markerLabel = l

	RunService.RenderStepped:Connect(function()
		if marker and marker.Enabled and current then
			marker.StudsOffset = Vector3.new(0, 5 + math.abs(math.sin(os.clock() * 4)) * 1.5, 0)
		end
	end)
end

local function attach()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not beam then
		return false
	end
	if not a0 or a0.Parent ~= root then
		a0 = Instance.new("Attachment")
		a0.Name = "GuideFrom"
		a0.Position = Vector3.new(0, -2.4, 0)
		a0.Parent = root
	end
	beam.Attachment0 = a0
	-- live outside the character so dying/respawning never destroys the beam
	if beam.Parent ~= workspace.CurrentCamera then
		beam.Parent = workspace.CurrentCamera
	end
	return true
end

Guide.enabled = true
function Guide.set(target: BasePart?, color: Color3?, icon: string?)
	ensure()
	if not Guide.enabled then
		target = nil
	end
	local b = beam :: Beam
	local m = marker :: BillboardGui
	if target == current and target ~= nil then
		return
	end
	current = target
	if not target or not attach() then
		b.Enabled = false
		m.Enabled = false
		return
	end
	if a1 then
		a1:Destroy()
	end
	a1 = Instance.new("Attachment")
	a1.Name = "GuideTo"
	a1.Parent = target
	b.Attachment1 = a1
	local c = color or Color3.fromRGB(255, 230, 120)
	b.Color = ColorSequence.new(c)
	b.Enabled = true
	m.Adornee = target
	m.Parent = player:WaitForChild("PlayerGui")
	m.Enabled = true
	if markerLabel then
		markerLabel.Text = icon or "\u{2B07}\u{FE0F}"
	end
end

-- Re-attach after respawn
player.CharacterAdded:Connect(function()
	local t = current
	current = nil
	task.wait(0.5)
	if t and t.Parent then
		Guide.set(t)
	end
end)

return Guide
