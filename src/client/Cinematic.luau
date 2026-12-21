-- Cinematic: the film tricks on the client.
--  * playIntro: an establishing shot on first join. Letterbox bars, a title
--    card and slow camera moves across the map, like a movie's opening. It
--    shows new players the best-looking parts of the game (and what to buy)
--    in the first seconds, when most players decide whether to stay.
--  * startZoneGrading: each zone has its own colour grade and haze, and the
--    screen eases between them as you walk (a "colour script").
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local Cinematic = {}

local introPlayed = false

function Cinematic.playIntro(title: string, subtitle: string)
	if introPlayed then
		return
	end
	introPlayed = true
	local folder = workspace:WaitForChild("CameraShots", 10)
	if not folder then
		return
	end
	local shots = folder:GetChildren()
	table.sort(shots, function(a, b)
		return (a:GetAttribute("Order") or 0) < (b:GetAttribute("Order") or 0)
	end)
	if #shots == 0 then
		return
	end

	local camera = workspace.CurrentCamera
	local screen = UIKit.screen("Intro", 45)
	local skipped = false

	UIKit.letterbox(true)
	camera.CameraType = Enum.CameraType.Scriptable

	local titleLabel = UIKit.label(screen, title, {
		Size = UDim2.new(0.8, 0, 0.12, 0),
		Position = UDim2.new(0.1, 0, 0.36, 0),
		TextTransparency = 1,
		TextColor3 = UIKit.Theme.Primary,
	})
	local subLabel = UIKit.label(screen, subtitle, {
		Size = UDim2.new(0.6, 0, 0.05, 0),
		Position = UDim2.new(0.2, 0, 0.49, 0),
		TextTransparency = 1,
		Font = UIKit.Theme.BodyFont,
	})
	local caption = UIKit.label(screen, "", {
		Size = UDim2.new(0.7, 0, 0.045, 0),
		Position = UDim2.new(0.15, 0, 0.92, 0),
		Font = UIKit.Theme.BodyFont,
		TextTransparency = 1,
	})
	local skip = UIKit.button(screen, "Skip", "accent", function()
		skipped = true
	end, { Size = UDim2.fromOffset(110, 44), Position = UDim2.new(1, -130, 0.02, 0) })

	local skipKey = UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return) then
			skipped = true
		end
	end)

	local fade = TweenInfo.new(0.8)
	TweenService:Create(titleLabel, fade, { TextTransparency = 0 }):Play()
	TweenService:Create(subLabel, fade, { TextTransparency = 0 }):Play()

	for i, shot in shots do
		if skipped then
			break
		end
		local from = shot:GetAttribute("From") :: CFrame
		local to = shot:GetAttribute("To") :: CFrame
		local duration = shot:GetAttribute("Duration") or 4
		camera.CFrame = from
		caption.Text = shot:GetAttribute("Caption") or ""
		TweenService:Create(caption, TweenInfo.new(0.5), { TextTransparency = caption.Text == "" and 1 or 0 }):Play()
		if i == 2 then
			TweenService:Create(titleLabel, fade, { TextTransparency = 1 }):Play()
			TweenService:Create(subLabel, fade, { TextTransparency = 1 }):Play()
		end
		local tween = TweenService:Create(camera, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = to })
		tween:Play()
		local t0 = os.clock()
		while os.clock() - t0 < duration and not skipped do
			task.wait(0.05)
		end
		tween:Cancel()
	end

	skipKey:Disconnect()
	camera.CameraType = Enum.CameraType.Custom
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if hum then
		camera.CameraSubject = hum
	end
	UIKit.letterbox(false)
	screen:Destroy()
end

-- Zone grading ---------------------------------------------------------------
local function inside(part: BasePart, point: Vector3): boolean
	local rel = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2
	return math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y and math.abs(rel.Z) <= half.Z
end

function Cinematic.startZoneGrading()
	local zones = workspace:WaitForChild("Zones", 10)
	if not zones then
		return
	end
	local grade = Lighting:WaitForChild("Grade", 10) :: ColorCorrectionEffect
	local atmo = Lighting:WaitForChild("Atmosphere", 10) :: Atmosphere
	if not grade or not atmo then
		return
	end
	local defaults = {
		Tint = grade.TintColor,
		Saturation = grade.Saturation,
		Contrast = grade.Contrast,
		Brightness = grade.Brightness,
		AtmoColor = atmo.Color,
		AtmoDecay = atmo.Decay,
		Density = atmo.Density,
		Haze = atmo.Haze,
		Exposure = Lighting.ExposureCompensation,
	}
	local current: Instance? = nil
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Sine)

	local function applyZone(z: Instance?)
		local function v(name: string)
			local value = z and z:GetAttribute(name)
			if value == nil then
				return (defaults :: any)[name]
			end
			return value
		end
		TweenService:Create(grade, info, {
			TintColor = v("Tint"),
			Saturation = v("Saturation"),
			Contrast = v("Contrast"),
			Brightness = v("Brightness"),
		}):Play()
		TweenService:Create(atmo, info, {
			Color = v("AtmoColor"),
			Decay = v("AtmoDecay"),
			Density = v("Density"),
			Haze = v("Haze"),
		}):Play()
		TweenService:Create(Lighting, info, { ExposureCompensation = v("Exposure") }):Play()
	end

	task.spawn(function()
		while true do
			task.wait(0.4)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local found: Instance? = nil
				for _, z in zones:GetChildren() do
					if z:IsA("BasePart") and inside(z, root.Position) then
						found = z
						break
					end
				end
				if found ~= current then
					current = found
					applyZone(found)
				end
			end
		end
	end)
end

return Cinematic
