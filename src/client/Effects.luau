--!strict
-- Camera shake, FOV punch, confetti and big text for match events.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local UI = require(script.Parent.UI)
local Audio = require(script.Parent.Audio)
local Config = require(ReplicatedStorage.Shared.Config)
local Pose = require(ReplicatedStorage.Shared.Pose)

local player = Players.LocalPlayer
local Effects = {}

-- Goal celebration picked in the Play window: "KneeSlide", "Airplane" or "None".
Effects.celebration = "KneeSlide"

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

-- A short-lived neon part (beams, rings, flashes).
local function flash(size: Vector3, cf: CFrame, color: Color3, life: number, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	if shape then
		p.Shape = shape
	end
	p.Transparency = 0.2
	p.Parent = workspace
	TweenService:Create(p, TweenInfo.new(life), { Transparency = 1, Size = size * 1.4 }):Play()
	Debris:AddItem(p, life + 0.1)
end

local function beam(from: Vector3, to: Vector3, color: Color3, width: number, life: number)
	local d = (to - from).Magnitude
	if d < 0.1 then
		return
	end
	flash(Vector3.new(width, width, d), CFrame.lookAt((from + to) / 2, to), color, life)
end

local function burst(pos: Vector3, color: Color3, count: number)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.Position = pos
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.8
	e.Size = NumberSequence.new(0.8, 0)
	e.Speed = NumberRange.new(12, 24)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = NumberRange.new(0.4, 0.8)
	e.Rate = 0
	e.Parent = p
	e:Emit(count)
	Debris:AddItem(p, 1.5)
end

-- The net bulges where the ball went in, then swings back.
local function netRipple(pos: Vector3)
	local world = workspace:FindFirstChild("World")
	local goal = world and world:FindFirstChild(if pos.X > 0 then "GoalEast" else "GoalWest", true)
	if not goal then
		return
	end
	local out = if pos.X > 0 then 1 else -1
	for _, p in goal:GetChildren() do
		if p:IsA("BasePart") and p.Name == "NetString" then
			local rest = p:GetAttribute("Rest") :: CFrame?
			if not rest then
				rest = p.CFrame
				p:SetAttribute("Rest", rest)
			end
			local home = rest :: CFrame
			-- upright strings only care about how far to the side the ball is
			local dy = if p.Size.Y > 1 then 0 else home.Position.Y - pos.Y
			local dist = Vector2.new(home.Position.Z - pos.Z, dy).Magnitude
			local push = 2.4 * math.max(0, 1 - dist / 9)
			if push > 0.05 then
				p.CFrame = home + Vector3.new(out * push, 0, 0)
				TweenService:Create(p, TweenInfo.new(1.3, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { CFrame = home }):Play()
			end
		end
	end
end

-- Point the camera at the goal we attack (+X for team 1, -X for team 2) so "W" runs toward it.
local function faceGoal()
	local dir = if player:GetAttribute("MatchTeam") == 2 then -1 else 1
	task.delay(0.15, function()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local cam = workspace.CurrentCamera
		if root and cam then
			local p = root.Position
			cam.CFrame = CFrame.lookAt(p + Vector3.new(-16 * dir, 9, 0), p + Vector3.new(12 * dir, 0, 0))
		end
	end)
end

-- Pranks bought by a player. Can be switched off in the Robux window. The flash is one soft fade, never
-- a flicker, and it is left out while you play a match so nobody can pay to spoil your shot.
Effects.pranks = true
local PRANKS: { [string]: { text: string, color: Color3 } } = {
	PrankFart = { text = "💨 {name} FARTED!", color = Color3.fromRGB(170, 220, 90) },
	PrankFlash = { text = "⚡ {name}!", color = Color3.fromRGB(255, 240, 130) },
	PrankHorn = { text = "📯 {name}!", color = Color3.fromRGB(255, 180, 70) },
	SoundVuvuzela = { text = "📯 {name}!", color = Color3.fromRGB(255, 215, 80) },
	SoundTrombone = { text = "😂 {name}!", color = Color3.fromRGB(190, 170, 255) },
	SoundDrumRoll = { text = "🎲 {name}!", color = Color3.fromRGB(255, 160, 120) },
	SoundSamba = { text = "🎉 {name}!", color = Color3.fromRGB(120, 235, 130) },
	SoundSiren = { text = "⚽ {name}!", color = Color3.fromRGB(255, 110, 110) },
	SoundBoing = { text = "😂 {name}!", color = Color3.fromRGB(130, 215, 255) },
}
local function prank(msg: any)
	local def = PRANKS[msg.id]
	if not Effects.pranks or not def or type(msg.name) ~= "string" then
		return
	end
	local text = string.gsub(def.text, "{name}", function()
		return msg.name
	end)
	local inMatch = player:GetAttribute("InMatch") == true
	Audio.sfx(msg.id, if inMatch then 0.35 else 0.7)
	if inMatch then
		UI.toast(text, "info")
		return
	end
	UI.bigText(text, def.color, 2)
	if msg.id == "PrankFlash" then
		local gui = Instance.new("ScreenGui")
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 50
		gui.ResetOnSpawn = false
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.BackgroundTransparency = 0.3
		f.BorderSizePixel = 0
		f.Active = false
		f.Parent = gui
		gui.Parent = player:WaitForChild("PlayerGui")
		TweenService:Create(f, TweenInfo.new(1.1), { BackgroundTransparency = 1 }):Play()
		Debris:AddItem(gui, 1.3)
	elseif msg.id == "PrankFart" then
		-- a green cloud behind whoever bought it
		local who = Players:GetPlayerByUserId(msg.userId)
		local root = who and who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local at = Instance.new("Attachment")
			at.Position = Vector3.new(0, -0.6, 1)
			at.Parent = root
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(Color3.fromRGB(140, 190, 60))
			e.Size = NumberSequence.new(1.5, 6)
			e.Transparency = NumberSequence.new(0.35, 1)
			e.Lifetime = NumberRange.new(1.5, 2.5)
			e.Speed = NumberRange.new(3, 7)
			e.SpreadAngle = Vector2.new(60, 60)
			e.Rate = 0
			e.Parent = at
			e:Emit(35)
			Debris:AddItem(at, 3)
		end
	elseif msg.id == "PrankHorn" or msg.id == "SoundSiren" then
		Effects.shake(0.4)
	end
end

local function onFxImpl(msg: any)
	if type(msg) ~= "table" then
		return
	end
	local kind = msg.kind
	if kind == "Prank" then
		prank(msg)
	elseif kind == "Confetti" then
		Effects.celebrate()
	elseif kind == "Goal" then
		local mine = msg.team == player:GetAttribute("MatchTeam")
		UI.bigText(if mine then "GOOOAL!" else "They scored...", if mine then Color3.fromRGB(255, 230, 60) else Color3.fromRGB(255, 120, 120), 2.5)
		if typeof(msg.pos) == "Vector3" then
			confetti(msg.pos + Vector3.new(0, 4, 0))
			netRipple(msg.pos)
		end
		if type(msg.scorer) == "string" then
			UI.toast(`⚽ {msg.scorer}`, "info")
		end
		if mine then
			Effects.shake(0.6)
		end
		Audio.sfx("Cheer", 0.75)
		Effects.crowdCheer(msg.team)
	elseif kind == "Celebrate" then
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and Effects.celebration ~= "None" then
			Pose.play(char, Effects.celebration)
			if Effects.celebration == "KneeSlide" then
				local look = root.CFrame.LookVector
				root.AssemblyLinearVelocity = Vector3.new(look.X, 0, look.Z) * 38
			end
		end
	elseif kind == "Card" then
		UI.bigText(if msg.red then "🟥 RED CARD!" else "🟨 YELLOW CARD!", if msg.red then Color3.fromRGB(255, 90, 90) else Color3.fromRGB(255, 225, 70), 1.6)
		if type(msg.name) == "string" then
			UI.toast(if msg.red then `{msg.name}: {Config.Match.RedCardStun} seconds out!` else `{msg.name}: tackle from behind!`, "info")
		end
		Audio.sfx("Whistle")
	elseif kind == "WalkOut" then
		Effects.crowdColors(msg.homeColor, msg.awayColor)
		UI.bigText(`{msg.home} vs {msg.away}`, Color3.fromRGB(255, 230, 90), 2.2)
		faceGoal()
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
	elseif kind == "SlideFx" then
		-- slide tackle: a grass streak along the ground and a dust puff where the ball was won
		if typeof(msg.from) == "Vector3" and typeof(msg.to) == "Vector3" then
			local from, to = msg.from :: Vector3, msg.to :: Vector3
			local y = Vector3.new(0, -2.6, 0)
			beam(from + y, to + y, Color3.fromRGB(120, 200, 90), 1.6, 0.5)
			burst(to + y, Color3.fromRGB(200, 180, 140), 25)
		end
	elseif kind == "SpinFx" then
		-- dribble: a quick spinning ring around the player
		if typeof(msg.pos) == "Vector3" then
			local pos = msg.pos :: Vector3
			local ring = Instance.new("Part")
			ring.Shape = Enum.PartType.Cylinder
			ring.Anchored = true
			ring.CanCollide = false
			ring.CanQuery = false
			ring.CastShadow = false
			ring.Material = Enum.Material.Neon
			ring.Color = Color3.fromRGB(180, 255, 200)
			ring.Transparency = 0.4
			ring.Size = Vector3.new(0.2, 3, 3)
			ring.CFrame = CFrame.new(pos - Vector3.new(0, 2.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
			ring.Parent = workspace
			TweenService:Create(ring, TweenInfo.new(0.45), { Size = Vector3.new(0.2, 9, 9), Transparency = 1, CFrame = ring.CFrame * CFrame.Angles(math.rad(180), 0, 0) }):Play()
			task.delay(0.5, function()
				ring:Destroy()
			end)
			burst(pos - Vector3.new(0, 2, 0), Color3.fromRGB(230, 255, 230), 12)
		end
	elseif kind == "Dodge" then
		UI.bigText("DODGED!", Color3.fromRGB(180, 255, 180), 0.8)
	elseif kind == "Dash" then
		if typeof(msg.from) == "Vector3" and typeof(msg.to) == "Vector3" then
			-- zig-zag lightning
			local from, to = msg.from :: Vector3, msg.to :: Vector3
			local last = from
			for i = 1, 4 do
				local p = from:Lerp(to, i / 4) + (if i < 4 then Vector3.new(0, math.random() * 2 - 1, math.random() * 3 - 1.5) else Vector3.zero)
				beam(last, p, Color3.fromRGB(120, 200, 255), 0.5, 0.35)
				last = p
			end
			burst(to, Color3.fromRGB(150, 220, 255), 30)
		end
	elseif kind == "Ice" then
		if typeof(msg.pos) == "Vector3" then
			flash(Vector3.new(1, 12, 12), CFrame.new(msg.pos - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(170, 230, 255), 0.8, Enum.PartType.Cylinder)
			burst(msg.pos, Color3.fromRGB(200, 240, 255), 40)
		end
		Effects.shake(0.3)
	elseif kind == "Magnet" then
		if typeof(msg.from) == "Vector3" and typeof(msg.to) == "Vector3" then
			beam(msg.from, msg.to, Color3.fromRGB(255, 80, 120), 0.4, 0.4)
			burst(msg.to, Color3.fromRGB(255, 120, 160), 20)
		end
	elseif kind == "Curve" then
		local b = workspace:FindFirstChild("Ball")
		local tr = b and b:FindFirstChildOfClass("Trail")
		if tr then
			tr.Color = ColorSequence.new(Color3.fromRGB(190, 110, 255))
			task.delay(1.6, function()
				tr.Color = ColorSequence.new(Color3.new(1, 1, 1))
			end)
		end
		Effects.fovPunch(84, 0.5)
	elseif kind == "Tornado" then
		local m = msg.model
		if typeof(m) == "Instance" and m:IsA("Model") then
			local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local dur = tonumber(msg.duration) or 1.5
				local t0 = os.clock()
				local conn
				conn = RunService.RenderStepped:Connect(function()
					local t = os.clock() - t0
					if t > dur or not root.Parent then
						conn:Disconnect()
						return
					end
					local base = root.Position - Vector3.new(0, 2.5, 0)
					for i = 0, 2 do
						local a = t * 14 + i * 2.1
						local r = 2 + i * 0.6
						flash(Vector3.new(0.4, 0.4, 0.4), CFrame.new(base + Vector3.new(math.cos(a) * r, i * 1.6, math.sin(a) * r)), Color3.fromRGB(200, 230, 255), 0.25, Enum.PartType.Ball)
					end
				end)
			end
		end
	elseif kind == "Burst" then
		-- a streak behind the runner
		local m = msg.model
		local root = if typeof(m) == "Instance" then m:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if root then
			local top = Instance.new("Attachment")
			top.Position = Vector3.new(0, 1.6, 0.6)
			top.Parent = root
			local low = Instance.new("Attachment")
			low.Position = Vector3.new(0, -2, 0.6)
			low.Parent = root
			local tr = Instance.new("Trail")
			tr.Attachment0 = top
			tr.Attachment1 = low
			tr.Lifetime = 0.35
			tr.LightEmission = 0.6
			tr.Color = ColorSequence.new(Color3.fromRGB(120, 220, 255), Color3.new(1, 1, 1))
			tr.Transparency = NumberSequence.new(0.35, 1)
			tr.Parent = root
			local dur = tonumber(msg.duration) or 3
			task.delay(dur, function()
				tr.Enabled = false
			end)
			for _, inst in { top, low, tr } :: { Instance } do
				Debris:AddItem(inst, dur + 0.5)
			end
		end
	elseif kind == "Giant" then
		local mine = msg.team == player:GetAttribute("MatchTeam")
		UI.bigText(if mine then "GIANT KEEPER!" else "Their keeper is GIANT!", Color3.fromRGB(120, 255, 160), 1.2)
		Effects.shake(0.4)
	elseif kind == "Countdown" then
		local n = tonumber(msg.seconds) or 3
		faceGoal()
		task.spawn(function()
			for i = n, 1, -1 do
				UI.bigText(tostring(i), Color3.new(1, 1, 1), 0.9)
				task.wait(1)
			end
			UI.bigText("GO!", Color3.fromRGB(120, 255, 120), 0.8)
		end)
	end
end

function Effects.onFx(msg: any)
	local ok, err = pcall(onFxImpl, msg)
	if not ok then
		warn("[Fx]", err)
	end
end

-- The crowd (built by the server in the arena) bobs a little and jumps when there's a goal.
local function crowdFans(): { Model }
	local world = workspace:FindFirstChild("World")
	local crowd = world and world:FindFirstChild("Crowd", true)
	return if crowd then crowd:GetChildren() :: any else {}
end

local function hop(fan: Model, height: number, time: number)
	local base = fan:GetAttribute("BaseY") :: number?
	local pivot = fan:GetPivot()
	if not base then
		base = pivot.Y
		fan:SetAttribute("BaseY", base)
	end
	local up = pivot - Vector3.new(0, pivot.Y - (base :: number) - height, 0)
	local down = pivot - Vector3.new(0, pivot.Y - (base :: number), 0)
	fan:PivotTo(up)
	task.delay(time, function()
		if fan.Parent then
			fan:PivotTo(down)
		end
	end)
end

-- Home fans sit on the left half (x < 0), away fans on the right.
local function side(fan: Model): number
	return if fan:GetPivot().Position.X < 0 then 1 else 2
end

-- Most fans wear their team's shirt; a few come in their own clothes. Only on this screen.
function Effects.crowdColors(home: any, away: any)
	if typeof(home) ~= "Color3" or typeof(away) ~= "Color3" then
		return
	end
	for i, f in crowdFans() do
		local body = f.PrimaryPart
		if not body or i % 6 == 0 then
			continue
		end
		local old = body.Color
		local new = if side(f) == 1 then home else away
		for _, p in f:GetChildren() do
			if p:IsA("BasePart") and p.Color == old then -- shirt and raised arms
				p.Color = new
			end
		end
		if i % 200 == 0 then
			task.wait() -- spread the work over a few frames
		end
	end
end

-- After a goal only the fans of the team that scored jump.
function Effects.crowdCheer(team: any)
	local fans = {}
	for _, f in crowdFans() do
		if team ~= 1 and team ~= 2 or side(f) == team then
			table.insert(fans, f)
		end
	end
	for round = 0, 3 do
		task.delay(round * 0.45, function()
			for _, f in fans do
				if math.random() < 0.8 then
					hop(f, 0.6 + math.random() * 0.6, 0.22)
				end
			end
		end)
	end
end

function Effects.init()
	task.spawn(function()
		while true do
			task.wait(0.4)
			local fans = crowdFans()
			if #fans > 0 then
				for _ = 1, 8 do
					hop(fans[math.random(#fans)], 0.35, 0.18)
				end
			end
		end
	end)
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
