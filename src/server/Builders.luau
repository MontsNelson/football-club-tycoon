--!strict
-- Low-poly facility models, one builder per pad id. Coordinates are plot-local:
-- pitch centred at (0, 0, -10), entrance (and spawn) at +Z.
--
-- Rough map of the plot (x: -85..85, z: -115..115):
--   north (-Z): North Stand, Scoreboard, Academy + training pitch, Cones, Practice Goals, Dorms
--   west  (-X): Main Stand (+VIP boxes), Gym, Medical Room, Locker Room, Fan Shop, Merch Stall
--   east  (+X): East Stand (+Press Box), Snack Kiosk, Burger Stand, Car Park + Club Bus, Trophy Room
--   south (+Z): South Stand, Big Screen, Ticket Booth, Club Safe, Fountain, Statue, buy pads, entrance

local Build = require(script.Parent.Build)
local C = Build.Colors

export type At = (x: number, y: number, z: number) -> CFrame
export type Theme = { primary: Color3, secondary: Color3, name: string? }

local Builders: { [string]: (m: Model, at: At, theme: Theme) -> () } = {}

local PITCH_Z = -10
local PITCH_W, PITCH_L = 50, 70
local NORTH_EDGE = PITCH_Z - PITCH_L / 2 -- -45
local SOUTH_EDGE = PITCH_Z + PITCH_L / 2 -- 25

local function label(part: BasePart, text: string, color: Color3?)
	Build.sign(part, Enum.NormalId.Back, text, color or C.Dark)
	Build.sign(part, Enum.NormalId.Front, text, color or C.Dark)
end

-- A frame rotated about Y: local +X points "outward" from the pitch.
local function frame(at: At, x: number, z: number, yaw: number): At
	local base = at(x, 0, z) * CFrame.Angles(0, yaw, 0)
	return function(lx: number, ly: number, lz: number): CFrame
		return base * CFrame.new(lx, ly, lz)
	end
end

-- Stand frames: origin on the pitch edge, +X away from the pitch, Z along the touchline.
local STANDS = {
	West = { x = -PITCH_W / 2 - 7, z = PITCH_Z, yaw = math.pi, length = PITCH_L },
	East = { x = PITCH_W / 2 + 7, z = PITCH_Z, yaw = 0, length = PITCH_L },
	North = { x = 0, z = NORTH_EDGE - 3, yaw = math.pi / 2, length = PITCH_W + 6 },
	South = { x = 0, z = SOUTH_EDGE + 3, yaw = -math.pi / 2, length = PITCH_W + 6 },
}
local TIERS = 6
local TIER_DEPTH = 3.5

local function stand(m: Model, at: At, theme: Theme, side: string)
	local s = STANDS[side]
	local f = frame(at, s.x, s.z, s.yaw)
	local seats = math.floor(s.length / 5.8)
	for tier = 0, TIERS - 1 do
		local x = tier * TIER_DEPTH
		Build.part(m, Vector3.new(TIER_DEPTH, 1.5 + tier * 1.8, s.length), f(x, 0.75 + tier * 0.9, 0), C.Concrete)
		for i = 0, seats - 1 do
			local z = -s.length / 2 + 3 + i * (s.length - 6) / math.max(1, seats - 1)
			Build.part(m, Vector3.new(2, 1, 3.5), f(x - 0.4, 2 + tier * 1.8, z), if (i + tier) % 2 == 0 then theme.primary else theme.secondary, { collide = false })
		end
	end
	-- back wall with the club colours
	Build.part(m, Vector3.new(1, 13, s.length), f(TIERS * TIER_DEPTH, 6.5, 0), theme.primary)
end

