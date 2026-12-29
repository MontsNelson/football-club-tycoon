--!strict
-- Matches in the central arena: 1v1 to 4v4 (plus keepers). Any slot can be a real player or a CPU.
-- Modes: vs CPU (pad or Play menu), Quick Match (players queue, CPU fills empty slots after
-- a short wait) and Challenge (invite a player on the server).
-- Server is authoritative for the ball, score and rewards. While a player has the ball,
-- the ball's network owner is that player so dribbling feels lag-free; every kick, claim,
-- tackle and power is validated here.

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Pose = require(ReplicatedStorage.Shared.Pose)
local Data = require(script.Parent.Data)
local Track = require(script.Parent.Track)
local RateLimit = require(script.Parent.RateLimit)
local Rigs = require(script.Parent.Rigs)
local Robux = require(script.Parent.Robux)
local Teams = require(ReplicatedStorage.Shared.Teams)
local Lineup = require(ReplicatedStorage.Shared.Lineup)
local Boots = require(script.Parent.Boots)
local Kits = require(script.Parent.Kits)
local Kit = require(ReplicatedStorage.Shared.Kit)
local Crest = require(ReplicatedStorage.Shared.Crest)
local World = require(script.Parent.World)

local A = Config.Arena
local M = Config.Match

local NotifyR = Net.event("Notify")
local MatchStateR = Net.event("MatchState")
local FxR = Net.event("Fx")
local LobbyStateR = Net.event("LobbyState")

local Match = {}
Match.released = {} :: { (Player) -> () } -- called when a player leaves a match (kit removed)
Match.played = {} :: { (Player) -> () } -- called after a finished match gave rewards
Match.bossWon = {} :: { (Player) -> () } -- called when a player beats a trophy boss for the first time

-- Set by init.
Match.getIncome = function(_p: Player): number
	return 0
end
Match.teleportHome = function(_p: Player) end

type Agent = {
	id: string,
	kind: "player" | "cpu",
	player: Player?,
	name: string,
	model: Model,
	hum: Humanoid,
	root: BasePart,
	team: number, -- 1 attacks +X, 2 attacks -X
	slot: number, -- position in the team (1 = closest to the ball at kickoff)
	walk: number, -- CPU base walk speed
	stunUntil: number,
	slowUntil: number,
	boostUntil: number,
	kickReadyAt: number,
	tackleReadyAt: number,
	dribbleReadyAt: number,
	immuneUntil: number,
	powerReadyAt: number,
	aiThinkAt: number,
	aiWeave: number,
	conns: { RBXScriptConnection },
	yellows: number,
}

type Referee = { model: Model, hum: Humanoid, root: BasePart, moveAt: number, busyUntil: number }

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
	giantUntil: number,
	out: number, -- how far the keeper has come off the line
	grabTryAt: number,
}

type TeamInfo = { name: string, primary: Color3, secondary: Color3, kit: Kit.KitData?, crest: Crest.CrestData? }

export type Spec = {
	mode: "cpu" | "quick" | "challenge",
	size: number,
	teams: { { Player } },
	difficulty: string?, -- vs CPU: "Easy" | "Medium" | "Hard" chosen by the player
	boss: string?, -- Config.Bosses id: a trophy boss match
}

type State = {
	phase: "countdown" | "play" | "goal" | "ended",
	phaseEnd: number,
	timeLeft: number,
	kickoffTeam: number, -- this team starts with the ball (the team that just conceded)
	score: { number },
	agents: { Agent },
	teams: { TeamInfo },
	keepers: { Keeper },
	difficulty: string,
	pvp: boolean,
	owner: Agent?,
	ownerFarFor: number,
	lastKicker: Agent?,
	lastKickAt: number,
	shotId: number,
	powerShotId: number,
	powerShotPenalty: number,
	curve: { shotId: number, untilT: number, target: Vector3 }?,
	cpuWakeAt: number,
	folder: Folder,
	startedWith: { Player },
	referee: Referee?,
	boss: Config.BossDef?,
}

local state: State? = nil
local removeKit: (Model) -> ()
local applyKit: (char: Model, info: TeamInfo, shirtName: string?, shirtNumber: number?) -> ()
local ball: BasePart
local ballFire: Fire
local ballTrail: Trail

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

local function serverTime(): number
	return workspace:GetServerTimeNow()
end

---------------------------------------------------------------- helpers over the state
local function humans(s: State): { Agent }
	local out = {}
	for _, a in s.agents do
		if a.kind == "player" and a.player and a.player.Parent then
			table.insert(out, a)
		end
	end
	return out
end

local function fxAll(s: State, msg: any)
	for _, a in humans(s) do
		FxR:FireClient(a.player :: Player, msg)
	end
end

local function fx(a: Agent?, msg: any)
	if a and a.player then
		FxR:FireClient(a.player, msg)
	end
end

local function notifyAll(s: State, msg: any)
	for _, a in humans(s) do
		NotifyR:FireClient(a.player :: Player, msg)
	end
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
	-- classic football look: black patches on the 12 points of an icosahedron
	local phi = (1 + math.sqrt(5)) / 2
	local pts = {
		Vector3.new(0, 1, phi), Vector3.new(0, -1, phi), Vector3.new(0, 1, -phi), Vector3.new(0, -1, -phi),
		Vector3.new(1, phi, 0), Vector3.new(-1, phi, 0), Vector3.new(1, -phi, 0), Vector3.new(-1, -phi, 0),
		Vector3.new(phi, 0, 1), Vector3.new(-phi, 0, 1), Vector3.new(phi, 0, -1), Vector3.new(-phi, 0, -1),
	}
	for _, v in pts do
		local n = v.Unit
		local patch = Instance.new("Part")
		patch.Name = "Patch"
		patch.Shape = Enum.PartType.Cylinder
		patch.Size = Vector3.new(0.12, A.BallRadius * 0.62, A.BallRadius * 0.62)
		patch.Color = Color3.fromRGB(25, 25, 30)
		patch.Material = Enum.Material.SmoothPlastic
		patch.CanCollide = false
		patch.CanQuery = false
		patch.CanTouch = false
		patch.Massless = true
		patch.CastShadow = false
		-- cylinder axis is X: point it along the normal, sitting on the surface
		patch.CFrame = CFrame.lookAt(b.Position, b.Position + n) * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(A.BallRadius - 0.03, 0, 0)
		local w = Instance.new("WeldConstraint")
		w.Part0 = b
		w.Part1 = patch
		w.Parent = patch
		patch.Parent = b
	end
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
	s.curve = nil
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
	s.curve = nil
	a.kickReadyAt = now() + M.KickCooldown
	ballTrail.Enabled = true
	task.delay(1.2, function()
		ballTrail.Enabled = false
	end)
end

---------------------------------------------------------------- rigs
local SKINS = {
	Color3.fromRGB(255, 220, 177),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 134, 66),
	Color3.fromRGB(141, 85, 36),
}

-- Plain kit from Config.ClubColors indexes (keepers, referee, CPU clubs).
local function simpleKit(shirt: number, trim: number, shorts: number, socks: number, pattern: number?, number: number?): Kit.KitData
	return { Name = "Match", Shirt = shirt, Trim = trim, Shorts = shorts, Socks = socks, Pattern = pattern or 1, Number = number or 0, Player = "", Crest = false }
end

-- The club colour closest to this one.
local function nearestColor(c: Color3): number
	local best, bd = 1, math.huge
	for i, k in Config.ClubColors do
		local d = (k.R - c.R) ^ 2 + (k.G - c.G) ^ 2 + (k.B - c.B) ^ 2
		if d < bd then
			best, bd = i, d
		end
	end
	return best
end

-- "Glovanni Safehands" -> "SAFEHANDS"
local function shirtName(name: string): string
	return string.upper(string.sub(string.match(name, "(%S+)%s*$") or name, 1, Kit.NameMax))
end

local SHIRT_NUMBERS = { 9, 7, 8, 4, 11 }

