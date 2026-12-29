--!strict
-- Makes every computer player really run, walk and stand, on your own screen (nothing to replicate).
-- The legs and arms are moved by code from how far the player actually travelled, so they can't glide:
-- no animation has to load, and the velocity Roblox reports for server-owned bodies is not needed.
-- One-off moves the server asks for (tackle, kick, celebration...) arrive as the "Pose" attribute; while
-- one plays, the Pose module has the body to itself.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Gait = require(ReplicatedStorage.Shared.Gait)
local Pose = require(ReplicatedStorage.Shared.Pose)

local NpcAnim = {}

local FAR = 260 -- further from the camera than this: not animated
local TELEPORT = 90 -- studs per second: faster than this was a jump to another place, not a run

type Npc = { root: BasePart, joints: { [string]: any }, last: Vector3, speed: number, phase: number, clock: number }
local npcs: { [Model]: Npc } = {}

local function findJoints(model: Model): { [string]: any }
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationConstraint") or d:IsA("Motor6D") then
			local logical = Pose.logicalName(d.Name)
			if logical then
				out[logical] = d
			end
		end
	end
	return out
end

local function load(model: Model)
	if npcs[model] then
		return
	end
	local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not root or not model.Parent then
		return
	end
	npcs[model] = {
		root = root, joints = findJoints(model), last = root.Position, speed = 0,
		phase = math.random() * math.pi * 2, clock = math.random() * 10,
	}
	local seen = model:GetAttribute("Pose")
	model:GetAttributeChangedSignal("Pose"):Connect(function()
		local v = model:GetAttribute("Pose")
		if v ~= seen and type(v) == "string" then
			seen = v
			Pose.play(model, string.match(v, "^%a+") or "")
		end
	end)
end

local function step(dt: number)
	if dt <= 0 then
		return
	end
	local eye = workspace.CurrentCamera.CFrame.Position
	for model, npc in npcs do
		local pos = npc.root.Position
		local move = Vector3.new(pos.X - npc.last.X, 0, pos.Z - npc.last.Z)
		npc.last = pos
		local now = move.Magnitude / dt
		if now > TELEPORT then
			now, move = 0, Vector3.zero
		end
		-- positions from the server arrive in small steps: smooth them
		npc.speed += (now - npc.speed) * math.min(1, dt * 9)
		npc.clock += dt
		local back = move:Dot(npc.root.CFrame.LookVector) < -0.3 * move.Magnitude
		npc.phase = (npc.phase + Gait.advance(npc.speed, dt) * (if back then -1 else 1)) % (math.pi * 2)
		if (pos - eye).Magnitude > FAR or Pose.isPlaying(model) then
			continue
		end
		if next(npc.joints) == nil then
			npc.joints = findJoints(model) -- the body arrived after its root
		end
		for name, offset in Gait.offsets(npc.speed, npc.phase, npc.clock) do
			local j = npc.joints[name]
			if j then
				j.Transform = offset
			end
		end
	end
end

function NpcAnim.init()
	for _, m in CollectionService:GetTagged("FP_Npc") do
		task.spawn(load, m :: Model)
	end
	CollectionService:GetInstanceAddedSignal("FP_Npc"):Connect(function(m)
		load(m :: Model)
	end)
	CollectionService:GetInstanceRemovedSignal("FP_Npc"):Connect(function(m)
		npcs[m :: Model] = nil
	end)
	RunService.PreSimulation:Connect(step)
end

return NpcAnim
