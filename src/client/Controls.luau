--!strict
-- Player controls for PC, controller and mobile (on-screen buttons via ContextActionService),
-- plus client-side dribbling: while we own the ball we move it ourselves so it never lags.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Pose = require(ReplicatedStorage.Shared.Pose)
local UI = require(script.Parent.UI)
local Effects = require(script.Parent.Effects)
local Audio = require(script.Parent.Audio)
local Device = require(script.Parent.Device)
local TouchPad = require(script.Parent.TouchPad)

local player = Players.LocalPlayer
local A = Config.Arena
local M = Config.Match

local function equipped(): Config.PowerDef
	local id = player:GetAttribute("Equipped")
	return Config.Powers[if type(id) == "string" then id else "FireShot"] or Config.Powers.FireShot
end

local KickR = Net.event("Kick")
local ClaimR = Net.event("Claim")
local TackleR = Net.event("Tackle")
local DribbleR = Net.event("Dribble")
local PowerR = Net.event("Power")

local Controls = {}

local stamina = 1
local sprintHeld = false
local charging = false
local chargeStart = 0
local claimAt = 0
local tackleReadyAt = 0
local dribbleReadyAt = 0
local spin = 0
local matchBound = false
local touch = Device.isTouch() -- phones and tablets use our own buttons (TouchPad)

local function charParts(): (Humanoid?, BasePart?)
	local c = player.Character
	if not c then
		return nil, nil
	end
	return c:FindFirstChildOfClass("Humanoid"), c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function getBall(): BasePart?
	return workspace:FindFirstChild("Ball") :: BasePart?
end

local function myId(): string
	return "P" .. player.UserId
end

local function owning(b: BasePart?): boolean
	return b ~= nil and b:GetAttribute("Owner") == myId()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unitFlat(v: Vector3): Vector3
	local f = flat(v)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(1, 0, 0)
end

local function stunned(): boolean
	local c = player.Character
	local t = c and c:GetAttribute("StunUntil")
	return type(t) == "number" and workspace:GetServerTimeNow() < t
end

local function kickVelocity(pw: number): Vector3
	local _, root = charParts()
	local cam = workspace.CurrentCamera
	local d = unitFlat(cam.CFrame.LookVector)
	if root then
		local team = player:GetAttribute("MatchTeam")
		local gx = if team == 2 then -A.HalfLength else A.HalfLength
		local toGoal = unitFlat(Vector3.new(gx, 0, 0) - root.Position)
		-- gentle auto-aim when roughly facing the goal
		if math.acos(math.clamp(d:Dot(toGoal), -1, 1)) < 0.6 then
			d = d:Lerp(toGoal, 0.5).Unit
		end
	end
	return d * (45 + pw * 75) + Vector3.new(0, 4 + pw * 24, 0)
end

local function ballNear(b: BasePart, range: number): boolean
	local _, root = charParts()
	return root ~= nil and (b.Position - root.Position).Magnitude <= range
end

local function doKick(pw: number)
	local b = getBall()
	if not b or stunned() then
		return
	end
	local vel = kickVelocity(pw)
	if owning(b) then
		b.AssemblyLinearVelocity = vel
		KickR:FireServer(vel, b.Position)
		claimAt = os.clock() + 0.4
		Audio.sfx("Kick", 0.3 + pw * 0.3)
	elseif b:GetAttribute("Owner") == "" and ballNear(b, 6) then
		KickR:FireServer(vel, nil)
		claimAt = os.clock() + 0.4
		Audio.sfx("Kick", 0.3 + pw * 0.3)
	end
end

local function lunge(speed: number)
	local hum, root = charParts()
	if not hum or not root then
		return
	end
	local dir = if hum.MoveDirection.Magnitude > 0.1 then hum.MoveDirection else root.CFrame.LookVector
	root.AssemblyLinearVelocity = unitFlat(dir) * speed + Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
end

local function doPower()
	local b = getBall()
	if not b or stunned() then
		return
	end
	local readyAt = player:GetAttribute("PowerReadyAt")
	if type(readyAt) == "number" and workspace:GetServerTimeNow() < readyAt then
		return
	end
	local def = equipped()
	if not def.needsBall then
		if def.id == "IceTackle" then
			lunge(46)
			Pose.play(player.Character, "Tackle")
		elseif def.id == "SpeedBurst" then
			Effects.fovPunch(82, 0.8)
		elseif def.id == "TornadoDribble" then
			Effects.fovPunch(80, 0.6)
			Pose.play(player.Character, "Tornado")
		end
		PowerR:FireServer()
		return
	end
	local vel = kickVelocity(1) * (def.speedMul or 1.2)
	local maxSpeed = def.maxSpeed or 150
	if vel.Magnitude > maxSpeed then
		vel = vel.Unit * maxSpeed
	end
	if owning(b) then
		b.AssemblyLinearVelocity = vel
		PowerR:FireServer(vel, b.Position)
		claimAt = os.clock() + 0.5
		Audio.sfx("Kick", 0.6)
	elseif b:GetAttribute("Owner") == "" and ballNear(b, 6) then
		PowerR:FireServer(vel, nil)
		claimAt = os.clock() + 0.5
		Audio.sfx("Kick", 0.6)
	end