local function standRoof(m: Model, at: At, theme: Theme, side: string)
	local s = STANDS[side]
	local f = frame(at, s.x, s.z, s.yaw)
	local depth = TIERS * TIER_DEPTH + 3
	Build.part(m, Vector3.new(depth, 1, s.length + 4), f(depth / 2 - 1, 16, 0), theme.primary)
	Build.part(m, Vector3.new(depth, 0.4, 1.2), f(depth / 2 - 1, 16.6, -s.length / 2 - 1.4), theme.secondary)
	Build.part(m, Vector3.new(depth, 0.4, 1.2), f(depth / 2 - 1, 16.6, s.length / 2 + 1.4), theme.secondary)
	for _, z in { -s.length / 2, s.length / 2 } do
		Build.part(m, Vector3.new(1, 16, 1), f(depth - 2, 8, z), C.Dark)
	end
end

local function smallGoal(m: Model, at: At, z: number, color: Color3)
	for _, x in { -6, 6 } do
		Build.part(m, Vector3.new(0.6, 5, 0.6), at(x, 2.5, z), color)
	end
	Build.part(m, Vector3.new(12.6, 0.6, 0.6), at(0, 5, z), color)
end

local function hut(m: Model, at: At, x: number, z: number, size: Vector3, wall: Color3, roof: Color3, text: string, signColor: Color3?)
	Build.part(m, size, at(x, size.Y / 2, z), wall)
	Build.part(m, Vector3.new(size.X + 2, 1, size.Z + 2), at(x, size.Y + 0.5, z), roof)
	Build.part(m, Vector3.new(4, 6, 0.4), at(x, 3, z + size.Z / 2 + 0.1), C.Dark)
	local s = Build.part(m, Vector3.new(math.min(size.X, 18), 2.4, 0.4), at(x, size.Y + 2.4, z + size.Z / 2), signColor or C.White)
	label(s, text)
end

-- Spot where a shop NPC stands (the Shops module puts a character + prompt there).
local function npcSpot(m: Model, cf: CFrame, shop: string, npcName: string)
	local p = Build.part(m, Vector3.new(2, 1, 1), cf, C.White, { transparency = 1, collide = false, name = "NpcSpot" })
	p:SetAttribute("Shop", shop)
	p:SetAttribute("NpcName", npcName)
end

-- A walk-in building: floor, walls with a door in the +Z wall, roof, sign and a ceiling light.
local function room(m: Model, at: At, x: number, z: number, size: Vector3, wall: Color3, roof: Color3, floor: Color3, text: string, signColor: Color3?)
	local w, h, d = size.X, size.Y, size.Z
	local door = 7
	local fl = Build.part(m, Vector3.new(w, 0.4, d), at(x, 0.2, z), floor)
	fl.Material = Enum.Material.WoodPlanks
	Build.part(m, Vector3.new(w, h, 1), at(x, h / 2, z - d / 2 + 0.5), wall) -- back
	Build.part(m, Vector3.new(1, h, d), at(x - w / 2 + 0.5, h / 2, z), wall) -- left
	Build.part(m, Vector3.new(1, h, d), at(x + w / 2 - 0.5, h / 2, z), wall) -- right
	local side = (w - door) / 2
	Build.part(m, Vector3.new(side, h, 1), at(x - w / 2 + side / 2, h / 2, z + d / 2 - 0.5), wall)
	Build.part(m, Vector3.new(side, h, 1), at(x + w / 2 - side / 2, h / 2, z + d / 2 - 0.5), wall)
	Build.part(m, Vector3.new(door, h - 8, 1), at(x, 8 + (h - 8) / 2, z + d / 2 - 0.5), wall) -- above the door
	Build.part(m, Vector3.new(door + 1, 0.6, 1.4), at(x, 8.2, z + d / 2 - 0.3), roof) -- door frame
	local top = Build.part(m, Vector3.new(w + 2, 1, d + 2), at(x, h + 0.5, z), roof)
	-- windows on the front
	for _, dx in { -1, 1 } do
		Build.part(m, Vector3.new(math.max(2, side - 3), 3, 0.3), at(x + dx * (door / 2 + side / 2), 5, z + d / 2 + 0.05), C.Glass, { transparency = 0.35, collide = false })
	end
	local lamp = Build.part(m, Vector3.new(3, 0.4, 3), at(x, h - 0.3, z), C.White, { material = Enum.Material.Neon, collide = false })
	Build.light(lamp, Color3.fromRGB(255, 240, 220), math.max(w, d) + 6, 1.4)
	local s = Build.part(m, Vector3.new(math.min(w - 2, 18), 2.4, 0.4), at(x, h + 2.4, z + d / 2), signColor or C.White)
	label(s, text)
	local _ = top
