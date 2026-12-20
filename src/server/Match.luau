--!strict
-- 1v1 match vs a CPU rival club in the central arena.
-- Server is authoritative for the ball, score and rewards. While a player has
-- the ball, the ball's network owner is that player so dribbling feels lag-free;
-- every kick/claim/tackle is validated here.

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(script.Parent.Data)
local RateLimit = require(script.Parent.RateLimit)

local A = Config.Arena
local M = Config.Match

local NotifyR = Net.event("Notify")
local MatchStateR = Net.event("MatchState")
local FxR = Net.event("Fx")

local Match = {}

-- Set by init.
Match.getIncome = function(_p: Player): number
	return 0
end
Match.teleportHome = function(_p: Player) end

type Agent = {
	id: string,
	kind: "player" | "cpu",
	player: Player?,
	model: Model,
	hum: Humanoid,
	root: BasePart,
	team: number, -- 1 attacks +X, 2 attacks -X
	stunUntil: number,
	kickReadyAt: number,
	tackleReadyAt: number,
	dribbleReadyAt: number,
	immuneUntil: number,
	powerReadyAt: number,
	aiThinkAt: number,
	aiWeave: number,
}

type Keeper = {
	team: number, -- the team this keeper plays for (defends its own goal)
	model: Model,
	root: BasePart,
	z: number,
	targetZ: number,
	mode: string?, -- "save" | "wrong" | nil
	shotSeen: number,
	diveTilt: number,
	holdUntil: number,
	saveChance: number,
}

type State = {
	phase: "countdown" | "play" | "goal" | "ended",
	phaseEnd: number,
	timeLeft: number,
	score: { number },
	home: Agent,
	away: Agent,
	keepers: { Keeper },
	club: { name: string, primary: Color3, secondary: Color3 },
	difficulty: string,
	owner: Agent?,
	ownerFarFor: number,
	lastKicker: Agent?,
	lastKickAt: number,
	shotId: number,
	fireShotId: number,
	cpuWakeAt: number,
	folder: Folder,
}

local state: State? = nil
local ball: BasePart
local ballFire: Fire
local ballTrail: Trail
local queue: { Player } = {}

local function now(): number
	return os.clock()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unitFlat(v: Vector3): Vector3
	local f = flat(v)
	if f.Magnitude < 1e-3 then
		return Vector3.new(1, 0, 0)
	end
	return f.Unit
end

local function center(): Vector3
	return Vector3.new(0, A.GroundY + A.BallRadius + 0.2, 0)
end

---------------------------------------------------------------- ball
local function makeBall()
	local b = Instance.new("Part")
	b.Name = "Ball"
	b.Shape = Enum.PartType.Ball
	b.Size = Vector3.one * A.BallRadius * 2
	b.Color = Color3.new(1, 1, 1)
	b.Material = Enum.Material.SmoothPlastic
	b.CustomPhysicalProperties = PhysicalProperties.new(0.35, 0.5, 0.55, 1, 1)
	b.Anchored = true
	b.CanCollide = true
	b.CollisionGroup = "FPBall"
	b.CFrame = CFrame.new(center())
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.5, 0)
	a0.Parent = b
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.5, 0)
	a1.Parent = b
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Lifetime = 0.25
	tr.Transparency = NumberSequence.new(0.4, 1)
	tr.Color = ColorSequence.new(Color3.new(1, 1, 1))
	tr.Enabled = false
	tr.Parent = b
	local fire = Instance.new("Fire")
	fire.Size = 5
	fire.Heat = 12
	fire.Color = Color3.fromRGB(255, 120, 20)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 60)
	fire.Enabled = false
	fire.Parent = b
	b:SetAttribute("Owner", "")
	b.Parent = workspace
	ball = b
	ballFire = fire
	ballTrail = tr
end

local function setOwner(s: State, a: Agent?)
	s.owner = a
	s.ownerFarFor = 0
	ball:SetAttribute("Owner", if a then a.id else "")
	if ball.Anchored then
		return
	end
	if a and a.player then
		pcall(function()
			ball:SetNetworkOwner(a.player)
		end)
	else
		pcall(function()
			ball:SetNetworkOwner(nil)
		end)
	end
end

local function resetBall(s: State)
	setOwner(s, nil)
	ball.Anchored = true
	ball.CFrame = CFrame.new(center())
	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero
	ballFire.Enabled = false