end

-- Pass: kick toward the teammate closest to where we're looking.
local function teammates(): { BasePart }
	local out = {}
	local team = player:GetAttribute("MatchTeam")
	for _, p in Players:GetPlayers() do
		if p ~= player and p:GetAttribute("MatchTeam") == team and p.Character then
			local r = p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r then
				table.insert(out, r)
			end
		end
	end
	local folder = workspace:FindFirstChild("MatchActors")
	if folder then
		for _, m in folder:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Team") == team then
				local r = m:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r then
					table.insert(out, r)
				end
			end
		end
	end
	return out
end

local function doPass()
	local b = getBall()
	local _, root = charParts()
	if not b or not root or stunned() or not owning(b) then
		return
	end
	local look = unitFlat(workspace.CurrentCamera.CFrame.LookVector)
	local best, bestScore = nil, -math.huge
	for _, r in teammates() do
		local to = flat(r.Position - root.Position)
		local dist = to.Magnitude
		if dist > 3 and dist < 70 then
			local score = look:Dot(to.Unit) * 2 - dist / 40
			if score > bestScore then
				best, bestScore = r, score
			end
		end
	end
	if not best then
		return
	end
	local target = best.Position + flat(best.AssemblyLinearVelocity) * 0.35
	local dist = flat(target - root.Position).Magnitude
	local vel = unitFlat(target - root.Position) * math.clamp(dist * 1.5 + 22, 35, 85) + Vector3.new(0, 3, 0)
	b.AssemblyLinearVelocity = vel
	KickR:FireServer(vel, b.Position)
	claimAt = os.clock() + 0.4
	Audio.sfx("Kick", 0.35)
end