end

local function tree(m: Model, at: At, x: number, z: number, h: number)
	Build.part(m, Vector3.new(1.6, h, 1.6), at(x, h / 2, z), C.Wood)
	Build.part(m, Vector3.new(7, 7, 7), at(x, h + 2, z), C.GrassDark, { shape = Enum.PartType.Ball, collide = false })
	Build.part(m, Vector3.new(5, 5, 5), at(x + 1.2, h + 4.2, z - 0.8), C.Grass, { shape = Enum.PartType.Ball, collide = false })
end

---------------------------------------------------------------- main path

Builders.DirtPitch = function(m, at, _theme)
	-- starter pitch: green but a bit worn, with muddy patches in the goal mouths
	local p = Build.part(m, Vector3.new(PITCH_W, 0.3, PITCH_L), at(0, 0.1, PITCH_Z), Color3.fromRGB(95, 160, 70))
	p.Material = Enum.Material.Grass
	for _, z in { NORTH_EDGE + 5, SOUTH_EDGE - 5, PITCH_Z } do
		local mud = Build.part(m, Vector3.new(10, 0.32, 7), at(0, 0.11, z), C.Dirt, { collide = false })
		mud.Material = Enum.Material.Ground
	end
	smallGoal(m, at, NORTH_EDGE + 1, C.Wood)
	smallGoal(m, at, SOUTH_EDGE - 1, C.Wood)
end

Builders.TicketBooth = function(m, at, theme)
	npcSpot(m, at(32, 3, 57.5), "Tickets", "Ticket Seller")
	Build.part(m, Vector3.new(10, 8, 8), at(32, 4, 52), theme.primary)
	Build.part(m, Vector3.new(6, 3, 0.4), at(32, 5, 56.1), C.Glass, { transparency = 0.4 })
	Build.part(m, Vector3.new(12, 1, 10), at(32, 8.5, 52), theme.secondary)
	local s = Build.part(m, Vector3.new(9, 2, 0.4), at(32, 10, 56), C.White)
	label(s, "TICKETS")
end

Builders.Benches = function(m, at, theme)
	for _, z in { PITCH_Z - 8, PITCH_Z + 8 } do
		Build.part(m, Vector3.new(3, 1, 10), at(27.5, 1.5, z), theme.primary)
		Build.part(m, Vector3.new(0.6, 5, 10), at(29, 3, z), C.Glass, { transparency = 0.5 })
		Build.part(m, Vector3.new(4, 0.4, 10.5), at(28, 5.6, z), theme.secondary)
	end
end

Builders.GrassPitch = function(m, at, _theme)
	for i = 0, 6 do
		local z = NORTH_EDGE + PITCH_L / 7 * (i + 0.5)
		local stripe = Build.part(m, Vector3.new(PITCH_W, 0.34, PITCH_L / 7), at(0, 0.13, z), if i % 2 == 0 then C.Grass else C.GrassDark)
		stripe.Material = Enum.Material.Grass
	end
	local function line(sx: number, sz: number, x: number, z: number)
		Build.part(m, Vector3.new(sx, 0.05, sz), at(x, 0.3, z), C.White, { collide = false })
	end
	line(PITCH_W, 0.4, 0, NORTH_EDGE)
	line(PITCH_W, 0.4, 0, SOUTH_EDGE)
	line(0.4, PITCH_L, -PITCH_W / 2, PITCH_Z)
	line(0.4, PITCH_L, PITCH_W / 2, PITCH_Z)
	line(PITCH_W, 0.4, 0, PITCH_Z)
end