end

local function releaseBall()
	ball.Anchored = false
	pcall(function()
		ball:SetNetworkOwner(nil)
	end)
end

local function applyKick(s: State, a: Agent, vel: Vector3, pos: Vector3?)
	pcall(function()
		ball:SetNetworkOwner(nil)
	end)
	if pos and (pos - a.root.Position).Magnitude < 8 then
		ball.CFrame = CFrame.new(pos)
	end
	ball.AssemblyLinearVelocity = vel
	setOwner(s, nil)
	s.lastKicker = a
	s.lastKickAt = now()
	s.shotId += 1
	a.kickReadyAt = now() + M.KickCooldown
	ballTrail.Enabled = true
	task.delay(1.2, function()
		ballTrail.Enabled = false
	end)
end

---------------------------------------------------------------- rigs
-- Rig template: fetched once at startup (with timeout); a hand-built R6 rig is the fallback,
-- so a slow avatar service can never block a match from starting.
local rigTemplate: Model? = nil

local function buildFallbackRig(): Model
	local m = Instance.new("Model")
	local function p(name: string, size: Vector3): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = m
		return part
	end
	local root = p("HumanoidRootPart", Vector3.new(2, 2, 1))
	root.Transparency = 1
	local torso = p("Torso", Vector3.new(2, 2, 1))
	local head = p("Head", Vector3.new(2, 1, 1))
	local la = p("Left Arm", Vector3.new(1, 2, 1))
	local ra = p("Right Arm", Vector3.new(1, 2, 1))
	local ll = p("Left Leg", Vector3.new(1, 2, 1))
	local rl = p("Right Leg", Vector3.new(1, 2, 1))
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	mesh.Parent = head
	local function joint(name: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame)
		local j = Instance.new("Motor6D")
		j.Name = name
		j.Part0 = p0
		j.Part1 = p1
		j.C0 = c0
		j.C1 = c1
		j.Parent = p0
	end
	joint("RootJoint", root, torso, CFrame.new(), CFrame.new())
	joint("Neck", torso, head, CFrame.new(0, 1, 0), CFrame.new(0, -0.5, 0))
	joint("Left Shoulder", torso, la, CFrame.new(-1, 0.5, 0), CFrame.new(0.5, 0.5, 0))
	joint("Right Shoulder", torso, ra, CFrame.new(1, 0.5, 0), CFrame.new(-0.5, 0.5, 0))
	joint("Left Hip", torso, ll, CFrame.new(-1, -1, 0), CFrame.new(-0.5, 1, 0))
	joint("Right Hip", torso, rl, CFrame.new(1, -1, 0), CFrame.new(0.5, 1, 0))
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.Parent = m
	m.PrimaryPart = root
	return m
end

local function prefetchRig()
	local done = false
	task.spawn(function()
		local ok, rig = pcall(function()
			return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		end)
		if ok and rig and not rigTemplate then
			rigTemplate = rig
		end
		done = true
	end)
	task.delay(6, function()
		if not done and not rigTemplate then
			warn("[Match] avatar service slow; using built-in rig")
			rigTemplate = buildFallbackRig()
		end
	end)
end

local function colorRig(rig: Model, primary: Color3, secondary: Color3, skin: Color3)
	for _, d in rig:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			local n = d.Name
			if string.find(n, "Torso") then
				d.Color = primary
			elseif string.find(n, "Leg") or string.find(n, "Foot") then
				d.Color = secondary
			else
				d.Color = skin
			end
		elseif d:IsA("BodyColors") or d:IsA("Accessory") or d:IsA("Shirt") or d:IsA("Pants") then
			d:Destroy()
		end
	end
end

local function makeRig(name: string, primary: Color3, secondary: Color3, skin: Color3): Model?
	local t0 = os.clock()
	while not rigTemplate and os.clock() - t0 < 7 do
		task.wait(0.1)
	end
	local template = rigTemplate or buildFallbackRig()
	local rig = template:Clone()
	rig.Name = name
	colorRig(rig, primary, secondary, skin)
	local hum = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayName = name
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	hum.NameDisplayDistance = 60
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	for _, st in { Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Seated } do
		hum:SetStateEnabled(st, false)
	end
	return rig
