--!strict
-- Low-poly facility models, one builder per pad id. Coordinates are plot-local:
-- pitch centred at (0, 0, -10), entrance at +Z.

local Build = require(script.Parent.Build)
local C = Build.Colors

export type At = (x: number, y: number, z: number) -> CFrame
export type Theme = { primary: Color3, secondary: Color3 }

local Builders: { [string]: (m: Model, at: At, theme: Theme) -> () } = {}

local PITCH_Z = -10
local PITCH_W, PITCH_L = 50, 70

local function smallGoal(m: Model, at: At, z: number, color: Color3)
	for _, x in { -6, 6 } do
		Build.part(m, Vector3.new(0.6, 5, 0.6), at(x, 2.5, z), color)
	end
	Build.part(m, Vector3.new(12.6, 0.6, 0.6), at(0, 5, z), color)
end

Builders.DirtPitch = function(m, at, _theme)
	local p = Build.part(m, Vector3.new(PITCH_W, 0.3, PITCH_L), at(0, 0.1, PITCH_Z), C.Dirt)
	p.Material = Enum.Material.Ground
	smallGoal(m, at, PITCH_Z - PITCH_L / 2 + 1, C.Wood)
	smallGoal(m, at, PITCH_Z + PITCH_L / 2 - 1, C.Wood)
end

Builders.TicketBooth = function(m, at, theme)
	Build.part(m, Vector3.new(10, 8, 8), at(32, 4, 52), theme.primary)
	Build.part(m, Vector3.new(6, 3, 0.4), at(32, 5, 56.1), C.Glass, { transparency = 0.4 })
	Build.part(m, Vector3.new(12, 1, 10), at(32, 8.5, 52), theme.secondary)
	local s = Build.part(m, Vector3.new(9, 2, 0.4), at(32, 10, 56), C.White)
	Build.sign(s, Enum.NormalId.Back, "TICKETS", C.Dark)
	Build.sign(s, Enum.NormalId.Front, "TICKETS", C.Dark)
end

Builders.Benches = function(m, at, theme)
	for _, z in { PITCH_Z - 8, PITCH_Z + 8 } do
		Build.part(m, Vector3.new(3, 1, 10), at(29, 1.5, z), theme.primary)
		Build.part(m, Vector3.new(0.6, 5, 10), at(30.5, 3, z), C.Glass, { transparency = 0.5 })
		Build.part(m, Vector3.new(4, 0.4, 10.5), at(29.5, 5.6, z), theme.secondary)
	end
end

Builders.GrassPitch = function(m, at, _theme)
	for i = 0, 6 do
		local z = PITCH_Z - PITCH_L / 2 + PITCH_L / 7 * (i + 0.5)
		Build.part(m, Vector3.new(PITCH_W, 0.32, PITCH_L / 7), at(0, 0.12, z), if i % 2 == 0 then C.Grass else C.GrassDark)
	end
	local function line(sx: number, sz: number, x: number, z: number)
		Build.part(m, Vector3.new(sx, 0.05, sz), at(x, 0.3, z), C.White, { collide = false })
	end
	line(PITCH_W, 0.4, 0, PITCH_Z - PITCH_L / 2)
	line(PITCH_W, 0.4, 0, PITCH_Z + PITCH_L / 2)
	line(0.4, PITCH_L, -PITCH_W / 2, PITCH_Z)
	line(0.4, PITCH_L, PITCH_W / 2, PITCH_Z)
	line(PITCH_W, 0.4, 0, PITCH_Z)
end

Builders.Cones = function(m, at, _theme)
	for i = 0, 6 do
		local z = PITCH_Z - 24 + i * 8
		local cone = Build.part(m, Vector3.new(1.6, 2, 1.6), at(48 + (i % 2) * 4, 1, z), C.Orange, { collide = false })
		cone.Shape = Enum.PartType.Cylinder
		cone.Size = Vector3.new(2, 1.6, 1.6)
		cone.CFrame = at(48 + (i % 2) * 4, 1, z) * CFrame.Angles(0, 0, math.rad(90))
	end
	-- two mini goals for drills
	for _, z in { PITCH_Z - 32, PITCH_Z + 32 } do
		Build.part(m, Vector3.new(6, 3, 0.4), at(52, 1.5, z), C.White, { transparency = 0.4 })
	end
end

Builders.SnackKiosk = function(m, at, theme)
	Build.part(m, Vector3.new(10, 7, 8), at(55, 3.5, 30), C.White)
	Build.part(m, Vector3.new(11, 0.6, 9), at(55, 7.3, 30), theme.secondary)
	Build.part(m, Vector3.new(12, 0.5, 3), at(55, 6, 35), theme.primary)
	local s = Build.part(m, Vector3.new(8, 2, 0.4), at(55, 9, 34), C.Yellow)
	Build.sign(s, Enum.NormalId.Back, "SNACKS", C.Dark)
	Build.sign(s, Enum.NormalId.Front, "SNACKS", C.Dark)
	Build.part(m, Vector3.new(3, 3, 3), at(55, 11.5, 30), C.Orange, { shape = Enum.PartType.Ball })