Builders.Cones = function(m, at, _theme)
	for i = 0, 6 do
		local x = -38 + (i % 2) * 5
		local z = -98 + i * 4
		local cone = Build.part(m, Vector3.new(2, 1.6, 1.6), at(x, 1, z) * CFrame.Angles(0, 0, math.rad(90)), C.Orange, { collide = false, shape = Enum.PartType.Cylinder })
		cone.Name = "Cone"
	end
	for _, z in { -102, -70 } do
		Build.part(m, Vector3.new(6, 3, 0.4), at(-36, 1.5, z), C.White, { transparency = 0.4 })
	end
end

Builders.LockerRoom = function(m, at, theme)
	Build.part(m, Vector3.new(24, 10, 16), at(-58, 5, 45), C.Concrete)
	Build.part(m, Vector3.new(26, 1, 18), at(-58, 10.5, 45), theme.primary)
	Build.part(m, Vector3.new(5, 7, 0.4), at(-58, 3.5, 53.1), C.Dark)
	for _, x in { -66, -50 } do
		Build.part(m, Vector3.new(4, 3, 0.4), at(x, 6, 53.1), C.Glass, { transparency = 0.3 })
	end
	local s = Build.part(m, Vector3.new(16, 2.4, 0.4), at(-58, 12.5, 53.5), theme.secondary)
	label(s, "LOCKER ROOM")
end

Builders.Floodlights = function(m, at, _theme)
	for _, x in { -32, 32 } do
		for _, z in { NORTH_EDGE - 5, SOUTH_EDGE + 5 } do
			Build.part(m, Vector3.new(1.4, 30, 1.4), at(x, 15, z), C.Concrete)
			local lamp = Build.part(m, Vector3.new(6, 3, 1.5), at(x, 31, z), C.White, { material = Enum.Material.Neon })
			Build.light(lamp, Color3.fromRGB(255, 245, 220), 60, 1.5, true)
		end
	end
end

-- "Main Stand" (west), comes with its own roof.
Builders.SmallStand = function(m, at, theme)
	stand(m, at, theme, "West")
	standRoof(m, at, theme, "West")
end

Builders.SnackKiosk = function(m, at, theme)
	Build.part(m, Vector3.new(10, 7, 8), at(55, 3.5, 30), C.White)
	Build.part(m, Vector3.new(11, 0.6, 9), at(55, 7.3, 30), theme.secondary)
	Build.part(m, Vector3.new(12, 0.5, 3), at(55, 6, 35), theme.primary)
	local s = Build.part(m, Vector3.new(8, 2, 0.4), at(55, 9, 34), C.Yellow)
	label(s, "SNACKS")
	Build.part(m, Vector3.new(3, 3, 3), at(55, 11.5, 30), C.Orange, { shape = Enum.PartType.Ball })
end

Builders.Academy = function(m, at, theme)
	Build.part(m, Vector3.new(36, 14, 22), at(45, 7, -82), C.White)
	Build.part(m, Vector3.new(38, 1.2, 24), at(45, 14.6, -82), theme.primary)
	Build.part(m, Vector3.new(30, 4, 0.4), at(45, 8, -70.9), C.Glass, { transparency = 0.3 })
	Build.part(m, Vector3.new(6, 8, 0.4), at(45, 4, -70.8), theme.secondary)
	local s = Build.part(m, Vector3.new(22, 3, 0.4), at(45, 17, -70.6), theme.secondary)
	label(s, "YOUTH ACADEMY", C.White)
	-- small training pitch next to it
	Build.part(m, Vector3.new(26, 0.3, 18), at(0, 0.1, -90), C.Grass)
end

Builders.EastStand = function(m, at, theme)
	stand(m, at, theme, "East")
end

Builders.NorthStand = function(m, at, theme)
	stand(m, at, theme, "North")
end

Builders.SouthStand = function(m, at, theme)
	stand(m, at, theme, "South")
end