end

local SKINS = {
	Color3.fromRGB(255, 220, 177),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 134, 66),
	Color3.fromRGB(141, 85, 36),
}

local function makeKeeper(s: State, team: number, saveChance: number): Keeper?
	local colors = if team == 1 then { Color3.fromRGB(40, 200, 120), Color3.fromRGB(20, 20, 20) } else { Color3.fromRGB(240, 200, 40), Color3.fromRGB(20, 20, 20) }
	local rig = makeRig(if team == 1 then "Your Keeper" else "Rival Keeper", colors[1], colors[2], SKINS[math.random(#SKINS)])
	if not rig then
		return nil
	end
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	for _, d in rig:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	root.Anchored = true
	local hum = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.PlatformStand = true
	rig.Parent = s.folder
	return {
		team = team,
		model = rig,
		root = root,
		z = 0,
		targetZ = 0,
		mode = nil,
		shotSeen = -1,
		diveTilt = 0,
		holdUntil = 0,
		saveChance = saveChance,
	}
end

local function newAgent(kind: "player" | "cpu", id: string, model: Model, team: number, player: Player?): Agent
	return {
		id = id,
		kind = kind,
		player = player,
		model = model,
		hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = model:FindFirstChild("HumanoidRootPart") :: BasePart,
		team = team,
		stunUntil = 0,
		kickReadyAt = 0,
		tackleReadyAt = 0,
		dribbleReadyAt = 0,
		immuneUntil = 0,
		powerReadyAt = 0,
		aiThinkAt = 0,
		aiWeave = 0,
	}
end

local function setGroup(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = "FPChars"
		end
	end
end

local function goalX(team: number): number
	-- x of the goal this team attacks
	return if team == 1 then A.HalfLength else -A.HalfLength
end

---------------------------------------------------------------- state sync
local function sendState(s: State)
	local p = s.home.player
	if not p then
		return
	end
	MatchStateR:FireClient(p, {
		active = s.phase ~= "ended",
		phase = s.phase,
		score = s.score,
		timeLeft = s.timeLeft,
		home = (p:GetAttribute("ClubName") :: string?) or p.DisplayName,
		away = s.club.name,
		team = 1,
	})
end

local function stun(a: Agent, t: number)
	a.stunUntil = now() + t
	a.model:SetAttribute("StunUntil", workspace:GetServerTimeNow() + t)
	if a.kind == "cpu" then
		a.hum.WalkSpeed = 0
		task.delay(t, function()
			if a.hum.Parent then
				a.hum.WalkSpeed = Config.Match.Difficulty[state and state.difficulty or "Medium"].walk
			end
		end)
	end
end

local function placeForKickoff(s: State)
	resetBall(s)
	local function place(a: Agent, x: number)
		local cf = CFrame.lookAt(Vector3.new(x, A.GroundY + 3, 0), Vector3.new(0, A.GroundY + 3, 0))
		a.model:PivotTo(cf)
		a.root.AssemblyLinearVelocity = Vector3.zero
	end
	place(s.home, -18)
	place(s.away, 18)
	for _, k in s.keepers do
		k.z = 0
		k.targetZ = 0
		k.mode = nil
		k.diveTilt = 0
		k.holdUntil = 0
	end
end

local function setFrozen(s: State, frozen: boolean)
	if s.home.player then
		s.home.player:SetAttribute("MatchFrozen", frozen)
	end
	s.away.hum.WalkSpeed = if frozen then 0 else Config.Match.Difficulty[s.difficulty].walk
end

---------------------------------------------------------------- end / rewards
local function cleanup(s: State)
	s.folder:Destroy()
	resetBall(s)
	ball.Parent = nil
	state = nil
end

local function finish(s: State, reason: string?)
	if s.phase == "ended" then
		return
	end
	s.phase = "ended"
	local p = s.home.player
	if p and p.Parent and reason == nil then
		local d = Data.get(p)
		local income = Match.getIncome(p)
		local winCash = math.max(M.WinMinCash, math.floor(income * M.WinIncomeSeconds))
		local my, their = s.score[1], s.score[2]
		local msg
		if d then
			d.Goals += my
			if my > their then
				d.Wins += 1
				d.Trophies += M.WinTrophies
				Data.addCash(p, winCash)
				msg = `🏆 YOU WIN {my}-{their}! +{Format.cash(winCash)} and +{M.WinTrophies} trophies`
			elseif my == their then
				d.Draws += 1
				d.Trophies += M.DrawTrophies
				Data.addCash(p, math.floor(winCash / 2))
				msg = `Draw {my}-{their}. +{Format.cash(math.floor(winCash / 2))} and +{M.DrawTrophies} trophy`
			else
				d.Losses += 1
				Data.addCash(p, math.floor(winCash * M.LossShare))
				msg = `You lost {my}-{their}. +{Format.cash(math.floor(winCash * M.LossShare))} for playing. Try again!`
			end
			Data.sync(p)
		end
		NotifyR:FireClient(p, { text = msg, kind = "popup" })
	end
	if p then
		sendState(s)
		if p.Character then
			for _, d in p.Character:GetDescendants() do
				if d:IsA("BasePart") and d.CollisionGroup == "FPChars" then
					d.CollisionGroup = "Default"
				end
			end
		end
		p:SetAttribute("InMatch", nil)
		p:SetAttribute("MatchTeam", nil)
		p:SetAttribute("MatchFrozen", nil)
		if p.Parent then
			task.delay(if reason then 0 else 2, function()
				if p.Parent and not p:GetAttribute("InMatch") then
					Match.teleportHome(p)
				end
			end)
		end
	end
	cleanup(s)
	-- next in queue
	while #queue > 0 do
		local nextP = table.remove(queue, 1) :: Player
		if nextP.Parent and nextP.Character then
			task.delay(2.5, function()
				Match.request(nextP)
			end)
			break
		end
	end
end

---------------------------------------------------------------- start
local function requestImpl(player: Player)
	if player:GetAttribute("InMatch") then
		return
	end
	if not Data.isLoaded(player) then
		return
	end
	if state then
		if not table.find(queue, player) then
			table.insert(queue, player)
		end
		NotifyR:FireClient(player, { text = `Arena busy — you are #{table.find(queue, player)} in the queue`, kind = "info" })
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hum or hum.Health <= 0 or not root then
		return
	end

	local d = Data.get(player) :: Data.PlayerData
	local difficulty = if d.Trophies < 9 then "Easy" elseif d.Trophies < 30 then "Medium" else "Hard"
	local club = Config.RivalClubs[math.random(#Config.RivalClubs)]

	local folder = Instance.new("Folder")
	folder.Name = "MatchActors"
	folder.Parent = workspace

	local cpuRig = makeRig(club.name, club.primary, club.secondary, SKINS[math.random(#SKINS)])
	if not cpuRig then
		folder:Destroy()
		NotifyR:FireClient(player, { text = "Couldn't start the match, try again.", kind = "error" })
		return
	end
	cpuRig.Parent = folder
	setGroup(cpuRig)
	setGroup(char)

	local home = newAgent("player", "P" .. player.UserId, char, 1, player)
	local away = newAgent("cpu", "CPU", cpuRig, 2, nil)
	for _, part in cpuRig:GetDescendants() do
		if part:IsA("BasePart") then
			pcall(function()
				part:SetNetworkOwner(nil)
			end)
		end
	end

	local s: State = {
		phase = "countdown",
		phaseEnd = now() + M.Countdown,
		timeLeft = M.Duration,
		score = { 0, 0 },
		home = home,
		away = away,
		keepers = {},
		club = club,
		difficulty = difficulty,
		owner = nil,
		ownerFarFor = 0,
		lastKicker = nil,
		lastKickAt = 0,
		shotId = 0,
		fireShotId = -1,
		cpuWakeAt = 0,
		folder = folder,
	}
	state = s
	local diff = M.Difficulty[difficulty]
	-- keeper of team 1 (player's) defends -X; rival keeper defends +X
	local k1 = makeKeeper(s, 1, M.OwnKeeperSave)
	local k2 = makeKeeper(s, 2, diff.keeperSave)
	if k1 then
		table.insert(s.keepers, k1)
	end
	if k2 then
		table.insert(s.keepers, k2)
	end

	ball.Parent = workspace
	player:SetAttribute("InMatch", true)
	player:SetAttribute("MatchTeam", 1)
	player:SetAttribute("PowerReadyAt", 0)
	placeForKickoff(s)
	setFrozen(s, true)
	sendState(s)
	NotifyR:FireClient(player, { text = `Match vs {club.name} ({difficulty})!`, kind = "info" })
	FxR:FireClient(player, { kind = "Countdown", seconds = M.Countdown })

	-- end the match if the player dies or leaves
	local conns = {}
	table.insert(conns, hum.Died:Connect(function()
		if state == s then
			finish(s, "died")
		end
	end))
	table.insert(conns, player.AncestryChanged:Connect(function()
		if not player.Parent and state == s then
			finish(s, "left")
		end
	end))
	folder.Destroying:Connect(function()
		for _, c in conns do
			c:Disconnect()
		end
	end)
end

local starting: { [Player]: boolean } = {}
function Match.request(player: Player)
	if starting[player] then
		return
	end
	starting[player] = true
	print(`[Match] request from {player.Name}`)
	local ok, err = pcall(requestImpl, player)
	starting[player] = nil
	if not ok then
		warn("[Match] failed to start:", err)
		NotifyR:FireClient(player, { text = "Couldn't start the match, try again.", kind = "error" })
		if state and state.home.player == player then
			finish(state, "error")
		end
	end
end

---------------------------------------------------------------- per-frame logic
local function agents(s: State): { Agent }
	return { s.home, s.away }
end

local function opponentOf(s: State, a: Agent): Agent
	return if a == s.home then s.away else s.home
end

local function isStunned(a: Agent): boolean
	return now() < a.stunUntil
end

local function stickBallToCpu(a: Agent)
	local look = unitFlat(a.root.CFrame.LookVector)
	local pos = flat(a.root.Position) + look * 2.6 + Vector3.new(0, A.GroundY + A.BallRadius, 0)
	ball.CFrame = CFrame.new(pos)
	ball.AssemblyLinearVelocity = flat(a.root.AssemblyLinearVelocity)
end

local function cpuKick(s: State, a: Agent)
	local diff = M.Difficulty[s.difficulty]
	local target = Vector3.new(goalX(a.team), 0, (math.random() * 2 - 1) * (A.GoalHalfWidth - 2))
	local d = unitFlat(target - a.root.Position)
	local speed = diff.shotSpeed * (0.9 + math.random() * 0.2)
	applyKick(s, a, d * speed + Vector3.new(0, 6 + math.random() * 10, 0), nil)
end

local function updateCpu(s: State, a: Agent, dt: number)
	if isStunned(a) or s.phase ~= "play" or now() < s.cpuWakeAt then
		return
	end
	local diff = M.Difficulty[s.difficulty]
	local p = a.root.Position
	local opp = opponentOf(s, a)
	if s.owner == a then
		local gx = goalX(a.team)
		local distGoal = math.abs(gx - p.X)
		if distGoal < diff.shootRange and now() > a.kickReadyAt then
			cpuKick(s, a)
			return
		end
		if now() > a.aiThinkAt then
			a.aiThinkAt = now() + 0.6
			a.aiWeave = (math.random() * 2 - 1) * 14
		end
		local target = Vector3.new(gx, p.Y, math.clamp(a.aiWeave, -A.HalfWidth + 4, A.HalfWidth - 4))
		-- steer away from the opponent if close
		local away = flat(p - opp.root.Position)
		if away.Magnitude < 10 then
			target += away.Unit * 10
		end
		a.hum:MoveTo(target)
	else
		local bp = ball.Position
		local lead = flat(ball.AssemblyLinearVelocity) * 0.25
		a.hum:MoveTo(Vector3.new(bp.X, p.Y, bp.Z) + lead)
		-- tackle the player if they have the ball
		if s.owner == opp and now() > a.tackleReadyAt then
			local dist = (flat(opp.root.Position) - flat(p)).Magnitude
			if dist < 6 and math.random() < diff.tacklePerSec * dt then
				a.tackleReadyAt = now() + M.TackleCooldown * 1.5
				if now() < opp.immuneUntil then
					FxR:FireClient(s.home.player :: Player, { kind = "Dodge" })
				else
					setOwner(s, a)
					stun(opp, M.StunTime * 0.8)
					FxR:FireClient(s.home.player :: Player, { kind = "Tackled" })
				end
			end
		end
	end
end

local function updateKeeper(s: State, k: Keeper, dt: number)
	-- keeper of team 1 defends x = -L, team 2 defends x = +L
	local side = if k.team == 1 then -1 else 1
	local kx = side * A.KeeperX
	local bp = ball.Position
	local bv = ball.AssemblyLinearVelocity
	local reach = 4.5

	if now() < k.holdUntil then
		-- holding the ball, then throw it out
		ball.CFrame = CFrame.new(Vector3.new(kx - side * 2, A.GroundY + 3, k.z))
		ball.AssemblyLinearVelocity = Vector3.zero
		if k.holdUntil - now() < dt * 1.5 then
			releaseBall()
			ball.AssemblyLinearVelocity = Vector3.new(-side * 55, 14, (math.random() * 2 - 1) * 20)
			s.lastKickAt = now()
			s.lastKicker = nil
			s.shotId += 1
			k.holdUntil = 0
		end
	else
		local movingIn = bv.X * side > 20
		if movingIn and bp.X * side > 5 and s.owner == nil then
			local t = (kx - bp.X) / bv.X
			if t > 0 and t < 1.5 and k.shotSeen ~= s.shotId then
				k.shotSeen = s.shotId
				local predZ = bp.Z + bv.Z * t
				local predY = bp.Y + bv.Y * t - 0.5 * workspace.Gravity * t * t
				local onTarget = math.abs(predZ) < A.GoalHalfWidth + 1.5 and predY < A.GoalHeight + 1
				if onTarget then
					local chance = k.saveChance
					if bv.Magnitude > 100 then
						chance -= 0.15
					end
					if s.fireShotId == s.shotId then
						chance -= Config.Powers.FireShot.keeperPenalty
					end
					chance = math.clamp(chance, 0.05, 0.85)
					if math.random() < chance then
						k.mode = "save"
						k.targetZ = math.clamp(predZ, -A.GoalHalfWidth, A.GoalHalfWidth)
					else
						k.mode = "wrong"
						k.targetZ = math.clamp(-predZ * 0.8 + (if predZ >= 0 then -3 else 3), -A.GoalHalfWidth, A.GoalHalfWidth)
					end
				end
			end
		elseif not movingIn and k.mode then
			k.mode = nil
		end
		if not k.mode then
			k.targetZ = math.clamp(bp.Z * 0.45, -A.GoalHalfWidth + 2, A.GoalHalfWidth - 2)
		end
		local speed = if k.mode then 38 else 16
		local dz = k.targetZ - k.z
		k.z += math.clamp(dz, -speed * dt, speed * dt)
		local diving = k.mode ~= nil and math.abs(dz) > 1.5
		k.diveTilt += ((if diving then math.sign(dz) else 0) - k.diveTilt) * math.min(1, dt * 10)

		-- save / catch
		local kpos = Vector3.new(kx, A.GroundY + 3, k.z)
		local near = (Vector3.new(bp.X, 0, bp.Z) - Vector3.new(kx, 0, k.z)).Magnitude < reach and bp.Y < A.GoalHeight + 1
		if near and s.owner == nil and not ball.Anchored then
			if k.mode == "save" or bv.Magnitude < 40 then
				local strong = bv.Magnitude >= 40
				k.mode = nil
				if strong then
					ball.AssemblyLinearVelocity = Vector3.new(-side * math.abs(bv.X) * 0.35 - side * 10, 14, (math.random() * 2 - 1) * 28)
					s.shotId += 1
				else
					k.holdUntil = now() + 1.0
					ball.Anchored = true
				end
				local p = s.home.player
				if p then
					FxR:FireClient(p, { kind = "Save", team = k.team })
				end
			end
		end
		local tiltCF = CFrame.Angles(0, 0, -k.diveTilt * 1.1 * side)
		k.root.CFrame = CFrame.lookAt(kpos, kpos + Vector3.new(-side, 0, 0)) * tiltCF
		return
	end
	local kpos = Vector3.new(kx, A.GroundY + 3, k.z)
	k.root.CFrame = CFrame.lookAt(kpos, kpos + Vector3.new(-side, 0, 0))
end

local function onGoal(s: State, scoringTeam: number)
	s.score[scoringTeam] += 1
	s.phase = "goal"
	s.phaseEnd = now() + M.GoalPause
	setOwner(s, nil)
	ballFire.Enabled = false
	local p = s.home.player
	if p then
		FxR:FireClient(p, { kind = "Goal", team = scoringTeam, pos = ball.Position })
	end
	sendState(s)
end

local lastStateSend = 0
local function step(dt: number)
	local s = state
	if not s then
		return
	end
	local t = now()
	if s.phase == "countdown" then
		if t >= s.phaseEnd then
			s.phase = "play"
			s.cpuWakeAt = t + M.Difficulty[s.difficulty].reaction
			setFrozen(s, false)
			releaseBall()
			sendState(s)
		end
		return
	elseif s.phase == "goal" then
		if t >= s.phaseEnd then
			if s.timeLeft <= 0 then
				finish(s)
				return
			end
			placeForKickoff(s)
			setFrozen(s, true)
			s.phase = "countdown"
			s.phaseEnd = t + 2
			if s.home.player then
				FxR:FireClient(s.home.player, { kind = "Countdown", seconds = 2 })
			end
			sendState(s)
		end
		return
	elseif s.phase ~= "play" then
		return
	end

	s.timeLeft -= dt
	if t - lastStateSend > 1 then
		lastStateSend = t
		sendState(s)
	end
	if s.timeLeft <= 0 then
		s.timeLeft = 0
		finish(s)
		return
	end

	-- possession upkeep
	local owner = s.owner
	if owner then
		if owner.kind == "cpu" then
			stickBallToCpu(owner)
		else
			local dist = (flat(ball.Position) - flat(owner.root.Position)).Magnitude
			if dist > 14 then
				s.ownerFarFor += dt
				if s.ownerFarFor > 0.6 then
					setOwner(s, nil)
				end
			else
				s.ownerFarFor = 0
			end
		end
	elseif not ball.Anchored then
		-- server-side auto claim (fallback for players; main path for CPU)
		for _, a in agents(s) do
			if not isStunned(a) and not (s.lastKicker == a and t - s.lastKickAt < 0.35) and not (a.kind == "cpu" and t < s.cpuWakeAt) then
				local d = (flat(ball.Position) - flat(a.root.Position)).Magnitude
				local range = if a.kind == "cpu" then 3.4 else 3.0
				if d < range and ball.Position.Y < A.GroundY + 4 then
					setOwner(s, a)
					break
				end
			end
		end
	end

	updateCpu(s, s.away, dt)
	for _, k in s.keepers do
		updateKeeper(s, k, dt)
	end

	-- goal check
	local bp = ball.Position
	if math.abs(bp.Z) < A.GoalHalfWidth and bp.Y < A.GoalHeight then
		if bp.X > A.HalfLength + A.BallRadius then
			onGoal(s, 1)
			return
		elseif bp.X < -A.HalfLength - A.BallRadius then
			onGoal(s, 2)
			return
		end
	end
	-- escaped ball safety net
	if math.abs(bp.X) > A.HalfLength + A.GoalDepth + 6 or math.abs(bp.Z) > A.HalfWidth + 6 or bp.Y < A.GroundY - 6 or bp.Y > 60 then
		resetBall(s)
		releaseBall()
	end
	-- speed clamp (anti-exploit and physics glitches)
	local v = ball.AssemblyLinearVelocity
	if v.Magnitude > 200 then
		ball.AssemblyLinearVelocity = v.Unit * 200
	end
end

---------------------------------------------------------------- remotes
local function agentFor(player: Player): (State?, Agent?)
	local s = state
	if not s or s.home.player ~= player then
		return nil, nil
	end
	return s, s.home
end

local function canTouchBall(s: State, a: Agent, range: number): boolean
	if s.owner == a then
		return true
	end
	if s.owner ~= nil or ball.Anchored then
		return false
	end
	return (ball.Position - a.root.Position).Magnitude <= range
end

local function onKick(player: Player, vel: any, pos: any)
	if not RateLimit.allow(player, "Kick", 6, 6) then
		return
	end
	local s, a = agentFor(player)
	if not s or not a or s.phase ~= "play" or isStunned(a) or now() < a.kickReadyAt then
		return
	end
	if not Net.isVector3(vel) or (pos ~= nil and not Net.isVector3(pos)) then
		return
	end
	if vel.Magnitude > M.MaxKickSpeed then
		vel = vel.Unit * M.MaxKickSpeed
	end
	if not canTouchBall(s, a, 8) then
		return
	end
	applyKick(s, a, vel, pos)
end

local function onClaim(player: Player)
	if not RateLimit.allow(player, "Claim", 10, 10) then
		return
	end
	local s, a = agentFor(player)
	if not s or not a or s.phase ~= "play" or isStunned(a) or s.owner ~= nil or ball.Anchored then
		return
	end
	if s.lastKicker == a and now() - s.lastKickAt < 0.25 then
		return
	end
	if (flat(ball.Position) - flat(a.root.Position)).Magnitude <= M.ClaimRange and ball.Position.Y < A.GroundY + 5 then
		setOwner(s, a)
	end
end

local function onTackle(player: Player)
	if not RateLimit.allow(player, "Tackle", 3, 3) then
		return
	end
	local s, a = agentFor(player)
	if not s or not a or s.phase ~= "play" or isStunned(a) or now() < a.tackleReadyAt then
		return
	end
	a.tackleReadyAt = now() + M.TackleCooldown
	local opp = opponentOf(s, a)
	if s.owner == opp and (flat(opp.root.Position) - flat(a.root.Position)).Magnitude <= M.TackleRange then
		if now() < opp.immuneUntil then
			FxR:FireClient(player, { kind = "Dodge" })
			return
		end
		stun(opp, M.StunTime)
		setOwner(s, a)
		FxR:FireClient(player, { kind = "TackleWin" })
	end
end

local function onDribble(player: Player)
	if not RateLimit.allow(player, "Dribble", 3, 3) then
		return
	end
	local s, a = agentFor(player)
	if not s or not a or s.phase ~= "play" or now() < a.dribbleReadyAt then
		return
	end
	a.dribbleReadyAt = now() + M.DribbleCooldown - 0.2 -- small leeway for latency
	a.immuneUntil = now() + M.DribbleImmune
end

local function onPower(player: Player, vel: any, pos: any)
	if not RateLimit.allow(player, "Power", 2, 2) then
		return
	end
	local s, a = agentFor(player)
	if not s or not a or s.phase ~= "play" or isStunned(a) then
		return
	end
	local d = Data.get(player)
	if not d or d.Equipped ~= "FireShot" then
		return
	end
	local def = Config.Powers.FireShot
	local level = math.clamp(d.Powers.FireShot or 1, 1, def.maxLevel)
	if now() < a.powerReadyAt then
		return
	end
	if not Net.isVector3(vel) or (pos ~= nil and not Net.isVector3(pos)) then
		return
	end
	if not canTouchBall(s, a, 8) then
		return
	end
	if vel.Magnitude > def.maxSpeed then
		vel = vel.Unit * def.maxSpeed
	end
	local cd = def.cooldown - (level - 1) * def.cooldownPerLevel
	a.powerReadyAt = now() + cd
	player:SetAttribute("PowerReadyAt", workspace:GetServerTimeNow() + cd)
	applyKick(s, a, vel, pos)
	s.fireShotId = s.shotId
	ballFire.Enabled = true
	task.delay(1.6, function()
		if s.fireShotId == s.shotId then
			ballFire.Enabled = false
		end
	end)
	FxR:FireClient(player, { kind = "FireShot" })
end

function Match.init(deps: { getIncome: (Player) -> number, teleportHome: (Player) -> () })
	Match.getIncome = deps.getIncome
	Match.teleportHome = deps.teleportHome
	PhysicsService:RegisterCollisionGroup("FPBall")
	PhysicsService:RegisterCollisionGroup("FPChars")
	PhysicsService:CollisionGroupSetCollidable("FPBall", "FPChars", false)
	prefetchRig()
	makeBall()
	ball.Parent = nil
	Net.event("Kick").OnServerEvent:Connect(onKick)
	Net.event("Claim").OnServerEvent:Connect(onClaim)
	Net.event("Tackle").OnServerEvent:Connect(onTackle)
	Net.event("Dribble").OnServerEvent:Connect(onDribble)
	Net.event("Power").OnServerEvent:Connect(onPower)
	Players.PlayerRemoving:Connect(function(p)
		local i = table.find(queue, p)
		if i then
			table.remove(queue, i)
		end
	end)
	RunService.Heartbeat:Connect(step)
end

return Match
