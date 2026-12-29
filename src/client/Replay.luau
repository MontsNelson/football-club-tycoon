--!strict
-- Goal replay: the last seconds before a goal again, in slow motion, from a TV camera beside the goal.
-- Only on this player's screen. Players and ball are recorded all match long (positions only); after a
-- goal, still copies act the move out while the real ones are hidden. It always ends before the next
-- kick-off (Config.Match.GoalPause), and Skip ends it straight away.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local W = require(script.Parent.Widgets)

local player = Players.LocalPlayer
local A = Config.Arena
local R = Config.Replay

local Replay = {}

type Actor = { parts: { BasePart }, checkAt: number }
type Shot = { t: number, cf: { [Instance]: { CFrame } } }

local actors: { [Instance]: Actor } = {}
local frames: { Shot } = {}
local recording = true
local stopNow: (() -> ())? = nil
local run = 0 -- counts goals, so an old replay can never start late

---------------------------------------------------------------- recording
local function partsOf(inst: Instance): { BasePart }
	local out: { BasePart } = {}
	if inst:IsA("BasePart") then
		table.insert(out, inst)
	end
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

local function cast(): { Instance }
	local out: { Instance } = {}
	local ball = workspace:FindFirstChild("Ball")
	if ball then
		table.insert(out, ball)
	end
	local folder = workspace:FindFirstChild("MatchActors")
	if folder then
		for _, m in folder:GetChildren() do
			if m:IsA("Model") then
				table.insert(out, m)
			end
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character and p:GetAttribute("InMatch") == true then
			table.insert(out, p.Character)
		end
	end
	return out
end

