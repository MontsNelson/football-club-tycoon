--!strict
-- Day / night and weather during matches. Each player picks their own in the Play window, so it only
-- changes on their screen; the club always goes back to daytime and clear skies.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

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

local function apply()
	local inMatch = player:GetAttribute("InMatch") == true
	local night = inMatch and Sky.time == "Night"
	TweenService:Create(Lighting, TweenInfo.new(1.2), if night then NIGHT else DAY):Play()
	local world = workspace:FindFirstChild("World")
	for _, l in if world then world:GetDescendants() else {} do
		if l:IsA("SpotLight") and l.Name == "PitchLight" then
			l.Enabled = night
		end
	end
	startWeather(if inMatch then Sky.weather else "Clear")
end

function Sky.init()
	player:GetAttributeChangedSignal("InMatch"):Connect(apply)
	if player:GetAttribute("InMatch") == true then
		apply()
	end
end

return Sky