Builders.FanShop = function(m, at, theme)
	-- walk-in shop: shirt racks in the club colours, a counter and the shopkeeper
	room(m, at, -55, 85, Vector3.new(24, 11, 20), theme.secondary, theme.primary, C.Path, "FAN SHOP", C.White)
	for _, dx in { -9, 9 } do
		Build.part(m, Vector3.new(0.4, 0.4, 10), at(-55 + dx, 6, 85), C.Dark) -- rail
		for i = -2, 2 do
			Build.part(m, Vector3.new(0.4, 3, 2.2), at(-55 + dx, 4.4, 85 + i * 2), if i % 2 == 0 then theme.primary else theme.secondary)
		end
	end
	Build.part(m, Vector3.new(10, 3.4, 2.5), at(-55, 1.9, 79), C.Wood) -- counter
	Build.part(m, Vector3.new(10.4, 0.4, 2.9), at(-55, 3.8, 79), theme.primary)
	-- scarves and caps on the back wall
	for i = -2, 2 do
		Build.part(m, Vector3.new(1, 4, 0.3), at(-55 + i * 3, 6.5, 75.8), if i % 2 == 0 then theme.primary else theme.secondary)
	end
	npcSpot(m, at(-55, 3.2, 77), "FanShop", "Shopkeeper Kit")
end

Builders.Scoreboard = function(m, at, theme)
	local z = NORTH_EDGE - 30
	for _, x in { -9, 9 } do
		Build.part(m, Vector3.new(1.2, 22, 1.2), at(x, 11, z), C.Dark)
	end
	local board = Build.part(m, Vector3.new(24, 9, 1.4), at(0, 24, z), C.Dark)
	Build.sign(board, Enum.NormalId.Back, "HOME 0 - 0 AWAY", Color3.fromRGB(255, 230, 80))
	Build.part(m, Vector3.new(25, 1, 2), at(0, 29, z), theme.primary)
end

Builders.TrophyRoom = function(m, at, theme)
	Build.part(m, Vector3.new(16, 10, 12), at(62, 5, 50), C.White)
	Build.part(m, Vector3.new(18, 1, 14), at(62, 10.5, 50), theme.primary)
	Build.part(m, Vector3.new(10, 5, 0.4), at(62, 4.5, 43.9), C.Glass, { transparency = 0.3 })
	-- giant golden cup on the roof
	local gold = Color3.fromRGB(255, 200, 50)
	Build.part(m, Vector3.new(3, 1, 3), at(62, 11.5, 50), gold, { material = Enum.Material.Metal })
	Build.part(m, Vector3.new(1, 3, 1), at(62, 13.5, 50), gold, { material = Enum.Material.Metal })
	Build.part(m, Vector3.new(5, 4, 5), at(62, 17, 50), gold, { material = Enum.Material.Metal, shape = Enum.PartType.Cylinder })
	local s = Build.part(m, Vector3.new(14, 2.4, 0.4), at(62, 8, 43.6), theme.secondary)
	Build.sign(s, Enum.NormalId.Front, "TROPHY ROOM", C.Dark)
end

Builders.Roof = function(m, at, theme)
	standRoof(m, at, theme, "East")
	standRoof(m, at, theme, "North")
	standRoof(m, at, theme, "South")
end

Builders.VIPBoxes = function(m, at, theme)
	local f = frame(at, STANDS.West.x, STANDS.West.z, STANDS.West.yaw)
	for i = -2, 2 do
		local z = i * 12
		Build.part(m, Vector3.new(6, 5, 10), f(TIERS * TIER_DEPTH + 3, 19.5, z), C.Glass, { transparency = 0.35 })
		Build.part(m, Vector3.new(6.4, 0.6, 10.4), f(TIERS * TIER_DEPTH + 3, 22.3, z), theme.secondary)
	end
	local s = Build.part(m, Vector3.new(0.4, 2.4, 20), f(TIERS * TIER_DEPTH - 0.4, 23.8, 0), C.Dark)
	Build.sign(s, Enum.NormalId.Front, "VIP", Color3.fromRGB(255, 210, 60))
	Build.sign(s, Enum.NormalId.Back, "VIP", Color3.fromRGB(255, 210, 60))
end

