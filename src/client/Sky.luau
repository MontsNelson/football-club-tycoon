--!strict
-- Day / night and weather during matches. Each player picks their own in the Play window, so it only
-- changes on their screen; the club always goes back to daytime and clear skies.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Device = require(script.Parent.Device)

local player = Players.LocalPlayer

local Sky = {}
Sky.time = "Day" -- "Day" | "Night"
Sky.weather = "Clear" -- "Clear" | "Rain" | "Snow"

local DAY = {
	ClockTime = Lighting.ClockTime,
	Brightness = Lighting.Brightness,
	OutdoorAmbient = Lighting.OutdoorAmbient,
}
local NIGHT = { ClockTime = 21.5, Brightness = 1.2, OutdoorAmbient = Color3.fromRGB(105, 112, 145) }

local cloud: Part? = nil
local follow: RBXScriptConnection? = nil

local function stopWeather()
	if follow then
		follow:Disconnect()
		follow = nil
	end
	if cloud then
		cloud:Destroy()
		cloud = nil
	end
end

local function startWeather(kind: string)
	stopWeather()
	if kind == "Clear" then
		return
	end
	local snow = kind == "Snow"
	local p = Instance.new("Part")
	p.Name = "Weather"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(90, 1, 90)
	local e = Instance.new("ParticleEmitter")
	e.EmissionDirection = Enum.NormalId.Bottom
	e.SpreadAngle = Vector2.new(4, 4)
	e.LightInfluence = 0.3
	if snow then
		e.Rate = 220
		e.Speed = NumberRange.new(9, 14)
		e.Lifetime = NumberRange.new(3.5)
		e.Size = NumberSequence.new(0.35)
		e.Color = ColorSequence.new(Color3.new(1, 1, 1))
		e.Transparency = NumberSequence.new(0.1)
	else
		e.Rate = 450
		e.Speed = NumberRange.new(75, 90)
		e.Lifetime = NumberRange.new(0.5)
		e.Size = NumberSequence.new(0.5)
		e.Squash = NumberSequence.new(2.5) -- long thin drops
		e.Color = ColorSequence.new(Color3.fromRGB(190, 215, 255))
		e.Transparency = NumberSequence.new(0.35)
	end
	e.Parent = p
	p.Parent = workspace
	cloud = p
	follow = RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if cam then
			p.CFrame = CFrame.new(cam.CFrame.Position + cam.CFrame.LookVector * 25 + Vector3.new(0, 28, 0))
		end
	end)
end

-- Softer air, richer colours and a little glow. Phones get the cheap parts only.
local LOOK = {
	Day = { tint = Color3.fromRGB(255, 252, 244), contrast = 0.07, saturation = 0.12, air = Color3.fromRGB(199, 214, 235), density = 0.26 },
	Night = { tint = Color3.fromRGB(226, 234, 255), contrast = 0.12, saturation = 0.08, air = Color3.fromRGB(70, 82, 125), density = 0.2 },
}
local grade: ColorCorrectionEffect? = nil
local air: Atmosphere? = nil

local function buildLook()
	local g = Instance.new("ColorCorrectionEffect")
	g.Name = "FP_Grade"
	g.Parent = Lighting
	grade = g
	local a = Instance.new("Atmosphere")
	a.Name = "FP_Air"
	a.Offset = 0.1
	a.Haze = 1.1
	a.Glare = 0.15
	a.Decay = Color3.fromRGB(120, 135, 165)
	a.Parent = Lighting
	air = a
	if not Device.isTouch() then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "FP_Bloom"
		bloom.Intensity = 0.3
		bloom.Size = 18
		bloom.Threshold = 1.5 -- only lamps and neon glow, white kits don't
		bloom.Parent = Lighting
		local rays = Instance.new("SunRaysEffect")
		rays.Name = "FP_Rays"
		rays.Intensity = 0.03
		rays.Spread = 0.6
		rays.Parent = Lighting
	end
end

local function setLook(night: boolean)
	local l = if night then LOOK.Night else LOOK.Day
	local info = TweenInfo.new(1.2)
	if grade then
		TweenService:Create(grade, info, { TintColor = l.tint, Contrast = l.contrast, Saturation = l.saturation }):Play()
	end
	if air then
		TweenService:Create(air, info, { Color = l.air, Density = l.density }):Play()
	end
end

local function apply()
	local inMatch = player:GetAttribute("InMatch") == true
	local night = inMatch and Sky.time == "Night"
	TweenService:Create(Lighting, TweenInfo.new(1.2), if night then NIGHT else DAY):Play()
	setLook(night)
	local world = workspace:FindFirstChild("World")
	for _, l in if world then world:GetDescendants() else {} do
		if l:IsA("SpotLight") and l.Name == "PitchLight" then
			l.Enabled = night
		end
	end
	startWeather(if inMatch then Sky.weather else "Clear")
end

function Sky.init()
	buildLook()
	setLook(false)
	player:GetAttributeChangedSignal("InMatch"):Connect(apply)
	if player:GetAttribute("InMatch") == true then
		apply()
	end
end

return Sky
