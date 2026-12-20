--!strict
-- Camera shake, FOV punch, confetti and big text for match events.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local UI = require(script.Parent.UI)

local player = Players.LocalPlayer
local Effects = {}

local shake = 0
local BASE_FOV = 70

function Effects.shake(amount: number)
	shake = math.max(shake, amount)
end

function Effects.fovPunch(to: number, back: number?)
	local cam = workspace.CurrentCamera
	TweenService:Create(cam, TweenInfo.new(0.08), { FieldOfView = to }):Play()
	task.delay(0.12, function()
		TweenService:Create(cam, TweenInfo.new(back or 0.5, Enum.EasingStyle.Quad), { FieldOfView = BASE_FOV }):Play()
	end)
end

local function confetti(pos: Vector3)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.Position = pos
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
		ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 230, 60)),
		ColorSequenceKeypoint.new(0.66, Color3.fromRGB(80, 200, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 255, 120)),
	})
	e.Size = NumberSequence.new(0.6)
	e.Speed = NumberRange.new(25, 45)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Lifetime = NumberRange.new(1.5, 2.5)
	e.Acceleration = Vector3.new(0, -30, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-200, 200)
	e.Rate = 0
	e.Parent = p
	e:Emit(120)
	Debris:AddItem(p, 3)
end

-- Confetti burst above the local character (scout reveals, academy players).
function Effects.celebrate()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		confetti(root.Position + Vector3.new(0, 6, 0))
	end
end

function Effects.onFx(msg: any)
	if type(msg) ~= "table" then
		return
	end
	local kind = msg.kind
	if kind == "Confetti" then
		Effects.celebrate()
	elseif kind == "Goal" then
		local mine = msg.team == player:GetAttribute("MatchTeam")
		UI.bigText(if mine then "GOOOAL!" else "They scored...", if mine then Color3.fromRGB(255, 230, 60) else Color3.fromRGB(255, 120, 120), 2.5)
		if typeof(msg.pos) == "Vector3" then
			confetti(msg.pos + Vector3.new(0, 4, 0))
		end
		if mine then
			Effects.shake(0.6)
		end
	elseif kind == "Save" then
		UI.bigText("SAVED!", Color3.fromRGB(150, 220, 255), 1.2)
		Effects.shake(0.25)
	elseif kind == "FireShot" then
		Effects.shake(0.8)
		Effects.fovPunch(92, 0.7)
	elseif kind == "Tackled" then
		UI.bigText("TACKLED!", Color3.fromRGB(255, 120, 120), 1)
		Effects.shake(0.5)
	elseif kind == "TackleWin" then
		Effects.shake(0.3)
	elseif kind == "Dodge" then
		UI.bigText("DODGED!", Color3.fromRGB(180, 255, 180), 0.8)
	elseif kind == "Countdown" then
		local n = tonumber(msg.seconds) or 3
		-- face the goal we attack (+X) so "W" runs toward it
		task.delay(0.15, function()
			local char = game:GetService("Players").LocalPlayer.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local cam = workspace.CurrentCamera
			if root and cam then
				local p = root.Position
				cam.CFrame = CFrame.lookAt(p + Vector3.new(-16, 9, 0), p + Vector3.new(12, 0, 0))
			end
		end)
		task.spawn(function()
			for i = n, 1, -1 do
				UI.bigText(tostring(i), Color3.new(1, 1, 1), 0.9)
				task.wait(1)
			end
			UI.bigText("GO!", Color3.fromRGB(120, 255, 120), 0.8)
		end)
	end
end

function Effects.init()
	RunService:BindToRenderStep("FP_Shake", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if shake <= 0.001 then
			return
		end
		local cam = workspace.CurrentCamera
		local r = Random.new()
		local mag = shake * 0.6
		cam.CFrame = cam.CFrame * CFrame.Angles(r:NextNumber(-1, 1) * mag * 0.03, r:NextNumber(-1, 1) * mag * 0.03, 0) + Vector3.new(r:NextNumber(-1, 1), r:NextNumber(-1, 1), 0) * mag * 0.4
		shake = math.max(0, shake - dt * 2.2)
	end)
end

return Effects
