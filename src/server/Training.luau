--!strict
-- The training ground at the back of the club: a youth player dribbling through the cones, another one
-- shooting at the practice goal, and a coach. They appear when Training Cones / Practice Goals are built.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Pose = require(ReplicatedStorage.Shared.Pose)
local Data = require(script.Parent.Data)
local Match = require(script.Parent.Match)
local Props = require(script.Parent.Props)
local Rigs = require(script.Parent.Rigs)

local Training = {}

-- Plot-local positions; keep in step with Builders.Cones and Builders.PracticeGoals.
local CONE_X, CONE_Z0, CONE_STEP, CONES = -36, -98, 4, 7
local SHOOT_FROM = Vector3.new(-55, 3, -76.5)
local GOAL = Vector3.new(-66.5, 1.4, -78)

local SKINS = { Color3.fromRGB(255, 220, 180), Color3.fromRGB(230, 180, 130), Color3.fromRGB(180, 120, 80), Color3.fromRGB(120, 80, 50) }

-- A football that is only moved by code.
function Training.ball(parent: Instance, cf: CFrame): Model
	local ball = Props.make("pitch/SoccerBall", cf, 1.6, false)
	if not ball then
		local b = Instance.new("Part")
		b.Shape = Enum.PartType.Ball
		b.Size = Vector3.new(1.6, 1.6, 1.6)
		b.Color = Color3.new(1, 1, 1)
		b.Anchored = true
		b.CFrame = cf
		ball = Instance.new("Model")
		b.Parent = ball
		;(ball :: Model).PrimaryPart = b
	end
	local m = ball :: Model
	m.Name = "TrainingBall"
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
		end
	end
	m.Parent = parent
	return m
end

-- Move a ball model with a tween (it rolls on the way).
function Training.roll(ball: Model, to: CFrame, time: number)
	local v = Instance.new("CFrameValue")
	v.Value = ball:GetPivot()
	v.Changed:Connect(function(cf)
		if ball.Parent then
			ball:PivotTo(cf)
		end
	end)
	local tw = TweenService:Create(v, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = to })
	tw.Completed:Connect(function()
		v:Destroy()
	end)
	tw:Play()
end

local function trainee(player: Player, folder: Folder, name: string, number: number, at: CFrame): (Model?, Humanoid?, BasePart?)
	local grey = Color3.fromRGB(120, 120, 130)
	local rig = Rigs.make(name, grey, grey, SKINS[number % #SKINS + 1])
	if not rig then
		return nil, nil, nil
	end
	if not folder.Parent then
		rig:Destroy()
		return nil, nil, nil
	end
	pcall(Match.applyKit, rig, Match.clubInfo(player), "", number)
	local hum = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	rig:PivotTo(at)
	rig.Parent = folder
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	return rig, hum, root
end

local function slalom(player: Player, folder: Folder, origin: CFrame)
	local start = origin * CFrame.new(CONE_X + 3, 3, CONE_Z0 - 1)
	local rig, hum, root = trainee(player, folder, "Academy Dribbler", 17, start)
	if not rig or not hum or not root then
		return
	end
	hum.WalkSpeed = 11
	local ball = Training.ball(folder, start)
	-- the ball stays just in front of the feet
	task.spawn(function()
		local spin = 0
		while folder.Parent and rig.Parent and ball.Parent do
			local moving = root.AssemblyLinearVelocity.Magnitude > 2
			if moving then
				spin += 0.35
			end
			ball:PivotTo(CFrame.new((root.CFrame * CFrame.new(0, -2.2, -2)).Position) * root.CFrame.Rotation * CFrame.Angles(-spin, 0, 0))
			task.wait(0.05)
		end
	end)
	local forward = true
	while folder.Parent and rig.Parent do
		for k = 0, CONES do
			local i = if forward then k else CONES - k
			local side = if i % 2 == 0 then 3 else -3
			local goal = (origin * CFrame.new(CONE_X + side, 3, CONE_Z0 + (i - 0.5) * CONE_STEP)).Position
			hum:MoveTo(goal)
			local t0 = os.clock()
			while folder.Parent and os.clock() - t0 < 2.5 do
				local d = goal - root.Position
				if Vector3.new(d.X, 0, d.Z).Magnitude < 1.6 then
					break
				end
				task.wait(0.08)
			end
			if not folder.Parent then
				return
			end
		end
		forward = not forward
		Pose.play(rig, "Dribble")
		task.wait(1)
	end
end

local function shooting(player: Player, folder: Folder, origin: CFrame)
	local spot = (origin * CFrame.new(SHOOT_FROM)).Position
	local goal = (origin * CFrame.new(GOAL)).Position
	local flatGoal = Vector3.new(goal.X, spot.Y, goal.Z)
	local face = CFrame.lookAt(spot, flatGoal)
	local rig, hum, root = trainee(player, folder, "Academy Shooter", 19, face)
	if not rig or not hum or not root then
		return
	end
	local rest = CFrame.new((face * CFrame.new(0.4, -2.2, -2.2)).Position)
	local ball = Training.ball(folder, rest)
	local rng = Random.new()
	while folder.Parent and rig.Parent do
		hum:MoveTo(spot)
		task.wait(1.6)
		if not folder.Parent then
			return
		end
		rig:PivotTo(CFrame.lookAt(root.Position, Vector3.new(goal.X, root.Position.Y, goal.Z)))
		Pose.play(rig, "Kick")
		task.wait(0.2)
		local scored = rng:NextNumber() < 0.75
		local off = if scored then rng:NextNumber(-2.5, 2.5) else (if rng:NextNumber() < 0.5 then -6 else 6)
		local target = (origin * CFrame.new(GOAL + Vector3.new(0, rng:NextNumber(-0.4, 1.6), off))).Position
		Training.roll(ball, CFrame.new(target) * CFrame.Angles(6, 0, 0), 0.4)
		task.wait(0.6)
		if scored and rng:NextNumber() < 0.4 then
			Pose.play(rig, "Airplane")
		end
		task.wait(1.8)
		if ball.Parent then
			Training.roll(ball, rest, 0.9)
		end
		task.wait(1)
	end
end

local function coach(folder: Folder, origin: CFrame, primary: Color3)
	local dark = Color3.fromRGB(40, 42, 52)
	local rig = Rigs.make("Coach", primary, dark, SKINS[2])
	if not rig then
		return
	end
	if not folder.Parent then
		rig:Destroy()
		return
	end
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored = true
	local from = (origin * CFrame.new(-28.5, 3, -86)).Position
	rig:PivotTo(CFrame.lookAt(from, (origin * CFrame.new(CONE_X, 3, -86)).Position))
	rig.Parent = folder
	while folder.Parent and rig.Parent do
		task.wait(5 + math.random() * 4)
		Pose.play(rig, "Card") -- points up and shouts instructions
	end
end

-- Runs until `folder` is destroyed (the club was rebuilt or the player left).
function Training.run(player: Player, folder: Folder, origin: CFrame, primary: Color3)
	task.spawn(function()
		local cones, goals = false, false
		while folder.Parent and not (cones and goals) do
			local d = Data.get(player)
			if not d then
				return
			end
			if d.Owned.Cones and not cones then
				cones = true
				task.spawn(slalom, player, folder, origin)
				task.spawn(coach, folder, origin, primary)
			end
			if d.Owned.PracticeGoals and not goals then
				goals = true
				task.spawn(shooting, player, folder, origin)
			end
			task.wait(2)
		end
	end)
end

return Training
