--!strict
-- Makes every computer player really run, walk and stand, on your own screen (nothing to replicate).
-- Uses Roblox's default character animations. One-off moves the server asks for (tackle, kick,
-- celebration...) arrive as the "Pose" attribute and are layered on top by the Pose module.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Pose = require(ReplicatedStorage.Shared.Pose)

local NpcAnim = {}

local IDS = {
	R15 = { Idle = 507766666, Walk = 507777826, Run = 507767714 },
	R6 = { Idle = 180435571, Walk = 180426354, Run = 180426354 },
}
local RUN_FROM = 9 -- studs per second: slower than this is a walk
local FAR = 260 -- further from the camera than this: not animated

type Npc = { root: BasePart, tracks: { [string]: AnimationTrack }, now: string }
local npcs: { [Model]: Npc } = {}

local function load(model: Model)
	if npcs[model] then
		return
	end
	local hum = model:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = model:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local animator = hum and hum:WaitForChild("Animator", 10) :: Animator?
	if not hum or not root or not animator or not model.Parent then
		return
	end
	local tracks: { [string]: AnimationTrack } = {}
	for name, id in IDS[if hum.RigType == Enum.HumanoidRigType.R6 then "R6" else "R15"] do
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. id
		local ok, track = pcall(animator.LoadAnimation, animator, a)
		if ok and track then
			track.Looped = true
			track.Priority = if name == "Idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Movement
			tracks[name] = track
		end
	end
	npcs[model] = { root = root, tracks = tracks, now = "" }
	local seen = model:GetAttribute("Pose")
	model:GetAttributeChangedSignal("Pose"):Connect(function()
		local v = model:GetAttribute("Pose")
		if v ~= seen and type(v) == "string" then
			seen = v
			Pose.play(model, string.match(v, "^%a+") or "")
		end
	end)
end

local function set(npc: Npc, name: string)
	if npc.now == name then
		return
	end
	local old, new = npc.tracks[npc.now], npc.tracks[name]
	if old then
		old:Stop(0.15)
	end
	if new then
		new:Play(0.15)
	end
	npc.now = name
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
	local wait = 0
	RunService.Heartbeat:Connect(function(dt)
		wait -= dt
		if wait > 0 then
			return
		end
		wait = 0.08
		local eye = workspace.CurrentCamera.CFrame.Position
		for _, npc in npcs do
			if (npc.root.Position - eye).Magnitude > FAR then
				set(npc, "")
				continue
			end
			local v = npc.root.AssemblyLinearVelocity
			local speed = math.sqrt(v.X * v.X + v.Z * v.Z)
			if speed < 0.8 then
				set(npc, "Idle")
			else
				local name = if speed < RUN_FROM then "Walk" else "Run"
				set(npc, name)
				local track = npc.tracks[name]
				if track then
					-- legs keep pace with the ground: the run is made for 16 studs/s, the walk for 8
					track:AdjustSpeed(math.clamp(speed / (if name == "Run" then 16 else 8), 0.4, 1.9))
				end
			end
		end
	end)
end

return NpcAnim