Builders.StadiumFinish = function(m, at, theme)
	-- four corner towers + a giant club banner over the south stand
	for _, x in { -40, 40 } do
		for _, z in { NORTH_EDGE - 15, SOUTH_EDGE + 19 } do
			Build.part(m, Vector3.new(6, 30, 6), at(x, 15, z), theme.primary)
			Build.part(m, Vector3.new(7, 2, 7), at(x, 31, z), theme.secondary, { material = Enum.Material.Neon })
		end
	end
	local banner = Build.part(m, Vector3.new(40, 6, 0.6), at(0, 32, SOUTH_EDGE + 26), theme.primary)
	label(banner, string.upper(theme.name or "OUR STADIUM"), C.White)
end

---------------------------------------------------------------- side branches

Builders.Flags = function(m, at, theme)
	for _, x in { -20, -12, 12, 20 } do
		Build.part(m, Vector3.new(0.5, 12, 0.5), at(x, 6, 108), C.White)
		Build.part(m, Vector3.new(4, 2.4, 0.2), at(x + 2.2, 10.6, 108), if x < 0 then theme.primary else theme.secondary, { collide = false })
	end
end

Builders.Trees = function(m, at, _theme)
	for z = -100, 100, 25 do
		tree(m, at, -80, z, 6 + (z % 3))
		if z > -5 then -- east side: car park and dorms stand further north
			tree(m, at, 80, z, 6 + (z % 2))
		end
	end
end

Builders.Fountain = function(m, at, theme)
	Build.part(m, Vector3.new(1.5, 12, 12), at(14, 0.75, 66) * CFrame.Angles(0, 0, math.rad(90)), C.Concrete, { shape = Enum.PartType.Cylinder })
	Build.part(m, Vector3.new(0.4, 10.5, 10.5), at(14, 1.5, 66) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(90, 170, 255), { shape = Enum.PartType.Cylinder, material = Enum.Material.Glass, transparency = 0.2, collide = false })
	Build.part(m, Vector3.new(1.2, 5, 1.2), at(14, 2.5, 66), theme.primary)
	local top = Build.part(m, Vector3.new(2, 2, 2), at(14, 5.5, 66), Color3.fromRGB(150, 210, 255), { shape = Enum.PartType.Ball, material = Enum.Material.Neon, collide = false })
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(Color3.fromRGB(180, 230, 255))
	pe.Size = NumberSequence.new(0.5, 0.1)
	pe.Transparency = NumberSequence.new(0.2, 1)
	pe.Speed = NumberRange.new(10, 14)
	pe.SpreadAngle = Vector2.new(15, 15)
	pe.Acceleration = Vector3.new(0, -30, 0)
	pe.Lifetime = NumberRange.new(0.8, 1.1)
	pe.Rate = 40
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Parent = top
end

Builders.PracticeGoals = function(m, at, theme)
	for _, z in { -78, -96 } do
		Build.part(m, Vector3.new(0.6, 6, 14), at(-64, 3, z), C.White, { transparency = 0.45 })
		Build.part(m, Vector3.new(4, 0.6, 14), at(-62, 6, z), theme.primary)
		for _, dz in { -7, 7 } do
			Build.part(m, Vector3.new(4, 6, 0.4), at(-62, 3, z + dz), C.White, { transparency = 0.5 })
		end
	end
end

Builders.BurgerStand = function(m, at, theme)
	hut(m, at, 64, 10, Vector3.new(10, 7, 8), C.Red, theme.secondary, "BURGERS", C.Yellow)
	npcSpot(m, at(64, 3, 15.5) * CFrame.Angles(0, 0, 0), "Snacks", "Chef Patty")
	-- a giant burger on top
	Build.part(m, Vector3.new(4, 1.2, 4), at(64, 9.4, 10), C.Wood)
	Build.part(m, Vector3.new(4.2, 0.8, 4.2), at(64, 10.3, 10), Color3.fromRGB(110, 60, 40))
	Build.part(m, Vector3.new(4, 1.6, 4), at(64, 11.4, 10), Color3.fromRGB(230, 170, 80), { shape = Enum.PartType.Ball })