local function makeKeeper(s: State, team: number, saveChance: number): Keeper?
	local colors = if team == 1 then { Color3.fromRGB(40, 200, 120), Color3.fromRGB(20, 20, 20) } else { Color3.fromRGB(240, 200, 40), Color3.fromRGB(20, 20, 20) }
	local rig = Rigs.make(s.teams[team].name .. " Keeper", colors[1], colors[2], SKINS[math.random(#SKINS)])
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
	-- green / yellow keeper kit with number 1, and big white gloves
	local info: TeamInfo = { name = "", primary = colors[1], secondary = colors[2], kit = simpleKit(if team == 1 then 4 else 3, 11, 11, 11, 1, 1) }
	pcall(applyKit, rig, info)
	for _, hand in { "LeftHand", "RightHand" } do
		local h = rig:FindFirstChild(hand)
		if h and h:IsA("BasePart") then
			h.Color = Color3.fromRGB(245, 245, 245)
		end
	end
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
		giantUntil = 0,
		out = 0,
		grabTryAt = 0,
	}
end

local function newAgent(kind: "player" | "cpu", id: string, name: string, model: Model, team: number, slot: number, player: Player?): Agent
	return {
		id = id,
		kind = kind,
		player = player,
		name = name,
		model = model,
		hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = model:FindFirstChild("HumanoidRootPart") :: BasePart,
		team = team,
		slot = slot,
		walk = M.Difficulty.Medium.walk,
		stunUntil = 0,
		slowUntil = 0,
		boostUntil = 0,
		kickReadyAt = 0,
		tackleReadyAt = 0,
		dribbleReadyAt = 0,
		immuneUntil = 0,
		powerReadyAt = 0,
		aiThinkAt = 0,
		aiWeave = 0,
		conns = {},
		yellows = 0,
	}
end

local function setGroup(model: Model, group: string)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
end

local function makeCpuAgent(s: State, team: number, slot: number, name: string, walk: number): Agent?
	local info = s.teams[team]
	local rig = Rigs.make(name, info.primary, info.secondary, SKINS[math.random(#SKINS)])
	if not rig then
		return nil
	end
	rig:SetAttribute("Team", team)
	rig.Parent = s.folder
	local number = SHIRT_NUMBERS[slot] or slot + 1
	if info.kit and info.kit.Number == number then
		number = 14 -- the club owner already wears this number
	end
	pcall(applyKit, rig, info, shirtName(name), number)
	setGroup(rig, "FPChars")
	for _, part in rig:GetDescendants() do
		if part:IsA("BasePart") then
			pcall(function()
				part:SetNetworkOwner(nil)
			end)
		end
	end
	local a = newAgent("cpu", `CPU{team}_{slot}_{math.random(1, 1e6)}`, name, rig, team, slot, nil)
	a.walk = walk
	return a
end

-- The boss stands out: a glowing outline in the boss colours and a crown over the head.
local function markBoss(a: Agent, boss: Config.BossDef)
	local h = Instance.new("Highlight")
	h.Name = "BossGlow"
	h.FillColor = boss.secondary
	h.FillTransparency = 0.8
	h.OutlineColor = Color3.fromRGB(255, 205, 60)
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = a.model
	local head = a.model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local tag = Instance.new("BillboardGui")
		tag.Name = "BossTag"
		tag.Size = UDim2.fromOffset(180, 34)
		tag.StudsOffset = Vector3.new(0, 3, 0)
		tag.MaxDistance = 160
		tag.LightInfluence = 0
		local tl = Instance.new("TextLabel")
		tl.BackgroundTransparency = 1
		tl.Size = UDim2.fromScale(1, 1)
		tl.Font = Enum.Font.FredokaOne
		tl.TextScaled = true
		tl.Text = "👑 " .. string.upper(boss.boss)
		tl.TextColor3 = Color3.fromRGB(255, 215, 70)
		tl.TextStrokeTransparency = 0.1
		tl.Parent = tag
		tag.Parent = head
	end
end

local function goalX(team: number): number
	-- x of the goal this team attacks
	return if team == 1 then A.HalfLength else -A.HalfLength
end

local function ownGoalX(team: number): number
	return -goalX(team)
end

---------------------------------------------------------------- state sync
local function sendState(s: State)
	World.setScreen(s.teams[1].name, s.teams[2].name, s.score, s.timeLeft, s.phase)
	for _, a in humans(s) do
		MatchStateR:FireClient(a.player :: Player, {
			active = s.phase ~= "ended",
			phase = s.phase,
			score = s.score,
			timeLeft = s.timeLeft,
			home = s.teams[1].name,
			away = s.teams[2].name,
			team = a.team,
		})
	end
end

local function stun(a: Agent, t: number)
	a.stunUntil = now() + t
	a.model:SetAttribute("StunUntil", serverTime() + t)
end

local function slow(a: Agent, t: number)
	a.slowUntil = now() + t
	a.model:SetAttribute("SlowUntil", serverTime() + t)
end

-- Formations: each slot's home spot as (depth, lane). depth: 0 = own goal line, 1 = rival goal line.
-- Slot 1 is the striker (takes kick-offs). CPUs without the ball hold these spots, shifted with
-- the ball, so teams keep their shape like real footballers.
local FORMATION = {
	{ { 0.6, 0 } },
	{ { 0.68, -6 }, { 0.36, 8 } },
	{ { 0.72, 0 }, { 0.48, -20 }, { 0.3, 14 } },
	{ { 0.74, 0 }, { 0.52, -22 }, { 0.52, 22 }, { 0.28, 0 } },
}

local function homeSpot(team: number, size: number, slot: number): (number, number)
	local f = FORMATION[math.clamp(size, 1, #FORMATION)]
	local spot = f[math.clamp(slot, 1, #f)]
	local dir = if team == 1 then 1 else -1
	return -dir * A.HalfLength + dir * spot[1] * 2 * A.HalfLength, spot[2]
end

local function teamSize(s: State, team: number): number
	local n = 0
	for _, a in s.agents do
		if a.team == team then
			n += 1
		end
	end
	return n
end

local function placeForKickoff(s: State)
	resetBall(s)
	for _, a in s.agents do
		-- formation spot, pulled back into your own half for kick-off
		local f = FORMATION[math.clamp(teamSize(s, a.team), 1, #FORMATION)]
		local spot = f[math.clamp(a.slot, 1, #f)]
		local off = Vector2.new(math.max(9, (0.5 - spot[1]) * 2 * A.HalfLength * 0.9 + 7), spot[2])
		local side = if a.team == 1 then -1 else 1
		if a.team == s.kickoffTeam and a.slot == 1 then
			off = Vector2.new(2.5, 0) -- kick-off taker stands right behind the ball
		end
		local pos = Vector3.new(side * off.X, A.GroundY + 3, off.Y)
		a.model:PivotTo(CFrame.lookAt(pos, Vector3.new(0, pos.Y, off.Y * 0.3)))
		a.root.AssemblyLinearVelocity = Vector3.zero
	end
	for _, k in s.keepers do
		k.z = 0
		k.targetZ = 0
		k.mode = nil
		k.diveTilt = 0
		k.holdUntil = 0
		k.out = 0
	end
end

local function setFrozen(s: State, frozen: boolean)
	for _, a in s.agents do
		if a.kind == "player" and a.player then
			a.player:SetAttribute("MatchFrozen", frozen)
		elseif frozen then
			a.hum.WalkSpeed = 0
		end
	end
end

-- Before the first kick-off the CPU footballers come out of the tunnel in two lines and run to their spots.
local function walkOut(s: State)
	local row = { 0, 0 }
	for _, a in s.agents do
		if a.kind == "cpu" then
			row[a.team] += 1
			local home = a.root.Position
			local x = if a.team == 1 then -2.5 else 2.5
			local from = Vector3.new(x, home.Y, -A.HalfWidth + 1 + row[a.team] * 3)
			a.model:PivotTo(CFrame.lookAt(from, from + Vector3.new(0, 0, 1)))
			a.hum.WalkSpeed = 22
			a.hum:MoveTo(home)
		end
	end
end

---------------------------------------------------------------- referee
local function makeReferee(s: State): Referee?
	local black = Color3.fromRGB(30, 30, 35)
	local rig = Rigs.make("Referee", black, black, SKINS[math.random(#SKINS)])
	if not rig then
		return nil
	end
	local hum = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	rig:PivotTo(CFrame.lookAt(Vector3.new(0, A.GroundY + 3, -12), Vector3.new(0, A.GroundY + 3, 0)))
	rig.Parent = s.folder
	-- passes through players and the ball, so the referee is never in the way
	setGroup(rig, "FPRef")
	pcall(applyKit, rig, { name = "", primary = black, secondary = black, kit = simpleKit(11, 3, 11, 11) } :: TeamInfo)
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	hum.WalkSpeed = 18
	return { model = rig, hum = hum, root = root, moveAt = 0, busyUntil = 0 }
end

-- Follows play from about 14 studs away, on the side nearer the middle of the pitch.
local function updateReferee(s: State)
	local r = s.referee
	if not r or now() < r.moveAt or now() < r.busyUntil or not r.root.Parent then
		return
	end
	r.moveAt = now() + 0.4
	local bp = ball.Position
	local z = bp.Z + (if bp.Z > 0 then -14 else 14)
	local goal = Vector3.new(math.clamp(bp.X * 0.85, -A.HalfLength + 12, A.HalfLength - 12), r.root.Position.Y, z)
	if (flat(goal) - flat(r.root.Position)).Magnitude > 5 then
		r.hum:MoveTo(goal)
	end
end

local function showCard(s: State, a: Agent, red: boolean)
	fxAll(s, { kind = "Card", red = red, name = a.name })
	local r = s.referee
	if not r or not r.root.Parent then
		return
	end
	r.busyUntil = now() + 2
	r.hum:MoveTo(r.root.Position)
	local look = Vector3.new(a.root.Position.X, r.root.Position.Y, a.root.Position.Z)
	if (look - r.root.Position).Magnitude > 1 then
		r.model:PivotTo(CFrame.lookAt(r.root.Position, look))
	end
	Pose.play(r.model, "Card")
	local hand = (r.model:FindFirstChild("RightHand") or r.model:FindFirstChild("Right Arm")) :: BasePart?
	if hand then
		local card = Instance.new("Part")
		card.Name = "Card"
		card.Size = Vector3.new(0.9, 1.2, 0.1)
		card.Color = if red then Color3.fromRGB(230, 40, 45) else Color3.fromRGB(255, 220, 40)
		card.Material = Enum.Material.Neon
		card.CanCollide = false
		card.CanTouch = false
		card.CanQuery = false
		card.Massless = true
		card.CFrame = hand.CFrame * CFrame.new(0, -(hand.Size.Y / 2 + 0.6), 0)
		local w = Instance.new("WeldConstraint")
		w.Part0 = hand
		w.Part1 = card
		w.Parent = card
		card.Parent = r.model
		task.delay(1.9, function()
			card:Destroy()
		end)
	end
end

-- A tackle from behind can be a foul: the other team keeps the ball and the tackler gets a card.
local function checkFoul(s: State, a: Agent, opp: Agent): boolean
	if s.difficulty == "Guided" or math.random() > M.FoulChance then
		return false
	end
	local from = unitFlat(a.root.Position - opp.root.Position)
	if from:Dot(unitFlat(opp.root.CFrame.LookVector)) > -0.7 then
		return false
	end
	a.yellows += 1
	local red = a.yellows >= 2
	if red then
		a.yellows = 0
	end
	stun(a, if red then M.RedCardStun else M.FoulStun)
	opp.immuneUntil = math.max(opp.immuneUntil, now() + 1.5)
	showCard(s, a, red)
	return true
end

---------------------------------------------------------------- rewards
-- Anti-farm: matches vs the same real player only give rewards a few times per hour.
local pvpHistory: { [string]: { number } } = {}

local function pairKey(a: number, b: number): string
	return if a < b then `{a}_{b}` else `{b}_{a}`
end

local function pvpAllowed(p: Player, s: State, team: number): boolean
	for _, o in humans(s) do
		if o.team ~= team and o.player then
			local key = pairKey(p.UserId, o.player.UserId)
			local list = pvpHistory[key] or {}
			local fresh = {}
			for _, t in list do
				if os.time() - t < 3600 then
					table.insert(fresh, t)
				end
			end
			pvpHistory[key] = fresh
			if #fresh >= Config.PvPRewardsPerHour then
				return false
			end
		end
	end
	return true
end

local function recordPvp(s: State)
	local hs = humans(s)
	for i, x in hs do
		for j = i + 1, #hs do
			local y = hs[j]
			if x.team ~= y.team and x.player and y.player then
				local key = pairKey(x.player.UserId, y.player.UserId)
				pvpHistory[key] = pvpHistory[key] or {}
				table.insert(pvpHistory[key], os.time())
			end
		end
	end
end

local function reward(s: State, a: Agent)
	local p = a.player :: Player
	local d = Data.get(p)
	if not d then
		return
	end
	local my, their = s.score[a.team], s.score[3 - a.team]
	if s.pvp and not pvpAllowed(p, s, a.team) then
		NotifyR:FireClient(p, { text = `Final score {my}-{their}. No rewards: you've played this player a lot this hour.`, kind = "popup" })
		return
	end
	local income = Match.getIncome(p)
	local diff = M.Difficulty[s.difficulty] or M.Difficulty.Easy
	if s.boss and d.Bosses[s.boss.id] then
		diff = M.Difficulty.Hard -- the big boss reward is only for the first win
	end
	local mult = if s.pvp then 1 else diff.cashMult
	local winCash = math.floor(math.max(M.WinMinCash, income * M.WinIncomeSeconds) * mult * Robux.cashMult(p))
	local winTokens = if s.pvp then M.WinTokens else diff.winTokens
	local msg
	d.Goals += my
	if my > their then
		d.Wins += 1
		d.Trophies += M.WinTrophies
		d.Tokens += winTokens
		Data.addCash(p, winCash)
		msg = `🏆 YOU WIN {my}-{their}! +{Format.cash(winCash)}, +{M.WinTrophies} trophies and +{winTokens} 🎟️ Scout Tokens`
	elseif my == their then
		d.Draws += 1
		d.Trophies += M.DrawTrophies
		d.Tokens += M.DrawTokens
		Data.addCash(p, math.floor(winCash / 2))
		msg = `Draw {my}-{their}. +{Format.cash(math.floor(winCash / 2))}, +{M.DrawTrophies} trophy and +{M.DrawTokens} 🎟️`
	else
		d.Losses += 1
		d.Tokens += M.LossTokens
		Data.addCash(p, math.floor(winCash * M.LossShare))
		msg = `You lost {my}-{their}. +{Format.cash(math.floor(winCash * M.LossShare))} and +{M.LossTokens} 🎟️ for playing. Try again!`
	end
	-- a trophy boss: the first win puts the cup in your Trophy Room for good
	local boss = s.boss
	if boss then
		if my > their and not d.Bosses[boss.id] then
			d.Bosses[boss.id] = true
			msg = `🏆 You beat {boss.boss} {my}-{their}! The {boss.cup} is now in your Trophy Room. +{Format.cash(winCash)} and +{winTokens} 🎟️`
			for _, fn in Match.bossWon do
				task.spawn(fn, p)
			end
		elseif my <= their then
			msg = `{boss.boss} keeps the {boss.cup} for now ({my}-{their}). {boss.hint} Try again any time!`
		end
	end
	Data.sync(p)
	NotifyR:FireClient(p, { text = msg, kind = "popup" })
	Track.add(p, "matches")
	if my > their then
		Track.add(p, "wins")
	end
	for _, fn in Match.played do
		task.spawn(fn, p)
	end
end

-- Take a real player out of the match (finished, left, died) and restore them.
-- Club kit: your avatar wears your club colours during a match (restored afterwards)
local kitBackup: { [Model]: { colors: { [BasePart]: Color3 }, hidden: { Instance } } } = {}
-- 3D (layered) clothing would cover the kit, so it is taken off for the match too
local CLOTHING_ACC = {
	[Enum.AccessoryType.Shirt] = true, [Enum.AccessoryType.TShirt] = true, [Enum.AccessoryType.Sweater] = true,
	[Enum.AccessoryType.Jacket] = true, [Enum.AccessoryType.Pants] = true, [Enum.AccessoryType.Shorts] = true,
	[Enum.AccessoryType.DressSkirt] = true,
}
local SHIRT_PARTS = { UpperTorso = true, LowerTorso = true, Torso = true, LeftUpperArm = true, RightUpperArm = true, ["Left Arm"] = true, ["Right Arm"] = true }
local SHORTS_PARTS = { LeftUpperLeg = true, RightUpperLeg = true, ["Left Leg"] = true, ["Right Leg"] = true }
local SOCK_PARTS = { LeftLowerLeg = true, RightLowerLeg = true, LeftFoot = true, RightFoot = true }

removeKit = function(char: Model)
	local b = kitBackup[char]
	if not b then
		return
	end
	kitBackup[char] = nil
	for part, c in b.colors do
		if part.Parent then
			part.Color = c
		end
	end
	for _, inst in b.hidden do
		inst.Parent = char
	end
	for _, part in char:GetChildren() do
		for _, g in part:GetChildren() do
			if g.Name == "FP_KitGui" then
				g:Destroy()
			end
		end
	end
end

-- Dress a character in a team kit. With a designed kit (info.kit) the shirt gets its pattern,
-- crest, number and name; shirtName / shirtNumber override the kit's own (for teammates).
applyKit = function(char: Model, info: TeamInfo, shirtName: string?, shirtNumber: number?)
	if kitBackup[char] then
		-- already wearing a kit (e.g. the fan-shop club kit): take it off and dress again
		removeKit(char)
	end
	local shirtC, shortsC, socksC = info.primary, info.secondary, info.primary
	local kit = info.kit
	if kit then
		local s, _, sh, so = Kit.colors(kit)
		shirtC, shortsC, socksC = s, sh, so
	end
	local b = { colors = {}, hidden = {} }
	for _, inst in char:GetChildren() do
		local clothing3d = inst:IsA("Accessory") and CLOTHING_ACC[(inst :: Accessory).AccessoryType] == true
		if clothing3d or inst:IsA("Shirt") or inst:IsA("Pants") or inst:IsA("ShirtGraphic") or inst:IsA("BodyColors") then
			table.insert(b.hidden, inst)
			inst.Parent = nil
		end
	end
	for _, part in char:GetChildren() do
		if part:IsA("BasePart") then
			local col = if SHIRT_PARTS[part.Name] then shirtC elseif SHORTS_PARTS[part.Name] then shortsC elseif SOCK_PARTS[part.Name] then socksC else nil
			if col then
				b.colors[part] = part.Color
				part.Color = col
			end
		end
	end
	kitBackup[char] = b
	char.Destroying:Connect(function()
		kitBackup[char] = nil
	end)
	if kit then
		local torso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
		if torso then
			local k = table.clone(kit)
			if shirtName then
				k.Player = shirtName
			end
			if shirtNumber then
				k.Number = shirtNumber
			end
			for _, side in { "front", "back" } do
				local sg = Instance.new("SurfaceGui")
				sg.Name = "FP_KitGui"
				sg.Face = if side == "front" then Enum.NormalId.Front else Enum.NormalId.Back
				sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				sg.PixelsPerStud = 60
				sg.LightInfluence = 0.7
				sg.Adornee = torso
				Kit.draw(sg, k, side, info.crest)
				sg.Parent = torso
			end
		end
	end
end

local function releasePlayer(a: Agent, delayHome: number)
	local p = a.player
	for _, c in a.conns do
		c:Disconnect()
	end
	a.conns = {}
	if not p then
		return
	end
	if p.Character then
		removeKit(p.Character)
		for _, fn in Match.released do
			task.spawn(fn, p)
		end
		setGroup(p.Character, "Default")
		p.Character:SetAttribute("StunUntil", nil)
		p.Character:SetAttribute("SlowUntil", nil)
		p.Character:SetAttribute("BoostUntil", nil)
	end
	p:SetAttribute("InMatch", nil)
	p:SetAttribute("MatchTeam", nil)
	p:SetAttribute("MatchFrozen", nil)
	p:SetAttribute("PowerReadyAt", nil)
	MatchStateR:FireClient(p, { active = false })
	if p.Parent then
		task.delay(delayHome, function()
			if p.Parent and not p:GetAttribute("InMatch") then
				Match.teleportHome(p)
			end
		end)
	end
end

local tryStart: () -> ()

local function finish(s: State, reason: string?)
	if s.phase == "ended" then
		return
	end
	s.phase = "ended"
	if reason == nil then
		for _, a in humans(s) do
			reward(s, a)
		end
		if s.pvp then
			recordPvp(s)
		end
	end
	for _, a in s.agents do
		if a.kind == "player" then
			releasePlayer(a, if reason then 0 else 2)
		end
	end
	s.folder:Destroy()
	resetBall(s)
	ball.Parent = nil
	state = nil
	World.setScreen(s.teams[1].name, s.teams[2].name, s.score, 0, "ended")
	task.delay(2.5, tryStart)
end

-- A real player leaves mid-match: a CPU takes their place so the others can finish.
local function replaceWithCpu(s: State, a: Agent)
	if s.owner == a then
		setOwner(s, nil)
	end
	local lastPos = a.root and a.root.Parent and a.root.Position or Vector3.new(0, A.GroundY + 3, 0)
	releasePlayer(a, 0)
	local cpu = makeCpuAgent(s, a.team, a.slot, "Sub " .. a.name, M.Difficulty.Medium.walk)
	local i = table.find(s.agents, a)
	if i then
		table.remove(s.agents, i)
	end
	if cpu and s.phase ~= "ended" then
		cpu.model:PivotTo(CFrame.new(lastPos))
		table.insert(s.agents, cpu)
	end
	if #humans(s) == 0 then
		finish(s, "empty")
	else
		notifyAll(s, { text = `{a.name} left — a substitute comes on.`, kind = "info" })
	end
end

---------------------------------------------------------------- start
local function topSquadNames(p: Player, n: number): { string }
	local d = Data.get(p)
	local out = {}
	if d then
		-- your starting XI, strikers first (they play up front in small matches)
		local starters = Lineup.split(d.Squad, d.Starters, d.Formation)
		local list = {}
		for i = #starters, 1, -1 do
			table.insert(list, starters[i])
		end
		for _, f in list do
			local def = Config.FootballerById[f.id]
			if def then
				table.insert(out, def.name)
				if #out >= n then
					break
				end
			end
		end
	end
	while #out < n do
		table.insert(out, `Academy Kid {#out + 1}`)
	end
	return out
end

-- Made-up footballers for the CPU club, never the same ones as in your team.
local function rivalNames(s: State, n: number): { string }
	local used: { [string]: boolean } = {}
	for _, a in s.agents do
		used[a.name] = true
	end
	local pool = {}
	for _, def in Config.FootballerById do
		if not used[def.name] then
			table.insert(pool, def.name)
		end
	end
	local out = {}
	for _ = 1, n do
		if #pool == 0 then
			break
		end
		table.insert(out, table.remove(pool, math.random(#pool)) :: string)
	end
	while #out < n do
		table.insert(out, `Rival {#out + 1}`)
	end
	return out
end

local function clubInfo(p: Player): TeamInfo
	local d = Data.get(p)
	local primary = Config.ClubColors[d and d.Club.Primary or 1] or Config.ClubColors[1]
	local secondary = Config.ClubColors[d and d.Club.Secondary or 10] or Config.ClubColors[10]
	local kit = d and Kits.active(d)
	if kit then
		-- team colours follow the kit, so the pitch markers and scoreboard match the shirts
		primary, secondary = Kit.colors(kit)
	end
	return {
		name = (p:GetAttribute("ClubName") :: string?) or (p.DisplayName .. "'s Club"),
		primary = primary,
		secondary = secondary,
		kit = kit,
		crest = d and Kits.crestOf(d),
	}
end

-- In PvP, the away club changes to another of its kits when both shirts are the same colour.
local function avoidClash(teams: { TeamInfo }, away: Player)
	local a, b = teams[1].kit, teams[2].kit
	local d = Data.get(away)
	if not a or not b or not d or a.Shirt ~= b.Shirt then
		return
	end
	for _, k in d.Kits do
		if k.Shirt ~= a.Shirt then
			teams[2].kit = k
			teams[2].primary, teams[2].secondary = Kit.colors(k)
			return
		end
	end
end

local function playable(p: Player): boolean
	if not p.Parent or p:GetAttribute("InMatch") or not Data.isLoaded(p) then
		return false
	end
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0 and char:FindFirstChild("HumanoidRootPart") ~= nil
end

local function startSpec(spec: Spec): boolean
	local size = math.clamp(spec.size, 1, #FORMATION)
	local teamsP: { { Player } } = { {}, {} }
	for t = 1, 2 do
		for _, p in spec.teams[t] or {} do
			if playable(p) and #teamsP[t] < size then
				table.insert(teamsP[t], p)
			end
		end
	end
	if #teamsP[1] == 0 and #teamsP[2] > 0 then
		teamsP = { teamsP[2], {} }
	end
	if #teamsP[1] == 0 then
		return false
	end
	if spec.mode == "challenge" and #teamsP[2] == 0 then
		NotifyR:FireClient(teamsP[1][1], { text = "Your opponent isn't available any more.", kind = "error" })
		return false
	end
	local pvp = #teamsP[2] > 0

	local maxTrophies = 0
	for t = 1, 2 do
		for _, p in teamsP[t] do
			local d = Data.get(p)
			maxTrophies = math.max(maxTrophies, d and d.Trophies or 0)
		end
	end
	local chosen = if spec.difficulty and M.Difficulty[spec.difficulty] then spec.difficulty else nil
	local firstEver = false
	if not pvp and #teamsP[1] == 1 then
		local d0 = Data.get(teamsP[1][1])
		firstEver = d0 ~= nil and d0.Wins + d0.Draws + d0.Losses == 0
	end
	local boss: Config.BossDef? = if spec.boss and not pvp then Config.Bosses[spec.boss] else nil
	local difficulty = if pvp then "Medium" elseif boss then boss.difficulty elseif firstEver then "Guided" elseif chosen then chosen elseif maxTrophies < 9 then "Easy" elseif maxTrophies < 30 then "Medium" else "Hard"
	local diff = M.Difficulty[difficulty]
	local rival = Config.RivalClubs[math.random(#Config.RivalClubs)]
	if boss then
		rival = { name = boss.name, primary = boss.primary, secondary = boss.secondary }
	end

	local teams: { TeamInfo } = {}
	for t = 1, 2 do
		if #teamsP[t] > 0 then
			teams[t] = clubInfo(teamsP[t][1])
		else
			local shirt, trim = nearestColor(rival.primary), nearestColor(rival.secondary)
			local mine = teams[1] and teams[1].kit
			local primary, secondary = rival.primary, rival.secondary
			if mine and mine.Shirt == shirt then
				-- same shirt colour as yours: they play in their away colours
				shirt, trim = trim, shirt
				primary, secondary = secondary, primary
			end
			teams[t] = { name = rival.name, primary = primary, secondary = secondary, kit = simpleKit(shirt, trim, trim, shirt, #rival.name % #Kit.Patterns + 1) }
		end
	end
	if pvp and #teamsP[2] > 0 then
		avoidClash(teams, teamsP[2][1])
	end
	if pvp and teams[1].name == teams[2].name then
		teams[2] = { name = teams[2].name .. " B", primary = teams[2].primary, secondary = teams[2].secondary }
	end

	local folder = Instance.new("Folder")
	folder.Name = "MatchActors"
	folder.Parent = workspace

	local s: State = {
		phase = "countdown",
		phaseEnd = now() + M.WalkOut + M.Countdown,
		timeLeft = M.Duration,
		kickoffTeam = 1,
		score = { 0, 0 },
		agents = {},
		teams = teams,
		keepers = {},
		difficulty = difficulty,
		pvp = pvp,
		owner = nil,
		ownerFarFor = 0,
		lastKicker = nil,
		lastKickAt = 0,
		shotId = 0,
		powerShotId = -1,
		powerShotPenalty = 0,
		curve = nil,
		cpuWakeAt = 0,
		folder = folder,
		startedWith = {},
		referee = nil,
		boss = boss,
	}
	state = s

	for t = 1, 2 do
		local slot = 0
		for _, p in teamsP[t] do
			slot += 1
			local char = p.Character :: Model
			setGroup(char, "FPChars")
			-- the club owner wears their own name/number; teammates from other clubs get theirs
			if p == teamsP[t][1] then
				applyKit(char, teams[t])
			else
				applyKit(char, teams[t], p.DisplayName, slot + 1)
			end
			local a = newAgent("player", "P" .. p.UserId, p.DisplayName, char, t, slot, p)
			table.insert(s.agents, a)
			table.insert(s.startedWith, p)
		end
		-- CPU fill: teammates of real players are your best footballers
		local need = size - slot
		local names = if #teamsP[t] > 0 then topSquadNames(teamsP[t][1], need) elseif boss then { boss.boss } else rivalNames(s, need)
		for i = 1, need do
			slot += 1
			local name = names[i]
			local walk = if #teamsP[t] > 0 then math.max(diff.walk, M.Difficulty.Medium.walk) else diff.walk
			local cpu = makeCpuAgent(s, t, slot, name, walk)
			if not cpu then
				folder:Destroy()
				state = nil
				for _, p in s.startedWith do
					NotifyR:FireClient(p, { text = "Couldn't start the match, try again.", kind = "error" })
				end
				return false
			end
			if boss and t == 2 and i == 1 then
				markBoss(cpu, boss)
			end
			table.insert(s.agents, cpu)
		end
	end

	-- keepers: real-player teams get the friendly keeper vs CPU; PvP keepers are equal
	for t = 1, 2 do
		local chance = if pvp then M.Difficulty.Medium.keeperSave elseif #teamsP[t] > 0 then M.OwnKeeperSave else diff.keeperSave
		local k = makeKeeper(s, t, chance)
		if k then
			table.insert(s.keepers, k)
		end
	end

	ball.Parent = workspace
	for _, a in s.agents do
		if a.player then
			a.player:SetAttribute("InMatch", true)
			a.player:SetAttribute("MatchTeam", a.team)
			a.player:SetAttribute("PowerReadyAt", 0)
			local pd = Data.get(a.player)
			a.player:SetAttribute("GamesPlayed", if pd then pd.Wins + pd.Draws + pd.Losses else 0)
		end
	end
	placeForKickoff(s)
	setFrozen(s, true)
	s.referee = makeReferee(s)
	walkOut(s)
	sendState(s)
	task.delay(M.WalkOut, function()
		if state == s and s.phase == "countdown" then
			fxAll(s, { kind = "Countdown", seconds = M.Countdown })
		end
	end)
	local label = `{size}v{size}`
	for _, a in humans(s) do
		local opp = teams[3 - a.team].name
		NotifyR:FireClient(a.player :: Player, { text = if boss then `👑 BOSS: {boss.boss}! {boss.hint}` else `{label} vs {opp}{if pvp then "" else ` ({difficulty})`}!`, kind = "info" })
		FxR:FireClient(a.player :: Player, { kind = "WalkOut", home = teams[1].name, away = teams[2].name, homeColor = teams[1].primary, awayColor = teams[2].primary })
	end

	-- a real player who dies or leaves is replaced by a substitute
	for _, a in humans(s) do
		local p = a.player :: Player
		table.insert(a.conns, a.hum.Died:Connect(function()
			if state == s and table.find(s.agents, a) then
				replaceWithCpu(s, a)
			end
		end))
		table.insert(a.conns, p.AncestryChanged:Connect(function()
			if not p.Parent and state == s and table.find(s.agents, a) then
				replaceWithCpu(s, a)
			end
		end))
	end
	return true
end

---------------------------------------------------------------- lobby: queues, invites
local pending: { Spec } = {} -- matches waiting for the arena
type Group = { players: { Player }, since: number } -- one player, or two mates
local quick: { [number]: { Group } } = { [1] = {}, [2] = {}, [3] = {}, [4] = {} }
local invites: { [Player]: { kind: "challenge" | "team", from: Player, size: number, expires: number } } = {}
local mates: { [Player]: Player } = {} -- two players who teamed up (kept in both directions)

local function inPending(p: Player): number?
	for i, spec in pending do
		for _, list in spec.teams do
			if table.find(list, p) then
				return i
			end
		end
	end
	return nil
end

local function inQuick(p: Player): number?
	for size, q in quick do
		for _, e in q do
			if table.find(e.players, p) then
				return size
			end
		end
	end
	return nil
end

local function removeFromQueues(p: Player)
	for _, q in quick do
		for i = #q, 1, -1 do
			local j = table.find(q[i].players, p)
			if j then
				table.remove(q[i].players, j)
				if #q[i].players == 0 then
					table.remove(q, i)
				end
			end
		end
	end
	for i = #pending, 1, -1 do
		for _, list in pending[i].teams do
			local j = table.find(list, p)
			if j then
				table.remove(list, j)
			end
		end
		if #pending[i].teams[1] == 0 and #pending[i].teams[2] == 0 then
			table.remove(pending, i)
		end
	end
end

local function sendLobby(p: Player)
	if not p.Parent then
		return
	end
	local size = inQuick(p)
	local msg: any = {}
	if size then
		local since = 0
		for _, e in quick[size] do
			if table.find(e.players, p) then
				since = e.since
			end
		end
		msg = { queued = "quick", size = size, since = since, fillAt = since + Config.QuickFillSeconds }
	else
		local i = inPending(p)
		if i then
			msg = { queued = "arena", size = pending[i].size, position = i }
		end
	end
	LobbyStateR:FireClient(p, msg)
end

local function busy(p: Player): boolean
	return p:GetAttribute("InMatch") == true or inQuick(p) ~= nil or inPending(p) ~= nil
end

---------------------------------------------------------------- mates: two players who play on the same team
local function setMates(a: Player, b: Player?)
	local old = mates[a]
	if old then
		mates[old] = nil
		old:SetAttribute("Mate", nil)
	end
	mates[a] = nil
	a:SetAttribute("Mate", nil)
	if b then
		mates[a] = b
		mates[b] = a
		a:SetAttribute("Mate", b.UserId)
		b:SetAttribute("Mate", a.UserId)
	end
end

-- True when both are waiting for the same match on the same team.
local function waitingTogether(a: Player, b: Player): boolean
	for _, q in quick do
		for _, g in q do
			if table.find(g.players, a) and table.find(g.players, b) then
				return true
			end
		end
	end
	for _, spec in pending do
		for _, list in spec.teams do
			if table.find(list, a) and table.find(list, b) then
				return true
			end
		end
	end
	return false
end

-- The player plus their mate, when the mode has room for two and the mate is free.
local function party(p: Player, size: number): { Player }
	local mate = mates[p]
	if not mate or size < 2 then
		return { p }
	end
	if busy(mate) or not Data.isLoaded(mate) then
		NotifyR:FireClient(p, { text = `{mate.DisplayName} is busy, so you're playing without them this time.`, kind = "info" })
		return { p }
	end
	NotifyR:FireClient(mate, { text = `👫 {p.DisplayName} picked a {size}v{size}: you're on the same team!`, kind = "buy" })
	return { p, mate }
end

local function enqueue(spec: Spec)
	table.insert(pending, spec)
	for _, list in spec.teams do
		for _, p in list do
			sendLobby(p)
		end
	end
	tryStart()
	if #pending > 0 and pending[#pending] == spec then
		for _, list in spec.teams do
			for _, p in list do
				NotifyR:FireClient(p, { text = `Arena busy — you are #{#pending} in line`, kind = "info" })
			end
		end
	end
end

tryStart = function()
	while not state and #pending > 0 do
		local spec = table.remove(pending, 1) :: Spec
		local ok, err = pcall(startSpec, spec)
		if not ok then
			warn("[Match] failed to start:", err)
			if state then
				finish(state, "error")
			end
			for _, list in spec.teams do
				for _, p in list do
					NotifyR:FireClient(p, { text = "Couldn't start the match, try again.", kind = "error" })
				end
			end
		end
		for _, list in spec.teams do
			for _, p in list do
				sendLobby(p)
			end
		end
	end
	for _, spec in pending do
		for _, list in spec.teams do
			for _, p in list do
				sendLobby(p)
			end
		end
	end
end

-- Build matches from the Quick Match queues.
local function matchmake()
	local t = serverTime()
	for size, q in quick do
		for i = #q, 1, -1 do
			local g = q[i].players
			for j = #g, 1, -1 do
				if not g[j].Parent then
					table.remove(g, j)
				end
			end
			if #g == 0 then
				table.remove(q, i)
			end
		end
		if #q == 0 then
			continue
		end
		local sizes = {}
		for i, g in q do
			sizes[i] = #g.players
		end
		local side, a, b = Teams.split(sizes, size)
		local waited = t - q[1].since
		local go = a + b == 2 * size -- both teams full
			or (a > 0 and b > 0 and waited >= Config.QuickFillSeconds)
			or (a > 0 and waited >= Config.QuickFillSeconds * 2) -- nobody else around: play the CPU
		if go then
			local spec: Spec = { mode = "quick", size = size, teams = { {}, {} } }
			local waiting: { Group } = {}
			for i, g in q do
				if side[i] > 0 then
					for _, p in g.players do
						table.insert(spec.teams[side[i]], p)
					end
				else
					table.insert(waiting, g)
				end
			end
			quick[size] = waiting -- set before enqueue, which looks at the queues
			enqueue(spec)
		end
	end
	-- expire invites
	for target, inv in invites do
		if t > inv.expires or not target.Parent or not inv.from.Parent then
			invites[target] = nil
			if target.Parent then
				LobbyStateR:FireClient(target, { inviteCancelled = true })
				sendLobby(target)
			end
		end
	end
end

local function onLobby(player: Player, msg: any)
	if type(msg) ~= "table" or not RateLimit.allow(player, "Lobby", 3, 5) then
		return
	end
	local action = msg.action
	local size = if type(msg.size) == "number" then math.clamp(math.floor(msg.size), 1, #FORMATION) else 1
	if action == "cancel" then
		local mate = mates[player]
		local mateToo = mate ~= nil and waitingTogether(player, mate)
		removeFromQueues(player)
		sendLobby(player)
		if mate and mateToo then
			removeFromQueues(mate)
			sendLobby(mate)
			NotifyR:FireClient(mate, { text = `{player.DisplayName} cancelled the match.`, kind = "info" })
		end
		return
	elseif action == "leaveTeam" then
		local mate = mates[player]
		if mate then
			if busy(player) then
				NotifyR:FireClient(player, { text = "Finish or cancel your match first.", kind = "error" })
				return
			end
			setMates(player, nil)
			NotifyR:FireClient(mate, { text = `{player.DisplayName} left your team.`, kind = "info" })
		end
		return
	elseif action == "respond" then
		local inv = invites[player]
		invites[player] = nil
		if not inv then
			return
		end
		if msg.accept ~= true then
			NotifyR:FireClient(inv.from, { text = `{player.DisplayName} declined your {if inv.kind == "team" then "team-up" else "challenge"}.`, kind = "info" })
			return
		end
		if inv.kind == "team" then
			if not inv.from.Parent or mates[player] or mates[inv.from] then
				NotifyR:FireClient(player, { text = "That team-up isn't available any more.", kind = "error" })
				return
			end
			setMates(inv.from, player)
			for _, p in { inv.from, player } do
				NotifyR:FireClient(p, { text = `👫 You're a team with {(mates[p] :: Player).DisplayName}! Pick 2v2 or bigger to play together.`, kind = "buy" })
			end
			return
		end
		if busy(player) or busy(inv.from) or not inv.from.Parent then
			NotifyR:FireClient(player, { text = "That challenge isn't available any more.", kind = "error" })
			return
		end
		enqueue({ mode = "challenge", size = inv.size, teams = if mates[player] == inv.from
			then { { inv.from }, { player } } -- mates playing each other
			else { party(inv.from, inv.size), party(player, inv.size) } })
		return
	end
	if action == "surrender" then
		local s = state
		if not s or s.phase == "ended" then
			return
		end
		for _, a in s.agents do
			if a.player == player then
				NotifyR:FireClient(player, { text = "🏳️ You surrendered. No rewards this time.", kind = "popup" })
				if #humans(s) > 1 then
					replaceWithCpu(s, a)
				else
					finish(s, "surrender")
				end
				return
			end
		end
		return
	end
	if busy(player) then
		NotifyR:FireClient(player, { text = "You're already in a match or queue.", kind = "error" })
		return
	end
	if not Data.isLoaded(player) then
		return
	end
	if action == "cpu" then
		local dif = if msg.difficulty == "Easy" or msg.difficulty == "Medium" or msg.difficulty == "Hard" then msg.difficulty else nil
		enqueue({ mode = "cpu", size = size, teams = { party(player, size), {} }, difficulty = dif })
	elseif action == "quick" then
		local group = party(player, size)
		table.insert(quick[size], { players = group, since = serverTime() })
		for _, p in group do
			sendLobby(p)
		end
		NotifyR:FireClient(player, { text = `Looking for {size}v{size} players... CPU fills empty spots after {Config.QuickFillSeconds}s`, kind = "info" })
	elseif action == "challenge" then
		local target = if type(msg.userId) == "number" then Players:GetPlayerByUserId(msg.userId) else nil
		if not target or target == player then
			return
		end
		if busy(target) or invites[target] then
			NotifyR:FireClient(player, { text = `{target.DisplayName} is busy right now.`, kind = "error" })
			return
		end
		invites[target] = { kind = "challenge", from = player, size = size, expires = serverTime() + Config.InviteSeconds }
		LobbyStateR:FireClient(target, {
			invite = { fromId = player.UserId, fromName = player.DisplayName, club = (player:GetAttribute("ClubName") :: string?) or "", size = size, expires = serverTime() + Config.InviteSeconds },
		})
		NotifyR:FireClient(player, { text = `Challenge sent to {target.DisplayName}!`, kind = "info" })
	elseif action == "team" then
		local target = if type(msg.userId) == "number" then Players:GetPlayerByUserId(msg.userId) else nil
		if not target or target == player then
			return
		end
		if mates[player] then
			NotifyR:FireClient(player, { text = "You already have a mate. Leave that team first.", kind = "error" })
			return
		end
		if mates[target] or busy(target) or invites[target] or not Data.isLoaded(target) then
			NotifyR:FireClient(player, { text = `{target.DisplayName} can't team up right now.`, kind = "error" })
			return
		end
		local expires = serverTime() + Config.InviteSeconds
		invites[target] = { kind = "team", from = player, size = 2, expires = expires }
		LobbyStateR:FireClient(target, {
			invite = { team = true, fromId = player.UserId, fromName = player.DisplayName, club = (player:GetAttribute("ClubName") :: string?) or "", size = 2, expires = expires },
		})
		NotifyR:FireClient(player, { text = `Team-up sent to {target.DisplayName}!`, kind = "info" })
	end
end

-- Match pad on your plot: quick 1v1 vs CPU.
function Match.request(player: Player)
	if busy(player) then
		return
	end
	print(`[Match] request from {player.Name}`)
	enqueue({ mode = "cpu", size = 1, teams = { { player }, {} } })
end

-- Trophy Room: play a boss for its cup. Always 1v1, and each boss opens the next one.
function Match.requestBoss(player: Player, id: string)
	local boss = Config.Bosses[id]
	local d = Data.get(player)
	if not boss or not d then
		return
	end
	if not d.Owned.TrophyRoom then
		NotifyR:FireClient(player, { text = "Build your own Trophy Room to play the bosses.", kind = "error" })
		return
	end
	if busy(player) then
		NotifyR:FireClient(player, { text = "You're already in a match or queue.", kind = "error" })
		return
	end
	for _, other in Config.Bosses do
		if other.order == boss.order - 1 and not d.Bosses[other.id] then
			NotifyR:FireClient(player, { text = `🔒 Beat {other.boss} first to face {boss.boss}.`, kind = "error" })
			return
		end
	end
	enqueue({ mode = "cpu", size = 1, teams = { { player }, {} }, boss = id })
end

---------------------------------------------------------------- per-frame logic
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

local function cpuPass(s: State, a: Agent, mate: Agent)
	local to = mate.root.Position + flat(mate.root.AssemblyLinearVelocity) * 0.4
	local dist = (flat(to) - flat(a.root.Position)).Magnitude
	local speed = math.clamp(dist * 1.5 + 22, 35, 85)
	applyKick(s, a, unitFlat(to - a.root.Position) * speed + Vector3.new(0, 3, 0), nil)
end

local function nearestOpponent(s: State, a: Agent): (Agent?, number)
	local best, bd = nil, math.huge
	for _, o in s.agents do
		if o.team ~= a.team then
			local d = (flat(o.root.Position) - flat(a.root.Position)).Magnitude
			if d < bd then
				best, bd = o, d
			end
		end
	end
	return best, bd
end

-- The CPU on this team closest to the opponent carrying the ball: it presses them.
local function presserFor(s: State, team: number): Agent?
	local carrier = s.owner
	if not carrier or carrier.team == team then
		return nil
	end
	local cp = flat(carrier.root.Position)
	local best, bd = nil, math.huge
	for _, a in s.agents do
		if a.team == team and a.kind == "cpu" and not isStunned(a) then
			local d = (flat(a.root.Position) - cp).Magnitude
			if d < bd then
				best, bd = a, d
			end
		end
	end
	return best
end

-- The CPU on this team that should chase a loose ball (nil if a real teammate is closer).
local function chaserFor(s: State, team: number): Agent?
	if s.owner then
		return presserFor(s, team)
	end
	local bp = flat(ball.Position)
	local bestCpu, bc = nil, math.huge
	local bestHuman = math.huge
	for _, a in s.agents do
		if a.team == team and not isStunned(a) then
			local d = (flat(a.root.Position) - bp).Magnitude
			if a.kind == "cpu" and d < bc then
				bestCpu, bc = a, d
			elseif a.kind == "player" then
				bestHuman = math.min(bestHuman, d)
			end
		end
	end
	if bestHuman < bc then
		return nil
	end
	return bestCpu
end

local function cpuTryTackle(s: State, a: Agent, dt: number)
	local opp = s.owner
	if not opp or opp.team == a.team or now() < a.tackleReadyAt then
		return
	end
	local dist = (flat(opp.root.Position) - flat(a.root.Position)).Magnitude
	local diff = M.Difficulty[if a.walk > M.Difficulty[s.difficulty].walk then "Medium" else s.difficulty]
	if dist < 6.5 and math.random() < diff.tacklePerSec * dt then
		a.tackleReadyAt = now() + M.TackleCooldown * 1.5
		Pose.play(a.model, "Tackle")
		if now() < opp.immuneUntil then
			fx(opp, { kind = "Dodge" })
		elseif not checkFoul(s, a, opp) then
			setOwner(s, a)
			stun(opp, M.StunTime * 0.8)
			fxAll(s, { kind = "SlideFx", from = a.root.Position, to = opp.root.Position })
			fx(opp, { kind = "Tackled" })
		end
	end
end

local function updateCpu(s: State, a: Agent, dt: number, chasers: { [number]: Agent? })
	local stunned = isStunned(a)
	local speed = if stunned then 0 else a.walk * (if now() < a.slowUntil then 0.55 else 1)
	if a.hum.WalkSpeed ~= speed then
		a.hum.WalkSpeed = speed
	end
	if stunned or now() < s.cpuWakeAt then
		return
	end
	local diff = M.Difficulty[s.difficulty]
	local p = a.root.Position
	local dir = if a.team == 1 then 1 else -1
	local owner = s.owner
	if owner == a then
		local gx = goalX(a.team)
		if math.abs(gx - p.X) < diff.shootRange and now() > a.kickReadyAt then
			cpuKick(s, a)
			return
		end
		local opp, od = nearestOpponent(s, a)
		if now() > a.aiThinkAt then
			a.aiThinkAt = now() + 0.6
			a.aiWeave = (math.random() * 2 - 1) * 14
			-- pressured: pass to a teammate who is further forward
			if opp and od < 8 and now() > a.kickReadyAt then
				for _, m in s.agents do
					if m ~= a and m.team == a.team and (m.root.Position.X - p.X) * dir > 2 and math.random() < 0.6 then
						cpuPass(s, a, m)
						return
					end
				end
			end
		end
		local target = Vector3.new(gx, p.Y, math.clamp(a.aiWeave, -A.HalfWidth + 4, A.HalfWidth - 4))
		if opp then
			local away = flat(p - opp.root.Position)
			if away.Magnitude < 10 and away.Magnitude > 0.01 then
				target += away.Unit * 10
			end
		end
		a.hum:MoveTo(target)
	elseif owner and owner.team == a.team then
		-- in possession: hold your lane and push up into space ahead of the carrier
		local hx, hz = homeSpot(a.team, teamSize(s, a.team), a.slot)
		local cx = owner.root.Position.X
		local tx = math.max(hx * dir + 14, cx * dir + (if a.slot == 1 then 16 else 4)) * dir
		tx = math.clamp(tx, -A.HalfLength + 8, A.HalfLength - 8)
		local tz = hz + owner.root.Position.Z * 0.25 + math.sin(now() * 0.8 + a.slot) * 4
		a.hum:MoveTo(Vector3.new(tx, p.Y, math.clamp(tz, -A.HalfWidth + 4, A.HalfWidth - 4)))
	elseif chasers[a.team] == a then
		if owner then
			-- press the carrier: aim just in front of them, on the side of our goal
			local cp = owner.root.Position
			local toGoal = unitFlat(Vector3.new(ownGoalX(a.team), 0, 0) - cp)
			a.hum:MoveTo(Vector3.new(cp.X, p.Y, cp.Z) + toGoal * 2.5 + flat(owner.root.AssemblyLinearVelocity) * 0.2)
		else
			local bp = ball.Position
			local lead = flat(ball.AssemblyLinearVelocity) * 0.25
			a.hum:MoveTo(Vector3.new(bp.X, p.Y, bp.Z) + lead)
		end
		cpuTryTackle(s, a, dt)
	else
		-- hold the formation, sliding with the ball (drop back when the rival has it)
		local bp = ball.Position
		local hx, hz = homeSpot(a.team, teamSize(s, a.team), a.slot)
		local tx = hx + (bp.X - hx) * 0.35 - (if owner then dir * 8 else 0)
		tx = math.clamp(tx, -A.HalfLength + 6, A.HalfLength - 6)
		local tz = hz + (bp.Z - hz) * 0.35
		a.hum:MoveTo(Vector3.new(tx, p.Y, math.clamp(tz, -A.HalfWidth + 4, A.HalfWidth - 4)))
		cpuTryTackle(s, a, dt)
	end
end

local function updateKeeper(s: State, k: Keeper, dt: number)
	-- keeper of team 1 defends x = -L, team 2 defends x = +L
	local side = if k.team == 1 then -1 else 1
	local bp = ball.Position
	-- an opponent dribbling into the box: come off the line, close them down, try to grab the ball
	local carrier = s.owner
	local rush = 0
	if carrier and carrier.team ~= k.team and carrier.root and now() >= k.holdUntil then
		local cp = carrier.root.Position
		local fromLine = math.abs(side * A.KeeperX - cp.X)
		if fromLine < 24 and math.abs(cp.Z) < A.GoalHalfWidth + 10 then
			rush = math.clamp(24 - fromLine, 0, 10)
			k.targetZ = math.clamp(cp.Z, -A.GoalHalfWidth - 2, A.GoalHalfWidth + 2)
			k.mode = nil
		end
	end
	k.out += (rush - k.out) * math.min(1, dt * 4)
	local kx = side * (A.KeeperX - k.out)
	if carrier and carrier.team ~= k.team and carrier.root and now() >= k.grabTryAt and now() >= k.holdUntil then
		local d = (Vector3.new(carrier.root.Position.X, 0, carrier.root.Position.Z) - Vector3.new(kx, 0, k.z)).Magnitude
		if d < (if now() < k.giantUntil then 7.5 else 5) then
			k.grabTryAt = now() + 0.7
			if now() >= carrier.immuneUntil and math.random() < 0.7 then
				setOwner(s, nil)
				k.holdUntil = now() + 1.0
				ball.Anchored = true
				s.curve = nil
				fxAll(s, { kind = "Save", team = k.team })
			end
		end
	end
	local bv = ball.AssemblyLinearVelocity
	local giant = now() < k.giantUntil
	local reach = if giant then 7.5 else 4.5
	local y = A.GroundY + (if giant then 4.6 else 3)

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
					if s.powerShotId == s.shotId then
						chance -= s.powerShotPenalty
					end
					chance = math.clamp(chance, 0.05, 0.85)
					if giant then
						chance = math.max(chance, 0.85)
					end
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
		if not k.mode and rush == 0 then
			k.targetZ = math.clamp(bp.Z * 0.45, -A.GoalHalfWidth + 2, A.GoalHalfWidth - 2)
		end
		local speed = if k.mode then 38 elseif rush > 0 then 22 else 16
		local dz = k.targetZ - k.z
		k.z += math.clamp(dz, -speed * dt, speed * dt)
		local diving = k.mode ~= nil and math.abs(dz) > 1.5
		k.diveTilt += ((if diving then math.sign(dz) else 0) - k.diveTilt) * math.min(1, dt * 10)

		-- save / catch
		local kpos = Vector3.new(kx, y, k.z)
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
				s.curve = nil
				fxAll(s, { kind = "Save", team = k.team })
			end
		end
		local tiltCF = CFrame.Angles(0, 0, -k.diveTilt * 1.1 * side)
		k.root.CFrame = CFrame.lookAt(kpos, kpos + Vector3.new(-side, 0, 0)) * tiltCF
		return
	end
	local kpos = Vector3.new(kx, y, k.z)
	k.root.CFrame = CFrame.lookAt(kpos, kpos + Vector3.new(-side, 0, 0))
end

local function onGoal(s: State, scoringTeam: number)
	s.score[scoringTeam] += 1
	s.kickoffTeam = if scoringTeam == 1 then 2 else 1
	s.phase = "goal"
	s.phaseEnd = now() + M.GoalPause
	setOwner(s, nil)
	ballFire.Enabled = false
	s.curve = nil
	-- the scorer celebrates (own goals don't count)
	local scorer = s.lastKicker
	if scorer and (scorer.team ~= scoringTeam or not scorer.root.Parent) then
		scorer = nil
	end
	fxAll(s, { kind = "Goal", team = scoringTeam, pos = ball.Position, scorer = scorer and scorer.name })
	if scorer and scorer.player then
		Track.add(scorer.player, "goals")
	end
	if scorer and scorer.kind == "player" then
		fx(scorer, { kind = "Celebrate" }) -- each player picks their own celebration
	elseif scorer then
		local slide = math.random() < 0.6
		local look = unitFlat(scorer.root.CFrame.LookVector)
		scorer.hum.WalkSpeed = if slide then 20 else 15
		scorer.hum:MoveTo(scorer.root.Position + look * (if slide then 14 else 26))
		Pose.play(scorer.model, if slide then "KneeSlide" else "Airplane")
	end
	sendState(s)
end

local lastStateSend = 0
local lastLobbyTick = 0
local function step(dt: number)
	local t = now()
	if t - lastLobbyTick > 0.5 then
		lastLobbyTick = t
		matchmake()
		tryStart()
	end
	local s = state
	if not s then
		return
	end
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
			if s.timeLeft <= 0 or s.score[1] >= M.GoalsToWin or s.score[2] >= M.GoalsToWin then
				finish(s)
				return
			end
			placeForKickoff(s)
			setFrozen(s, true)
			s.phase = "countdown"
			s.phaseEnd = t + 2
			fxAll(s, { kind = "Countdown", seconds = 2 })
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
		local best, bd = nil, math.huge
		for _, a in s.agents do
			if not isStunned(a) and not (s.lastKicker == a and t - s.lastKickAt < 0.35) and not (a.kind == "cpu" and t < s.cpuWakeAt) then
				local d = (flat(ball.Position) - flat(a.root.Position)).Magnitude
				local range = if a.kind == "cpu" then 3.4 else 3.0
				if d < range and d < bd and ball.Position.Y < A.GroundY + 4 then
					best, bd = a, d
				end
			end
		end
		if best then
			setOwner(s, best)
		end
	end

	-- curve shot: bend the ball toward its target
	local c = s.curve
	if c then
		if c.shotId ~= s.shotId or t > c.untilT or s.owner then
			s.curve = nil
		else
			local v = ball.AssemblyLinearVelocity
			local h = flat(v)
			local desired = unitFlat(c.target - ball.Position) * h.Magnitude
			local nh = h:Lerp(desired, math.min(1, dt * 2.6))
			ball.AssemblyLinearVelocity = Vector3.new(nh.X, v.Y, nh.Z)
		end
	end

	local chasers = { chaserFor(s, 1), chaserFor(s, 2) }
	for _, a in s.agents do
		if a.kind == "cpu" then
			updateCpu(s, a, dt, chasers)
		end
	end
	for _, k in s.keepers do
		updateKeeper(s, k, dt)
	end
	updateReferee(s)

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
	if not s then
		return nil, nil
	end
	for _, a in s.agents do
		if a.player == player then
			return s, a
		end
	end
	return nil, nil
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
	-- boots: stronger shots, and special boots add an effect to strong shots
	local boot, _, _, bootShot = Boots.of(player)
	local train = player:GetAttribute("TrainShot")
	local shotBonus = bootShot + (if type(train) == "number" then math.clamp(train, 0, 40) else 0)
	local maxSpeed = M.MaxKickSpeed * (1 + shotBonus / 100)
	vel *= 1 + shotBonus / 100
	if vel.Magnitude > maxSpeed then
		vel = vel.Unit * maxSpeed
	end
	if not canTouchBall(s, a, 8) then
		return
	end
	applyKick(s, a, vel, pos)
	if boot.special and vel.Magnitude > M.MaxKickSpeed * 0.6 then
		s.powerShotId = s.shotId
		if boot.special == "Fire" then
			s.powerShotPenalty = 0.15
			ballFire.Enabled = true
			task.delay(1.2, function()
				ballFire.Enabled = false
			end)
		elseif boot.special == "Lightning" then
			s.powerShotPenalty = 0.2
			ball.AssemblyLinearVelocity *= 1.12
			fxAll(s, { kind = "Dash", from = a.root.Position, to = a.root.Position + vel.Unit * 14 })
		elseif boot.special == "Ice" then
			s.powerShotPenalty = 0.3
			for _, k in s.keepers do
				if k.team ~= a.team then
					fxAll(s, { kind = "Ice", pos = k.root.Position })
				end
			end
		end
	end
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

-- Steal the ball from an opponent carrier in range. Returns the victim when it worked.
local function tryTackle(s: State, a: Agent, range: number, isPower: boolean?): (boolean, Agent?)
	local opp = s.owner
	if not opp or opp.team == a.team then
		return false, nil
	end
	if (flat(opp.root.Position) - flat(a.root.Position)).Magnitude > range then
		return false, nil
	end
	if now() < opp.immuneUntil then
		fx(a, { kind = "Dodge" })
		return false, opp
	end
	if a.kind == "cpu" then
		Pose.play(a.model, "Tackle") -- players pose themselves on their own client
	end
	if not isPower and checkFoul(s, a, opp) then
		return false, opp
	end
	stun(opp, M.StunTime)
	setOwner(s, a)
	fxAll(s, { kind = "SlideFx", from = a.root.Position, to = opp.root.Position })
	fx(a, { kind = "TackleWin" })
	if a.player then
		Track.add(a.player, "tackles")
	end
	fx(opp, { kind = "Tackled" })
	return true, opp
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
	tryTackle(s, a, M.TackleRange)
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
	fxAll(s, { kind = "SpinFx", pos = a.root.Position })
end

---------------------------------------------------------------- powers
local function setCooldown(a: Agent, cd: number)
	a.powerReadyAt = now() + cd
	if a.player then
		a.player:SetAttribute("PowerReadyAt", serverTime() + cd)
	end
end

local function powerShot(s: State, a: Agent, def: Config.PowerDef, vel: any, pos: any): boolean
	if not Net.isVector3(vel) or (pos ~= nil and not Net.isVector3(pos)) then
		return false
	end
	if not canTouchBall(s, a, 8) then
		return false
	end
	local maxSpeed = def.maxSpeed or 150
	if vel.Magnitude > maxSpeed then
		vel = vel.Unit * maxSpeed
	end
	if def.id == "CurveShot" then
		-- start the shot swinging outward, then bend it back in toward goal
		local bpos = if pos and (pos - a.root.Position).Magnitude < 8 then pos else ball.Position
		local outward = if bpos.Z >= 0 then 1 else -1
		local h = flat(vel)
		local best = h
		local bestZ = -math.huge
		for _, ang in { 0.55, -0.55 } do
			local r = CFrame.Angles(0, ang, 0):VectorToWorldSpace(h)
			if r.Z * outward > bestZ then
				best, bestZ = r, r.Z * outward
			end
		end
		applyKick(s, a, Vector3.new(best.X, vel.Y, best.Z), pos)
		local targetZ = math.clamp(-bpos.Z * 0.3, -A.GoalHalfWidth + 2.5, A.GoalHalfWidth - 2.5)
		s.curve = { shotId = s.shotId, untilT = now() + 1.6, target = Vector3.new(goalX(a.team), bpos.Y, targetZ) }
		fxAll(s, { kind = "Curve" })
	else
		applyKick(s, a, vel, pos)
		ballFire.Enabled = true
		local id = s.shotId
		task.delay(1.6, function()
			if s.shotId == id then
				ballFire.Enabled = false
			end
		end)
		fx(a, { kind = "FireShot" })
	end
	s.powerShotId = s.shotId
	s.powerShotPenalty = def.keeperPenalty or 0
	return true
end

local function onPower(player: Player, vel: any, pos: any)
	if not RateLimit.allow(player, "Power", 2, 2) then
		return
	end
	local s, a = agentFor(player)
	if not s or not a or s.phase ~= "play" or isStunned(a) or now() < a.powerReadyAt then
		return
	end
	local d = Data.get(player)
	local id = d and d.Equipped
	local def = id and Config.Powers[id]
	if not d or not def or not d.Powers[def.id] then
		return
	end
	local level = math.clamp(d.Powers[def.id], 1, def.maxLevel)
	local cd = Config.powerCooldown(def.id, level)
	local used = false

	if def.needsBall then
		used = powerShot(s, a, def, vel, pos)
	elseif def.id == "LightningDash" then
		local look = unitFlat(a.root.CFrame.LookVector)
		local from = a.root.Position
		local dist = (def.distance or 18) + (level - 1)
		local to = from + look * dist
		to = Vector3.new(math.clamp(to.X, -A.HalfLength + 3, A.HalfLength - 3), from.Y, math.clamp(to.Z, -A.HalfWidth + 3, A.HalfWidth - 3))
		a.model:PivotTo(CFrame.lookAt(to, to + look))
		a.immuneUntil = now() + 0.5
		if s.owner == a then
			ball.CFrame = CFrame.new(flat(to) + look * 2.6 + Vector3.new(0, A.GroundY + A.BallRadius, 0))
		end
		fxAll(s, { kind = "Dash", from = from, to = to })
		used = true
	elseif def.id == "IceTackle" then
		local range = (def.range or 14) + (level - 1) * 0.5
		local _, victim = tryTackle(s, a, range, true)
		if victim then
			slow(victim, def.duration or 2)
			fxAll(s, { kind = "Ice", pos = victim.root.Position })
			used = true
		else
			NotifyR:FireClient(player, { text = "❄️ No ball carrier in range!", kind = "error" })
			setCooldown(a, 1.5)
			return
		end
	elseif def.id == "MagnetControl" then
		local range = (def.range or 30) + (level - 1) * 2
		if s.owner == nil and not ball.Anchored and (flat(ball.Position) - flat(a.root.Position)).Magnitude <= range then
			fxAll(s, { kind = "Magnet", from = ball.Position, to = a.root.Position })
			ball.CFrame = CFrame.new(flat(a.root.Position) + unitFlat(a.root.CFrame.LookVector) * 2.6 + Vector3.new(0, A.GroundY + A.BallRadius, 0))
			ball.AssemblyLinearVelocity = Vector3.zero
			s.curve = nil
			setOwner(s, a)
			used = true
		else
			NotifyR:FireClient(player, { text = "🧲 No loose ball nearby!", kind = "error" })
			setCooldown(a, 1.5)
			return
		end
	elseif def.id == "TornadoDribble" then
		local dur = (def.duration or 1.5) + (level - 1) * 0.1
		a.immuneUntil = now() + dur
		a.boostUntil = now() + dur
		a.model:SetAttribute("BoostUntil", serverTime() + dur)
		fxAll(s, { kind = "Tornado", model = a.model, duration = dur })
		used = true
	elseif def.id == "SpeedBurst" then
		-- the client runs faster while BoostUntil lasts (Controls.luau)
		local dur = (def.duration or 3) + (level - 1) * 0.3
		a.boostUntil = now() + dur
		a.model:SetAttribute("BoostUntil", serverTime() + dur)
		fxAll(s, { kind = "Burst", model = a.model, duration = dur })
		used = true
	elseif def.id == "GiantKeeper" then
		for _, k in s.keepers do
			if k.team == a.team then
				local dur = (def.duration or 4) + (level - 1) * 0.25
				k.giantUntil = now() + dur
				pcall(function()
					k.model:ScaleTo(1.6)
				end)
				task.delay(dur, function()
					if k.model.Parent and now() >= k.giantUntil then
						pcall(function()
							k.model:ScaleTo(1)
						end)
					end
				end)
				fxAll(s, { kind = "Giant", team = a.team })
				used = true
			end
		end
	end
	if used then
		setCooldown(a, cd)
		Track.add(player, "powers")
	end
end

function Match.init(deps: { getIncome: (Player) -> number, teleportHome: (Player) -> () })
	Match.getIncome = deps.getIncome
	Match.teleportHome = deps.teleportHome
	PhysicsService:RegisterCollisionGroup("FPBall")
	PhysicsService:RegisterCollisionGroup("FPChars")
	PhysicsService:CollisionGroupSetCollidable("FPBall", "FPChars", false)
	PhysicsService:RegisterCollisionGroup("FPRef")
	PhysicsService:CollisionGroupSetCollidable("FPRef", "FPChars", false)
	PhysicsService:CollisionGroupSetCollidable("FPRef", "FPBall", false)
	Rigs.prefetch()
	makeBall()
	ball.Parent = nil
	Net.event("Kick").OnServerEvent:Connect(onKick)
	Net.event("Claim").OnServerEvent:Connect(onClaim)
	Net.event("Tackle").OnServerEvent:Connect(onTackle)
	Net.event("Dribble").OnServerEvent:Connect(onDribble)
	Net.event("Power").OnServerEvent:Connect(onPower)
	Net.event("Lobby").OnServerEvent:Connect(onLobby)
	Players.PlayerRemoving:Connect(function(p)
		removeFromQueues(p)
		invites[p] = nil
		local mate = mates[p]
		if mate then
			setMates(p, nil)
			NotifyR:FireClient(mate, { text = `{p.DisplayName} left the game, so your team is over.`, kind = "info" })
		end
	end)
	RunService.Heartbeat:Connect(step)
end

Match.applyKit = applyKit
Match.clubInfo = clubInfo
Match.removeKit = removeKit

return Match
