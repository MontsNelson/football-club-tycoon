--!strict
-- Procedural body poses for dribble and slide tackle (no uploaded animations needed).
-- Works on R15 rigs with AnimationConstraint joints and on classic Motor6D rigs (R15 or R6 fallback).
-- Each joint's Transform is written in a PreSimulation handler, as Roblox recommends for poses,
-- so the pose layers on top of the Animator's frame and never accumulates.
-- Joint transforms do not replicate, so on the server play() only marks the rig (attribute "Pose") and
-- every client plays it on its own screen (NpcAnim). Your own avatar is posed by your client.

local RunService = game:GetService("RunService")

local Pose = {}

type Joint = AnimationConstraint | Motor6D

-- logical joint name -> real joint names (R15 AnimationConstraint / Motor6D, then R6 fallback)
local JOINT_NAMES: { [string]: { string } } = {
	Root = { "Root", "RootJoint" },
	Waist = { "Waist" },
	Neck = { "Neck" },
	LeftShoulder = { "LeftShoulder", "Left Shoulder" },
	RightShoulder = { "RightShoulder", "Right Shoulder" },
	LeftElbow = { "LeftElbow" },
	RightElbow = { "RightElbow" },
	LeftHip = { "LeftHip", "Left Hip" },
	RightHip = { "RightHip", "Right Hip" },
	LeftKnee = { "LeftKnee" },
	RightKnee = { "RightKnee" },
}

local DURATION: { [string]: number } = {
	Dribble = 0.5, -- quick 360 spin
	Tornado = 1.4, -- Tornado Dribble power: two spins with arms out
	Kick = 0.5, -- shot or pass: leg back, then through the ball
	KneeSlide = 1.8, -- goal celebration: sliding on the knees, arms wide
	Airplane = 2.2, -- goal celebration: arms out, leaning from side to side
	Card = 1.8, -- referee holding up a card
	Tackle = 0.55, -- slide tackle: lean back, right leg stretched forward
}

local function easeOutQuad(t: number): number
	return 1 - (1 - t) * (1 - t)
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- 0 -> 1 quickly, hold, then 1 -> 0 at the end
local function envelope(phase: number, inEnd: number, outStart: number): number
	if phase < inEnd then
		return easeOutQuad(phase / inEnd)
	elseif phase <= outStart then
		return 1
	end
	return 1 - smooth((phase - outStart) / (1 - outStart))
end

-- CFrame offset per logical joint at this phase (0..1) of the pose.
-- Character space: +X right, +Y up, -Z forward. Positive X at a hip/shoulder swings the limb forward;
-- positive X at the root leans the body back.
local function offsets(kind: string, phase: number): { [string]: CFrame }
	if kind == "Tackle" then
		local e = envelope(phase, 0.22, 0.72)
		return {
			Root = CFrame.Angles(e * 0.85, 0, 0),
			Waist = CFrame.Angles(e * -0.25, 0, 0),
			Neck = CFrame.Angles(e * -0.45, 0, 0),
			RightHip = CFrame.Angles(e * 0.95, 0, 0),
			RightKnee = CFrame.Angles(e * 0.15, 0, 0),
			LeftHip = CFrame.Angles(e * 0.35, 0, 0),
			LeftKnee = CFrame.Angles(e * -1.1, 0, 0),
			LeftShoulder = CFrame.Angles(e * 0.5, 0, e * -0.9),
			LeftElbow = CFrame.Angles(e * 0.35, 0, 0),
			RightShoulder = CFrame.Angles(e * -0.3, 0, e * 0.9),
			RightElbow = CFrame.Angles(e * 0.35, 0, 0),
		}
	elseif kind == "Kick" then
		-- leg goes back until 35% of the pose, swings through, then settles
		local swing = if phase < 0.35 then -0.8 * easeOutQuad(phase / 0.35) elseif phase < 0.6 then -0.8 + 2.1 * ((phase - 0.35) / 0.25) else 1.3 * (1 - smooth((phase - 0.6) / 0.4))
		local e = envelope(phase, 0.2, 0.7)
		return {
			RightHip = CFrame.Angles(swing, 0, 0),
			RightKnee = CFrame.Angles(math.min(0, swing) * 1.2, 0, 0),
			LeftHip = CFrame.Angles(e * -0.12, 0, 0),
			Waist = CFrame.Angles(e * -0.12, 0, 0),
			LeftShoulder = CFrame.Angles(e * 0.5, 0, e * -0.8),
			RightShoulder = CFrame.Angles(e * -0.5, 0, e * 0.6),
		}
	elseif kind == "KneeSlide" then
		local e = envelope(phase, 0.15, 0.85)
		return {
			Root = CFrame.new(0, -1.5 * e, 0) * CFrame.Angles(e * 0.3, 0, 0),
			Neck = CFrame.Angles(e * 0.3, 0, 0),
			LeftHip = CFrame.Angles(e * 0.35, 0, 0),
			RightHip = CFrame.Angles(e * 0.35, 0, 0),
			LeftKnee = CFrame.Angles(e * -1.9, 0, 0),
			RightKnee = CFrame.Angles(e * -1.9, 0, 0),
			LeftShoulder = CFrame.Angles(e * 0.4, 0, e * -1.7),
			RightShoulder = CFrame.Angles(e * 0.4, 0, e * 1.7),
		}
	elseif kind == "Airplane" then
		local e = envelope(phase, 0.12, 0.88)
		return {
			Root = CFrame.Angles(0, 0, e * math.sin(phase * math.pi * 5) * 0.3),
			LeftShoulder = CFrame.Angles(0, 0, e * -1.5),
			RightShoulder = CFrame.Angles(0, 0, e * 1.5),
		}
	elseif kind == "Card" then
		local e = envelope(phase, 0.15, 0.85)
		return {
			RightShoulder = CFrame.Angles(e * 2.9, 0, 0),
			RightElbow = CFrame.Angles(e * 0.1, 0, 0),
		}
	elseif kind == "Tornado" then
		local e = envelope(phase, 0.12, 0.85)
		local ang = phase * math.pi * 4 -- two full turns
		return {
			Root = CFrame.Angles(0, ang, 0),
			LeftShoulder = CFrame.Angles(0.25 * e, 0, e * -1.1),
			RightShoulder = CFrame.Angles(0.25 * e, 0, e * 1.1),
			LeftHip = CFrame.Angles(0.25 * e, 0, 0),
			LeftKnee = CFrame.Angles(e * -0.4, 0, 0),
			RightHip = CFrame.Angles(0.1 * e, 0, 0),
			RightKnee = CFrame.Angles(e * -0.3, 0, 0),
			Waist = CFrame.Angles(e * -0.15, 0, 0),
		}
	else -- Dribble
		local e = envelope(phase, 0.2, 0.75)
		local ang = easeOutQuad(phase) * math.pi * 2
		return {
			Root = CFrame.Angles(0, ang, 0) * CFrame.Angles(e * -0.15, 0, 0),
			LeftShoulder = CFrame.Angles(0.3 * e, 0, e * -1.0),
			RightShoulder = CFrame.Angles(0.3 * e, 0, e * 1.0),
			LeftElbow = CFrame.Angles(e * 0.5, 0, 0),
			RightElbow = CFrame.Angles(e * 0.5, 0, 0),
			LeftHip = CFrame.Angles(e * 0.3, 0, 0),
			LeftKnee = CFrame.Angles(e * -0.5, 0, 0),
			RightHip = CFrame.Angles(e * 0.15, 0, 0),
			RightKnee = CFrame.Angles(e * -0.35, 0, 0),
			Waist = CFrame.Angles(e * -0.1, 0, 0),
		}
	end