end

Builders.Gym = function(m, at, theme)
	-- walk-in gym: weights, benches, mats and the coach
	room(m, at, -68, -15, Vector3.new(18, 12, 26), C.Concrete, theme.primary, C.Dark, "GYM", theme.secondary)
	for i = 0, 2 do
		local z = -24 + i * 6
		Build.part(m, Vector3.new(5, 1, 2), at(-74, 1.6, z), theme.secondary) -- bench
		Build.part(m, Vector3.new(0.4, 0.4, 5), at(-72, 3.2, z), C.Dark) -- barbell
		for _, dz in { -2.4, 2.4 } do
			Build.part(m, Vector3.new(1.6, 1.6, 0.5), at(-72, 3.2, z + dz), C.Dark, { shape = Enum.PartType.Cylinder })
		end
	end
	for i = 0, 1 do
		local mat = Build.part(m, Vector3.new(4, 0.3, 7), at(-62, 0.5, -20 + i * 9), theme.primary)
		mat.Material = Enum.Material.Fabric
	end
	Build.part(m, Vector3.new(10, 6, 0.3), at(-68, 6, -27.3), C.Glass, { transparency = 0.2, material = Enum.Material.Glass }) -- mirror
	npcSpot(m, at(-68, 3.2, -24), "Gym", "Coach Muscles")
	-- dumbbell sign on the roof
	Build.part(m, Vector3.new(6, 0.8, 0.8), at(-68, 12.5, -15), C.Dark)
	for _, dx in { -3, 3 } do
		Build.part(m, Vector3.new(1.2, 2.4, 2.4), at(-68 + dx, 12.5, -15), C.Dark)
	end
end

Builders.MedicalRoom = function(m, at, _theme)
	hut(m, at, -68, 16, Vector3.new(14, 8, 12), C.White, C.Red, "MEDICAL")
	Build.part(m, Vector3.new(4, 1.2, 0.4), at(-68, 6, 22.2), C.Red)
	Build.part(m, Vector3.new(1.2, 4, 0.4), at(-68, 6, 22.2), C.Red)
end

Builders.Parking = function(m, at, _theme)
	Build.part(m, Vector3.new(20, 0.2, 50), at(71, 0.1, -40), C.Dark)
	for i = 0, 4 do
		Build.part(m, Vector3.new(6, 0.05, 0.4), at(64, 0.25, -60 + i * 10), C.White, { collide = false })
	end
	local cars = { C.Red, C.Blue, C.Yellow }
	for i, col in cars do
		local z = -55 + i * 10
		Build.part(m, Vector3.new(4, 2, 7), at(64, 1.4, z), col)
		Build.part(m, Vector3.new(3.6, 1.4, 3.6), at(64, 3, z), C.Glass, { transparency = 0.3 })
	end
end

Builders.ClubBus = function(m, at, theme)
	Build.part(m, Vector3.new(7, 7, 22), at(76, 4.2, -40), theme.primary)
	Build.part(m, Vector3.new(7.2, 2, 20), at(76, 5.5, -40), C.Glass, { transparency = 0.3 })
	Build.part(m, Vector3.new(7.3, 1.2, 22.2), at(76, 2, -40), theme.secondary)
	for _, z in { -48, -32 } do
		for _, x in { 72.4, 79.6 } do
			Build.part(m, Vector3.new(1, 2.6, 2.6), at(x, 1.3, z) * CFrame.Angles(0, 0, 0), C.Dark, { shape = Enum.PartType.Cylinder })
		end
	end
	local s = Build.part(m, Vector3.new(0.4, 1.6, 12), at(79.7, 7, -40), C.White)
	Build.sign(s, Enum.NormalId.Right, string.upper(theme.name or "TEAM BUS"), C.Dark)
end

