--!strict
-- The running and walking cycle of the computer players: joint angles for a speed and a moment of the step.
-- Character space as in Pose: positive X at a hip or shoulder swings the limb forward, negative X at a knee
-- bends it back, negative X at the root leans the body forward.

local Gait = {}

local STAND = 0.6 -- studs per second: slower than this is standing
local WALK, RUN = 6, 16

local function ramp(x: number, a: number, b: number): number
	return math.clamp((x - a) / (b - a), 0, 1)
end

-- How far the step moves on (radians) in dt seconds. Two steps cover about 5 studs walking, 10 running.
function Gait.advance(speed: number, dt: number): number
	if speed < STAND then
		return 0
	end
	local cycle = 5 + 5 * ramp(speed, WALK, RUN)
	return math.min(speed / cycle, 2.6) * dt * math.pi * 2
end

function Gait.offsets(speed: number, phase: number, clock: number): { [string]: CFrame }
	local w = ramp(speed, STAND, 4) -- 0 = standing, 1 = moving
	local r = ramp(speed, WALK, RUN) -- 0 = walking, 1 = running
	local swing = w * (0.5 + 0.45 * r)
	local s, c = math.sin(phase), math.cos(phase)
	local breathe = (1 - w) * math.sin(clock * 1.8)
	-- the knee folds while its leg travels forward and is nearly straight on the ground
	local function knee(forward: number): number
		return -w * (0.12 + (0.7 + 0.75 * r) * math.max(0, forward))
	end
	local arm = swing * 0.95
	local elbow = 0.12 + w * (0.25 + 1.05 * r)
	return {
		Root = CFrame.new(0, w * (0.04 + 0.12 * r) * math.abs(c) - w * 0.08 * r, 0) * CFrame.Angles(-w * (0.03 + 0.14 * r), 0, 0),
		Waist = CFrame.Angles(breathe * 0.02, w * 0.16 * s, 0),
		Neck = CFrame.Angles(w * 0.1 * r, -w * 0.12 * s, 0),
		LeftHip = CFrame.Angles(swing * s + w * 0.12 * r, 0, 0),
		RightHip = CFrame.Angles(-swing * s + w * 0.12 * r, 0, 0),
		LeftKnee = CFrame.Angles(knee(c), 0, 0),
		RightKnee = CFrame.Angles(knee(-c), 0, 0),
		LeftShoulder = CFrame.Angles(-arm * s, 0, -0.08 - breathe * 0.02),
		RightShoulder = CFrame.Angles(arm * s, 0, 0.08 + breathe * 0.02),
		LeftElbow = CFrame.Angles(elbow, 0, 0),
		RightElbow = CFrame.Angles(elbow, 0, 0),
	}
end

return Gait