end

type Active = {
	kind: string,
	start: number,
	duration: number,
	joints: { [string]: Joint },
	base: { [string]: CFrame },
}

local active: { [Model]: Active } = {}
local conn: RBXScriptConnection? = nil
local poseCount = 0

local function step()
	local now = os.clock()
	for model, p in active do
		if not model.Parent then
			active[model] = nil
			continue
		end
		local phase = (now - p.start) / p.duration
		if phase >= 1 then
			for name, j in p.joints do
				if j.Parent then
					j.Transform = p.base[name]
				end
			end
			active[model] = nil
			continue
		end
		local off = offsets(p.kind, phase)
		for name, j in p.joints do
			if j.Parent then
				j.Transform = p.base[name] * (off[name] or CFrame.identity)
			end
		end
	end
	if next(active) == nil and conn then
		conn:Disconnect()
		conn = nil
	end
end

-- "LeftHip" for a joint called "LeftHip" or "Left Hip"; nil for joints that are never posed.
function Pose.logicalName(jointName: string): string?
	for logical, names in JOINT_NAMES do
		if table.find(names, jointName) then
			return logical
		end
	end
	return nil
end

function Pose.isPlaying(model: Model): boolean
	return active[model] ~= nil
end

-- Play a pose (see DURATION for the names) on a character model.
function Pose.play(model: Model?, kind: string)
	if not model then
		return
	end
	local duration = DURATION[kind]
	if not duration then
		return
	end
	if RunService:IsServer() then
		poseCount += 1
		model:SetAttribute("Pose", `{kind}:{poseCount}`)
		return
	end
	local wanted: { [string]: boolean } = {}
	for logical in offsets(kind, 0) do
		wanted[logical] = true
	end
	local joints: { [string]: Joint } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationConstraint") or d:IsA("Motor6D") then
			for logical, names in JOINT_NAMES do
				if wanted[logical] and table.find(names, d.Name) then
					joints[logical] = d
				end
			end
		end
	end
	if next(joints) == nil then
		return
	end
	-- replacing an active pose? put back the joints it used that the new pose doesn't
	local prev = active[model]
	local base: { [string]: CFrame } = {}
	if prev then
		for logical, j in prev.joints do
			if joints[logical] == j then
				base[logical] = prev.base[logical]
			elseif j.Parent then
				j.Transform = prev.base[logical]
			end
		end
	end
	for logical, j in joints do
		if base[logical] == nil then
			base[logical] = j.Transform
		end
	end
	active[model] = { kind = kind, start = os.clock(), duration = duration, joints = joints, base = base }
	if not conn then
		conn = RunService.PreSimulation:Connect(step)
	end
end

return Pose