end

Builders.LockerRoom = function(m, at, theme)
	Build.part(m, Vector3.new(24, 10, 16), at(-58, 5, 45), C.Concrete)
	Build.part(m, Vector3.new(26, 1, 18), at(-58, 10.5, 45), theme.primary)
	Build.part(m, Vector3.new(5, 7, 0.4), at(-58, 3.5, 53.1), C.Dark)
	for _, x in { -66, -50 } do
		Build.part(m, Vector3.new(4, 3, 0.4), at(x, 6, 53.1), C.Glass, { transparency = 0.3 })
	end
	local s = Build.part(m, Vector3.new(16, 2.4, 0.4), at(-58, 12.5, 53.5), theme.secondary)
	Build.sign(s, Enum.NormalId.Back, "LOCKER ROOM", C.Dark)
	Build.sign(s, Enum.NormalId.Front, "LOCKER ROOM", C.Dark)
end

Builders.Floodlights = function(m, at, _theme)
	for _, x in { -32, 32 } do
		for _, z in { PITCH_Z - 40, PITCH_Z + 40 } do
			Build.part(m, Vector3.new(1.4, 30, 1.4), at(x, 15, z), C.Concrete)
			local lamp = Build.part(m, Vector3.new(6, 3, 1.5), at(x, 31, z), C.White, { material = Enum.Material.Neon })
			Build.light(lamp, Color3.fromRGB(255, 245, 220), 60, 1.5, true)
		end
	end
end

Builders.SmallStand = function(m, at, theme)
	for tier = 0, 5 do
		local x = -34 - tier * 3.5
		Build.part(m, Vector3.new(3.5, 1.5 + tier * 1.8, PITCH_L), at(x, 0.75 + tier * 0.9, PITCH_Z), C.Concrete)
		for i = 0, 11 do
			local z = PITCH_Z - PITCH_L / 2 + 3 + i * 5.8
			Build.part(m, Vector3.new(2, 1, 3.5), at(x + 0.4, 2 + tier * 1.8, z), if (i + tier) % 2 == 0 then theme.primary else theme.secondary, { collide = false })
		end
	end
	Build.part(m, Vector3.new(24, 1, PITCH_L + 4), at(-44, 16, PITCH_Z), theme.primary)
	for _, z in { PITCH_Z - PITCH_L / 2, PITCH_Z + PITCH_L / 2 } do
		Build.part(m, Vector3.new(1, 16, 1), at(-54, 8, z), C.Dark)
	end
end

Builders.Scoreboard = function(m, at, theme)
	for _, x in { -8, 8 } do
		Build.part(m, Vector3.new(1, 16, 1), at(x, 8, PITCH_Z - PITCH_L / 2 - 10), C.Dark)
	end
	local board = Build.part(m, Vector3.new(22, 9, 1.4), at(0, 18, PITCH_Z - PITCH_L / 2 - 10), C.Dark)
	Build.sign(board, Enum.NormalId.Back, "HOME 0 - 0 AWAY", Color3.fromRGB(255, 230, 80))
	Build.part(m, Vector3.new(23, 1, 2), at(0, 23, PITCH_Z - PITCH_L / 2 - 10), theme.primary)
end

Builders.FanShop = function(m, at, theme)
	Build.part(m, Vector3.new(18, 9, 14), at(-55, 4.5, 85), theme.secondary)
	Build.part(m, Vector3.new(20, 1, 16), at(-55, 9.5, 85), theme.primary)
	Build.part(m, Vector3.new(12, 5, 0.4), at(-55, 3.5, 92.1), C.Glass, { transparency = 0.35 })
	for i = -1, 1 do
		Build.part(m, Vector3.new(2.5, 3, 0.6), at(-55 + i * 4, 4, 91.5), theme.primary) -- shirts on display
	end
	local s = Build.part(m, Vector3.new(14, 2.4, 0.4), at(-55, 11.5, 92.5), C.White)
	Build.sign(s, Enum.NormalId.Back, "FAN SHOP", C.Dark)
	Build.sign(s, Enum.NormalId.Front, "FAN SHOP", C.Dark)
end

Builders.Academy = function(m, at, theme)
	Build.part(m, Vector3.new(36, 14, 22), at(45, 7, -82), C.White)
	Build.part(m, Vector3.new(38, 1.2, 24), at(45, 14.6, -82), theme.primary)
	Build.part(m, Vector3.new(30, 4, 0.4), at(45, 8, -70.9), C.Glass, { transparency = 0.3 })
	Build.part(m, Vector3.new(6, 8, 0.4), at(45, 4, -70.8), theme.secondary)
	local s = Build.part(m, Vector3.new(22, 3, 0.4), at(45, 17, -70.6), theme.secondary)
	Build.sign(s, Enum.NormalId.Back, "YOUTH ACADEMY", C.White)
	Build.sign(s, Enum.NormalId.Front, "YOUTH ACADEMY", C.White)
	-- small training pitch next to it
	Build.part(m, Vector3.new(26, 0.3, 18), at(0, 0.1, -88), C.Grass)
end

return Builders