---------------------------------------------------------------- actions
local function onPass(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		doPass()
	end
	return Enum.ContextActionResult.Sink
end

local function onSprint(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	sprintHeld = state == Enum.UserInputState.Begin
	return Enum.ContextActionResult.Pass
end

local function onKick(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		charging = true
		chargeStart = os.clock()
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		if charging then
			charging = false
			UI.setCharge(nil)
			doKick(math.clamp((os.clock() - chargeStart) / 0.9, 0, 1))
		end
	end
	return Enum.ContextActionResult.Sink
end

local function onTackle(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin and os.clock() > tackleReadyAt and not stunned() then
		tackleReadyAt = os.clock() + M.TackleCooldown
		lunge(42)
		Pose.play(player.Character, "Tackle")
		TackleR:FireServer()
	end
	return Enum.ContextActionResult.Sink
end

local function onDribble(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin and os.clock() > dribbleReadyAt and not stunned() then
		dribbleReadyAt = os.clock() + M.DribbleCooldown
		lunge(48)
		Effects.fovPunch(78, 0.4)
		Pose.play(player.Character, "Dribble")
		DribbleR:FireServer()
	end
	return Enum.ContextActionResult.Sink
end

local function onPower(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		doPower()
	end
	return Enum.ContextActionResult.Sink
end

local function bindMatch(on: boolean)
	if on == matchBound then
		return
	end
	matchBound = on
	for _, n in { "KICK", "PASS", "TACKLE", "DRIBBLE", "POWER" } do
		TouchPad.show(n, on)
	end
	TouchPad.setText("POWER", equipped().icon)
	if on then
		ContextActionService:BindAction("FP_Kick", onKick, not touch, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
		ContextActionService:BindAction("FP_Tackle", onTackle, not touch, Enum.KeyCode.E, Enum.KeyCode.ButtonB)
		ContextActionService:BindAction("FP_Dribble", onDribble, not touch, Enum.KeyCode.Q, Enum.KeyCode.ButtonX)
		ContextActionService:BindAction("FP_Power", onPower, not touch, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
		ContextActionService:BindAction("FP_Pass", onPass, not touch, Enum.KeyCode.R, Enum.KeyCode.ButtonL1)
		ContextActionService:SetTitle("FP_Pass", "PASS")
		ContextActionService:SetPosition("FP_Pass", UDim2.new(0.5, 0, -0.1, 0))
		ContextActionService:SetTitle("FP_Kick", "KICK")
		ContextActionService:SetTitle("FP_Tackle", "TACKLE")
		ContextActionService:SetTitle("FP_Dribble", "DRIBBLE")
		ContextActionService:SetTitle("FP_Power", equipped().icon)
		ContextActionService:SetPosition("FP_Kick", UDim2.new(0.05, 0, 0.05, 0))
		ContextActionService:SetPosition("FP_Tackle", UDim2.new(-0.45, 0, 0.35, 0))
		ContextActionService:SetPosition("FP_Dribble", UDim2.new(-0.45, 0, -0.1, 0))
		ContextActionService:SetPosition("FP_Power", UDim2.new(0.05, 0, -0.45, 0))
	else
		for _, n in { "FP_Kick", "FP_Tackle", "FP_Dribble", "FP_Power", "FP_Pass" } do
			ContextActionService:UnbindAction(n)
		end
		charging = false
		UI.setCharge(nil)
	end
end

local function setSprint(on: boolean)
	sprintHeld = on
	TouchPad.setOn("SPRINT", on)
end

---------------------------------------------------------------- per frame
local function step(dt: number)
	local hum, root = charParts()
	if not hum or not root then
		return
	end
	local inMatch = player:GetAttribute("InMatch") == true
	local frozen = player:GetAttribute("MatchFrozen") == true

	-- movement + stamina
	local moving = hum.MoveDirection.Magnitude > 0.1
	local sprinting = sprintHeld and moving and stamina > 0.02
	if sprinting then
		local saver = player:GetAttribute("TrainStamina")
		local keep = if inMatch and type(saver) == "number" then 1 - math.clamp(saver, 0, 70) / 100 else 1
		stamina -= M.StaminaDrain * dt * keep
		if touch and stamina <= 0.02 then
			setSprint(false) -- the switch turns itself off when you run out
		end
	else
		stamina = math.min(1, stamina + M.StaminaRegen * dt)
	end
	UI.setStamina(stamina)
	local speed = if frozen or stunned() then 0 elseif sprinting then M.SprintSpeed else M.WalkSpeed
	if inMatch then
		-- boots make you faster in matches
		local bs = player:GetAttribute("BootSpeed")
		local ts = player:GetAttribute("TrainSpeed")
		local bonus = (if type(bs) == "number" then bs else 0) + (if type(ts) == "number" then ts else 0)
		speed *= 1 + math.clamp(bonus, 0, 50) / 100
	end
	local c = player.Character
	local tNow = workspace:GetServerTimeNow()
	local slowT, boostT = c and c:GetAttribute("SlowUntil"), c and c:GetAttribute("BoostUntil")
	if type(slowT) == "number" and tNow < slowT then
		speed *= 0.55
	elseif type(boostT) == "number" and tNow < boostT then
		speed *= 1.3
	end
	if hum.WalkSpeed ~= speed then
		hum.WalkSpeed = speed
	end

	if not inMatch then
		return
	end

	-- dribbling: ball glued in front of our feet
	local b = getBall()
	if b then
		if owning(b) and not b.Anchored then
			local look = if moving then unitFlat(hum.MoveDirection) else unitFlat(root.CFrame.LookVector)
			local vel = flat(root.AssemblyLinearVelocity)
			spin += dt * vel.Magnitude / A.BallRadius
			local axis = look:Cross(Vector3.yAxis)
			local rot = if axis.Magnitude > 0.01 then CFrame.fromAxisAngle(axis.Unit, -spin) else CFrame.identity
			local pos = flat(root.Position) + look * 2.6 + Vector3.new(0, A.GroundY + A.BallRadius, 0)
			b.CFrame = CFrame.new(pos) * rot
			b.AssemblyLinearVelocity = vel
			b.AssemblyAngularVelocity = Vector3.zero
		elseif b:GetAttribute("Owner") == "" and os.clock() > claimAt and not stunned() then
			local d = (flat(b.Position) - flat(root.Position)).Magnitude
			if d < 4 and b.Position.Y < A.GroundY + 4 then
				claimAt = os.clock() + 0.25
				ClaimR:FireServer()
			end
		end
	end

	-- charge bar
	if charging then
		UI.setCharge(math.clamp((os.clock() - chargeStart) / 0.9, 0, 1))
	end

	-- power cooldown text
	local readyAt = player:GetAttribute("PowerReadyAt")
	local left = if type(readyAt) == "number" then readyAt - workspace:GetServerTimeNow() else 0
	local def = equipped()
	if left > 0 then
		UI.setPower(`{def.icon} {def.name}  {math.ceil(left)}s`, false)
	else
		UI.setPower(`{if touch then "" else "[F] "}{def.icon} {def.name} READY`, true)
	end
end

function Controls.init()
	if touch then
		TouchPad.init({
			KICK = onKick,
			PASS = onPass,
			TACKLE = onTackle,
			DRIBBLE = onDribble,
			POWER = onPower,
			SPRINT = function(_, state)
				if state == Enum.UserInputState.Begin then
					setSprint(not sprintHeld)
				end
			end,
		})
		TouchPad.show("SPRINT", true)
	end
	ContextActionService:BindAction("FP_Sprint", onSprint, not touch, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	ContextActionService:SetTitle("FP_Sprint", "SPRINT")
	ContextActionService:SetPosition("FP_Sprint", UDim2.new(-0.45, 0, 0.6, 0))
	bindMatch(player:GetAttribute("InMatch") == true)
	player:GetAttributeChangedSignal("InMatch"):Connect(function()
		bindMatch(player:GetAttribute("InMatch") == true)
	end)
	RunService.RenderStepped:Connect(step)
end

return Controls