local function record(now: number)
	local cf: { [Instance]: { CFrame } } = {}
	for _, inst in cast() do
		local a = actors[inst]
		if not a or now > a.checkAt then
			-- look again now and then: a kit or hair can arrive a moment after the player
			-- (only add new parts at the end, so earlier pictures still match the list)
			local list: { BasePart } = if a then a.parts else {}
			for _, p in partsOf(inst) do
				if not table.find(list, p) then
					table.insert(list, p)
				end
			end
			a = { parts = list, checkAt = now + 1.5 }
			actors[inst] = a
		end
		local list: { CFrame } = table.create(#a.parts) :: any
		for i, p in a.parts do
			list[i] = p.CFrame
		end
		cf[inst] = list
	end
	table.insert(frames, { t = now, cf = cf })
	while #frames > 0 and now - frames[1].t > R.Seconds + R.After + 0.5 do
		table.remove(frames, 1)
	end
end

local function clear()
	table.clear(frames)
	table.clear(actors)
end

---------------------------------------------------------------- copies
type Ghost = { source: Instance, parts: { BasePart }, index: { number } }

-- A still copy of a player or the ball. Every part is loose and anchored, so it can be put anywhere.
local function copy(source: Instance, parts: { BasePart }, parent: Instance): Ghost?
	for i, p in parts do
		p:SetAttribute("ReplayPart", i)
	end
	local was = source.Archivable
	source.Archivable = true
	local ok, clone = pcall(source.Clone, source)
	source.Archivable = was
	if not ok or not clone then
		return nil
	end
	local g: Ghost = { source = source, parts = {}, index = {} }
	local all = clone:GetDescendants()
	table.insert(all, clone)
	for _, d in all do
		CollectionService:RemoveTag(d, "FP_Npc") -- NpcAnim must not animate the copy
		if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") or d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("Highlight") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("Humanoid") then
			d.RequiresNeck = false
			d.BreakJointsOnDeath = false
			d.EvaluateStateMachine = false
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.LocalTransparencyModifier = 0
			local i = d:GetAttribute("ReplayPart")
			if type(i) == "number" then
				table.insert(g.parts, d)
				table.insert(g.index, i)
			end
		end
	end
	clone.Name = "ReplayCopy"
	clone.Parent = parent
	return g
end

---------------------------------------------------------------- playing
local function overlay(scorer: string?, onSkip: () -> ()): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "Replay"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 40
	for _, y in { 0, 1 } do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0, y)
		bar.Position = UDim2.fromScale(0, y)
		bar.Size = UDim2.fromScale(1, 0.1)
		bar.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
		bar.BorderSizePixel = 0
		bar.Parent = gui
	end
	local tag = W.text(gui, "🔴 REPLAY", UDim2.new(0.2, 40, 0.07, 0), UDim2.new(0.03, 0, 0.115, 0), Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
	tag.TextStrokeTransparency = 0.3
	if scorer then
		W.text(gui, `⚽ {scorer}`, UDim2.fromScale(0.6, 0.065), UDim2.fromScale(0.2, 0.917), Color3.fromRGB(255, 230, 80))
	end
	local skip = W.button(gui, "Skip ▶▶", UDim2.fromOffset(120, 44), UDim2.new(0.97, -120, 0.88, -52), W.BLUE)
	W.stroke(skip, 2)
	skip.Activated:Connect(function()
		onSkip()
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

local function play(goalAt: number, scorer: string?, goalX: number)
	local shown = table.clone(frames)
	while #shown > 0 and goalAt - shown[1].t > R.Seconds do
		table.remove(shown, 1)
	end
	if #shown < 8 then
		return
	end
	local first, last = shown[1].t, shown[#shown].t
	local cam = workspace.CurrentCamera
	local folder = Instance.new("Folder")
	folder.Name = "ReplayCast"
	folder.Parent = workspace

	-- copies of everybody who is in the last picture
	local ghosts: { Ghost } = {}
	local ballList: { [Instance]: boolean } = {}
	for inst in shown[#shown].cf do
		local a = actors[inst]
		if a and inst.Parent then
			local g = copy(inst, a.parts, folder)
			if g then
				table.insert(ghosts, g)
				ballList[inst] = inst.Name == "Ball"
			end
		end
	end

	-- hide the real ones, and remember what to switch back on
	local hidden: { BasePart } = {}
	local decals: { Decal } = {}
	local off: { any } = {}
	for _, g in ghosts do
		local all = g.source:GetDescendants()
		table.insert(all, g.source)
		for _, d in all do
			if d:IsA("BasePart") then
				table.insert(hidden, d)
			elseif d:IsA("Decal") then
				table.insert(decals, d)
			elseif (d:IsA("LayerCollector") or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Fire") or d:IsA("Highlight")) and (d :: any).Enabled then
				(d :: any).Enabled = false
				table.insert(off, d)
			end
		end
	end
	-- the arrows and markers of the match guide would float over nobody
	for _, holder in { workspace:FindFirstChild("FP_MatchGuide"), player.PlayerGui:FindFirstChild("FP_MatchGuideGuis") } do
		for _, d in holder:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(hidden, d)
			elseif (d:IsA("LayerCollector") or d:IsA("Beam")) and (d :: any).Enabled then
				(d :: any).Enabled = false
				table.insert(off, d)
			end
		end
	end
	local hud = player.PlayerGui:FindFirstChild("HUD")
	local hudOn = hud ~= nil and hud:IsA("ScreenGui") and hud.Enabled
	if hud and hud:IsA("ScreenGui") then
		hud.Enabled = false
	end

	local conn: RBXScriptConnection? = nil
	local gui: ScreenGui? = nil
	local ended = false
	local fov = 70
	local function stop()
		if ended then
			return
		end
		ended = true
		stopNow = nil
		if conn then
			conn:Disconnect()
		end
		if gui then
			gui:Destroy()
		end
		folder:Destroy()
		for _, p in hidden do
			p.LocalTransparencyModifier = 0
		end
		for _, d in decals do
			d.LocalTransparencyModifier = 0
		end
		for _, d in off do
			d.Enabled = true
		end
		if hud and hud:IsA("ScreenGui") then
			hud.Enabled = hudOn
		end
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = fov
	end
	stopNow = stop
	gui = overlay(scorer, stop)

	-- the camera stands on the side the attack came from
	local ball = workspace:FindFirstChild("Ball")
	local startZ = 1
	if ball and shown[1].cf[ball] and shown[1].cf[ball][1] then
		startZ = shown[1].cf[ball][1].Position.Z
	end
	local side = if startZ >= 0 then 1 else -1
	local s = if goalX > 0 then 1 else -1
	local eye = Vector3.new(s * (A.HalfLength - 15), A.GroundY + 6.5, side * 27)
	local look = Vector3.new(s * A.HalfLength, A.GroundY + 3, 0)
	cam.CameraType = Enum.CameraType.Scriptable

	local clock, i = first, 1
	conn = RunService.RenderStepped:Connect(function(dt)
		clock += dt * R.Speed
		if clock >= last then
			stop()
			return
		end
		while i < #shown - 1 and shown[i + 1].t <= clock do
			i += 1
		end
		local f0, f1 = shown[i], shown[i + 1]
		local k = math.clamp((clock - f0.t) / math.max(1e-3, f1.t - f0.t), 0, 1)
		local parts: { BasePart }, cfs: { CFrame } = {}, {}
		for _, g in ghosts do
			local c0, c1 = f0.cf[g.source], f1.cf[g.source] or f0.cf[g.source]
			if not c0 then
				continue
			end
			for n, p in g.parts do
				local a, b = c0[g.index[n]], c1[g.index[n]]
				if a and b then
					table.insert(parts, p)
					table.insert(cfs, a:Lerp(b, k))
				end
			end
			if ballList[g.source] and c0[1] and c1[1] then
				look = look:Lerp(c0[1].Position:Lerp(c1[1].Position, k), math.min(1, dt * 7))
			end
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		for _, p in hidden do
			p.LocalTransparencyModifier = 1
		end
		for _, d in decals do
			d.LocalTransparencyModifier = 1
		end
		local done = (clock - first) / math.max(0.1, last - first)
		cam.CFrame = CFrame.lookAt(eye + Vector3.new(s * 5 * done, -1.5 * done, -side * 5 * done), look)
		cam.FieldOfView = 58 - 12 * done
	end)
end

-- Called when the server says a goal went in.
function Replay.goal(scorer: string?, pos: Vector3?)
	run += 1
	local mine = run
	if not Config.Replay.On or not pos then
		return
	end
	local at = os.clock()
	task.delay(R.After, function()
		if mine ~= run then
			return
		end
		recording = false
		task.wait(R.Wait - R.After)
		if mine == run and player:GetAttribute("InMatch") == true then
			local ok, err = pcall(play, at, scorer, pos.X)
			if not ok then
				warn("[Replay]", err)
				Replay.stop()
			end
		end
	end)
end

-- Ends a replay (kick-off, end of the match) and starts recording again.
function Replay.stop()
	run += 1
	if stopNow then
		stopNow()
	end
	clear()
	recording = true
end

function Replay.init()
	local nextAt = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if not recording or now < nextAt or player:GetAttribute("InMatch") ~= true then
			return
		end
		nextAt = now + 1 / R.Rate
		record(now)
	end)
	player:GetAttributeChangedSignal("InMatch"):Connect(Replay.stop)
end

return Replay
