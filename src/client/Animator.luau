-- Animator: runs moving / spinning / bobbing parts on the client.
-- The server only tags parts and stores their motion as attributes; every client
-- animates them locally from the shared server clock. That's how smooth obbies
-- do it: no network traffic per frame, no jitter, and the platform's velocity
-- is set so it carries the player standing on it.
-- Attributes: AnimOrigin (CFrame), AnimOffset (Vector3), AnimPeriod (number),
-- AnimPhase (number), AnimSpin (Vector3, rad/s), AnimBob (number, studs)
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Animator = {}

local parts: { [BasePart]: boolean } = {}

local function add(p: Instance)
	if p:IsA("BasePart") then
		parts[p] = true
	end
end

function Animator.start()
	for _, p in CollectionService:GetTagged("Animated") do
		add(p)
	end
	CollectionService:GetInstanceAddedSignal("Animated"):Connect(add)

	RunService.RenderStepped:Connect(function(dt)
		local t = workspace:GetServerTimeNow()
		for p in parts do
			if not p.Parent then
				parts[p] = nil
				continue
			end
			local origin = p:GetAttribute("AnimOrigin")
			if not origin then
				continue
			end
			local old = p.Position
			local cf = origin
			local offset = p:GetAttribute("AnimOffset")
			if offset then
				local period = p:GetAttribute("AnimPeriod") or 3
				local phase = p:GetAttribute("AnimPhase") or 0
				local a = (math.sin((t / period + phase) * math.pi * 2) + 1) / 2
				cf = cf + offset * a
			end
			local bob = p:GetAttribute("AnimBob")
			if bob then
				cf = cf + Vector3.new(0, math.sin(t * 2 + (p:GetAttribute("AnimPhase") or 0) * 6) * bob, 0)
			end
			local spin = p:GetAttribute("AnimSpin")
			if spin then
				cf = cf * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				p.AssemblyAngularVelocity = origin:VectorToWorldSpace(spin)
			end
			p.CFrame = cf
			if dt > 0 then
				p.AssemblyLinearVelocity = (p.Position - old) / dt
			end
		end
	end)

	-- Kill parts that move on the client must also kill on the client.
	local player = Players.LocalPlayer
	local function hookKill(p: Instance)
		if not p:IsA("BasePart") then
			return
		end
		p.Touched:Connect(function(hit)
			local character = player.Character
			if character and hit:IsDescendantOf(character) then
				local hum = character:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then
					hum.Health = 0
				end
			end
		end)
	end
	for _, p in CollectionService:GetTagged("ClientKill") do
		hookKill(p)
	end
	CollectionService:GetInstanceAddedSignal("ClientKill"):Connect(hookKill)
end

return Animator