Builders.ClubStatue = function(m, at, theme)
	Build.part(m, Vector3.new(7, 4, 7), at(-42, 2, 66), C.Concrete)
	local gold = Color3.fromRGB(255, 200, 50)
	-- a player kicking a ball
	Build.part(m, Vector3.new(2, 3, 1.2), at(-42, 7.5, 66), gold, { material = Enum.Material.Metal })
	Build.part(m, Vector3.new(1.6, 1.6, 1.6), at(-42, 9.9, 66), gold, { material = Enum.Material.Metal, shape = Enum.PartType.Ball })
	Build.part(m, Vector3.new(0.9, 3, 0.9), at(-42.6, 4.6, 66), gold, { material = Enum.Material.Metal })
	Build.part(m, Vector3.new(0.9, 3, 0.9), at(-41.2, 5, 67.4) * CFrame.Angles(math.rad(-40), 0, 0), gold, { material = Enum.Material.Metal })
	Build.part(m, Vector3.new(1.6, 1.6, 1.6), at(-41, 4.8, 69.2), theme.primary, { shape = Enum.PartType.Ball })
	local plate = Build.part(m, Vector3.new(6, 1.4, 0.3), at(-42, 2, 69.6), C.Dark)
	Build.sign(plate, Enum.NormalId.Back, string.upper(theme.name or "LEGEND"), gold)
end

Builders.YouthDorms = function(m, at, theme)
	hut(m, at, 75, -88, Vector3.new(12, 12, 20), theme.secondary, theme.primary, "DORMS")
	for i = -1, 1 do
		Build.part(m, Vector3.new(0.4, 2.4, 3), at(68.9, 8, -88 + i * 6), C.Glass, { transparency = 0.3 })
	end
end

Builders.PressBox = function(m, at, theme)
	local f = frame(at, STANDS.East.x, STANDS.East.z, STANDS.East.yaw)
	Build.part(m, Vector3.new(6, 5, 24), f(TIERS * TIER_DEPTH + 3.5, 15.5, 0), C.Concrete)
	Build.part(m, Vector3.new(0.4, 2.6, 22), f(TIERS * TIER_DEPTH + 0.4, 15.8, 0), C.Glass, { transparency = 0.3 })
	local s = Build.part(m, Vector3.new(0.4, 2, 14), f(TIERS * TIER_DEPTH + 6.7, 16, 0), theme.primary)
	Build.sign(s, Enum.NormalId.Front, "PRESS", C.White)
end

Builders.MerchStall = function(m, at, theme)
	hut(m, at, -72, 66, Vector3.new(10, 6, 8), theme.primary, theme.secondary, "MERCH")
	Build.part(m, Vector3.new(2, 2, 2), at(-72, 8, 66), C.White, { shape = Enum.PartType.Ball })
end

Builders.TicketGates = function(m, at, theme)
	for _, x in { -18, -10, 10, 18 } do
		Build.part(m, Vector3.new(1.4, 3.4, 3), at(x, 1.7, 104), theme.secondary, { collide = false })
		Build.part(m, Vector3.new(3, 0.3, 0.3), at(x + 1.5, 2.8, 104), C.Concrete, { collide = false })
	end
	-- small signs high up, so they don't block the camera at the spawn point
	local s = Build.part(m, Vector3.new(8, 1.4, 0.4), at(-14, 9, 104), theme.primary, { collide = false })
	label(s, "GATES A-B", C.White)
	local s2 = Build.part(m, Vector3.new(8, 1.4, 0.4), at(14, 9, 104), theme.primary, { collide = false })
	label(s2, "GATES C-D", C.White)
end

Builders.BigScreen = function(m, at, theme)
	local z = SOUTH_EDGE + 30
	for _, x in { -14, 14 } do
		Build.part(m, Vector3.new(1.4, 22, 1.4), at(x, 11, z), C.Dark)
	end
	local screen = Build.part(m, Vector3.new(30, 12, 1), at(0, 26, z), C.Dark)
	Build.sign(screen, Enum.NormalId.Front, "⚽ GOAL! ⚽", Color3.fromRGB(120, 255, 140))
	Build.part(m, Vector3.new(31, 1, 2), at(0, 32.5, z), theme.primary)
end

return Builders
