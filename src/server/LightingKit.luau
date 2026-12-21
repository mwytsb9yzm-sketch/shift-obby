-- LightingKit: film-style lighting presets.
--
-- Principles borrowed from film and animation lighting:
--  * Key / fill / rim: one strong motivated key (sun, lava, neon), a soft
--    coloured fill from the sky (Ambient/OutdoorAmbient), and rim light from
--    practical lights placed behind subjects so silhouettes pop.
--  * Colour contrast: warm key against a cool fill (orange/teal, gold/purple)
--    is the most-used palette in modern films because skin and props read
--    clearly against it.
--  * Atmospheric perspective: haze makes far things lighter and bluer, which
--    gives depth and pushes the eye to the sharp, saturated foreground.
--  * Focal glow: Bloom only on the brightest neon so objectives and shops glow
--    and pull the eye; everything else stays slightly darker.
--  * Grade, don't flatten: gentle contrast and saturation boost, never pure
--    black shadows (kids' games need readable silhouettes).
local Lighting = game:GetService("Lighting")

local LightingKit = {}

local function ensure(className: string, name: string): Instance
	local inst = Lighting:FindFirstChild(name)
	if not inst then
		inst = Instance.new(className)
		inst.Name = name
		inst.Parent = Lighting
	end
	return inst
end

export type Preset = {
	ClockTime: number,
	GeographicLatitude: number?,
	Brightness: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	ColorShift_Top: Color3?,
	ColorShift_Bottom: Color3?,
	EnvironmentDiffuseScale: number?,
	EnvironmentSpecularScale: number?,
	ExposureCompensation: number?,
	ShadowSoftness: number?,
	Atmosphere: { Density: number, Offset: number, Color: Color3, Decay: Color3, Glare: number, Haze: number },
	Bloom: { Intensity: number, Size: number, Threshold: number },
	Grade: { Brightness: number, Contrast: number, Saturation: number, TintColor: Color3 },
	SunRays: { Intensity: number, Spread: number }?,
	DepthOfField: { FarIntensity: number, FocusDistance: number, InFocusRadius: number, NearIntensity: number }?,
	Sky: { StarCount: number?, CelestialBodiesShown: boolean?, MoonAngularSize: number?, SunAngularSize: number? }?,
	FogEnd: number?,
	FogColor: Color3?,
	GlobalShadows: boolean?,
	Clouds: { Cover: number, Density: number, Color: Color3 }?,
}

function LightingKit.apply(p: Preset)
	Lighting.ClockTime = p.ClockTime
	Lighting.GeographicLatitude = p.GeographicLatitude or 41.7
	Lighting.Brightness = p.Brightness
	Lighting.Ambient = p.Ambient
	Lighting.OutdoorAmbient = p.OutdoorAmbient
	Lighting.ColorShift_Top = p.ColorShift_Top or Color3.new(0, 0, 0)
	Lighting.ColorShift_Bottom = p.ColorShift_Bottom or Color3.new(0, 0, 0)
	Lighting.EnvironmentDiffuseScale = p.EnvironmentDiffuseScale or 1
	Lighting.EnvironmentSpecularScale = p.EnvironmentSpecularScale or 1
	Lighting.ExposureCompensation = p.ExposureCompensation or 0
	Lighting.ShadowSoftness = p.ShadowSoftness or 0.2
	Lighting.GlobalShadows = p.GlobalShadows ~= false
	if p.FogEnd then
		Lighting.FogEnd = p.FogEnd
		Lighting.FogStart = 0
		Lighting.FogColor = p.FogColor or Color3.new(0, 0, 0)
	end

	local atmo = ensure("Atmosphere", "Atmosphere") :: Atmosphere
	for k, v in p.Atmosphere do
		(atmo :: any)[k] = v
	end

	local bloom = ensure("BloomEffect", "Bloom") :: BloomEffect
	for k, v in p.Bloom do
		(bloom :: any)[k] = v
	end

	local cc = ensure("ColorCorrectionEffect", "Grade") :: ColorCorrectionEffect
	for k, v in p.Grade do
		(cc :: any)[k] = v
	end

	if p.SunRays then
		local rays = ensure("SunRaysEffect", "SunRays") :: SunRaysEffect
		rays.Intensity = p.SunRays.Intensity
		rays.Spread = p.SunRays.Spread
	end

	if p.DepthOfField then
		local dof = ensure("DepthOfFieldEffect", "DepthOfField") :: DepthOfFieldEffect
		for k, v in p.DepthOfField do
			(dof :: any)[k] = v
		end
	end

	if p.Clouds then
		pcall(function()
			local terrain = workspace:FindFirstChildOfClass("Terrain")
			if terrain then
				local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
				clouds.Cover = p.Clouds.Cover
				clouds.Density = p.Clouds.Density
				clouds.Color = p.Clouds.Color
				clouds.Parent = terrain
			end
		end)
	end

	local sky = ensure("Sky", "Sky") :: Sky
	if p.Sky then
		for k, v in p.Sky do
			(sky :: any)[k] = v
		end
	end
end

return LightingKit
