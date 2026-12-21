--!strict
-- Low-poly facility models, one builder per pad id. Coordinates are plot-local:
-- pitch centred at (0, 0, -10), entrance (and spawn) at +Z.
--
-- Rough map of the plot (x: -85..85, z: -115..115):
--   north (-Z): North Stand, Scoreboard, Academy + training pitch, Cones, Practice Goals, Dorms
--   west  (-X): Main Stand (+VIP boxes), Gym, Medical Room, Locker Room, Fan Shop, Merch Stall
--   east  (+X): East Stand (+Press Box), Snack Kiosk, Burger Stand, Car Park + Club Bus, Trophy Room
--   south (+Z): South Stand, Big Screen, Ticket Booth, Club Safe, Fountain, Statue, buy pads, entrance

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Crest = require(ReplicatedStorage.Shared.Crest)
local Build = require(script.Parent.Build)
local Props = require(script.Parent.Props)
local C = Build.Colors

-- Modern stadium palette: light metal roofs with glass, dark cladding, seats in the club colour.
local METAL = Color3.fromRGB(225, 228, 234)
local CLAD = Color3.fromRGB(58, 62, 74)
local function seatShade(col: Color3, k: number): Color3
	return col:Lerp(Color3.new(0, 0, 0), k)
end
local function metal(part: BasePart): BasePart
	part.Material = Enum.Material.Metal
	return part
end

export type At = (x: number, y: number, z: number) -> CFrame
export type Theme = { primary: Color3, secondary: Color3, name: string?, crest: Crest.CrestData? }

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
local SEAT_ROT = CFrame.Angles(0, math.pi / 2, 0) -- the seat's front (LookVector) points toward the pitch (frame -X)

-- A real Seat you can sit on (walk onto it, or jump on it, and your avatar sits down facing the pitch).
local function seat(m: Model, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, name: string?): Seat
	local s = Instance.new("Seat")
	s.Name = name or "StadiumSeat"
	s.Anchored = true
	s.Size = size
	s.CFrame = cf
	s.Color = color
	s.Material = material or Enum.Material.SmoothPlastic
	s.CanCollide = true
	s.CanTouch = true
	s.CastShadow = size.Magnitude > 4
	s.Parent = m
	return s
end

local function stand(m: Model, at: At, theme: Theme, side: string)
	local s = STANDS[side]
	local f = frame(at, s.x, s.z, s.yaw)
	local seats = math.floor(s.length / 5.8)
	for tier = 0, TIERS - 1 do
		local x = tier * TIER_DEPTH
		Build.part(m, Vector3.new(TIER_DEPTH, 1.5 + tier * 1.8, s.length), f(x, 0.75 + tier * 0.9, 0), C.Concrete, { material = Enum.Material.Concrete })
		for i = 0, seats - 1 do
			local z = -s.length / 2 + 3 + i * (s.length - 6) / math.max(1, seats - 1)
			local col = if tier == 2 then theme.secondary else seatShade(theme.primary, if i % 2 == 0 then 0 else 0.12)
			seat(m, Vector3.new(2, 1, 3.5), f(x - 0.4, 2 + tier * 1.8, z) * SEAT_ROT, col)
		end
	end
	-- back wall: dark metal cladding with a thin club-colour stripe
	Build.part(m, Vector3.new(1, 13, s.length), f(TIERS * TIER_DEPTH, 6.5, 0), CLAD, { material = Enum.Material.Metal })
	Build.part(m, Vector3.new(1.1, 0.8, s.length), f(TIERS * TIER_DEPTH, 10, 0), theme.primary, { collide = false, material = Enum.Material.Metal })
	-- the club badge on the outside of the stand
	if theme.crest then
		local board = Build.part(m, Vector3.new(0.4, 9, 9), f(TIERS * TIER_DEPTH + 0.7, 6.5, 0), CLAD, { collide = false, material = Enum.Material.Metal })
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Right -- local +X: facing away from the pitch
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 30
		sg.LightInfluence = 0.4
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.fromScale(1, 1)
		holder.Parent = sg
		Crest.render(holder, theme.crest)
		sg.Parent = board
	end
end

local function standRoof(m: Model, at: At, theme: Theme, side: string)
	local s = STANDS[side]
	local f = frame(at, s.x, s.z, s.yaw)
	local depth = TIERS * TIER_DEPTH + 3
	metal(Build.part(m, Vector3.new(depth * 0.55, 1, s.length + 4), f(depth * 0.725 - 1, 16, 0), METAL))
	Build.part(m, Vector3.new(depth * 0.45, 0.4, s.length + 4), f(depth * 0.225 - 1, 16.2, 0), C.Glass, { transparency = 0.45 })
	metal(Build.part(m, Vector3.new(1.2, 1.2, s.length + 4), f(-1, 16, 0), METAL))
	Build.part(m, Vector3.new(0.4, 0.5, s.length + 4), f(-1.7, 16, 0), theme.primary, { collide = false })
	for _, z in { -s.length / 2, s.length / 2 } do
		metal(Build.part(m, Vector3.new(0.8, 16, 0.8), f(depth - 2, 8, z), CLAD))
	end
end

local function smallGoal(m: Model, at: At, z: number, color: Color3)
	for _, x in { -6, 6 } do
		Build.part(m, Vector3.new(0.6, 5, 0.6), at(x, 2.5, z), color)
	end
	Build.part(m, Vector3.new(12.6, 0.6, 0.6), at(0, 5, z), color)
end

local function hut(m: Model, at: At, x: number, z: number, size: Vector3, wall: Color3, roof: Color3, text: string, signColor: Color3?)
	Build.part(m, size, at(x, size.Y / 2, z), wall, { material = Enum.Material.Brick })
	Build.part(m, Vector3.new(size.X + 2, 1, size.Z + 2), at(x, size.Y + 0.5, z), roof, { material = Enum.Material.Metal })
	Build.part(m, Vector3.new(4, 6, 0.4), at(x, 3, z + size.Z / 2 + 0.1), C.Dark, { material = Enum.Material.Wood })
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
-- mats picks the materials for the walls, floor and roof (default: smooth walls, wooden floor).
local function room(m: Model, at: At, x: number, z: number, size: Vector3, wall: Color3, roof: Color3, floor: Color3, text: string, signColor: Color3?, mats: { wall: Enum.Material?, floor: Enum.Material?, roof: Enum.Material? }?)
	local w, h, d = size.X, size.Y, size.Z
	local door = 7
	local wallProps = { material = (mats and mats.wall) or Enum.Material.SmoothPlastic }
	local roofProps = { material = (mats and mats.roof) or Enum.Material.SmoothPlastic }
	Build.part(m, Vector3.new(w, 0.4, d), at(x, 0.2, z), floor, { material = (mats and mats.floor) or Enum.Material.WoodPlanks })
	Build.part(m, Vector3.new(w, h, 1), at(x, h / 2, z - d / 2 + 0.5), wall, wallProps) -- back
	Build.part(m, Vector3.new(1, h, d), at(x - w / 2 + 0.5, h / 2, z), wall, wallProps) -- left
	Build.part(m, Vector3.new(1, h, d), at(x + w / 2 - 0.5, h / 2, z), wall, wallProps) -- right
	local side = (w - door) / 2
	Build.part(m, Vector3.new(side, h, 1), at(x - w / 2 + side / 2, h / 2, z + d / 2 - 0.5), wall, wallProps)
	Build.part(m, Vector3.new(side, h, 1), at(x + w / 2 - side / 2, h / 2, z + d / 2 - 0.5), wall, wallProps)
	Build.part(m, Vector3.new(door, h - 8, 1), at(x, 8 + (h - 8) / 2, z + d / 2 - 0.5), wall, wallProps) -- above the door
	Build.part(m, Vector3.new(door + 1, 0.6, 1.4), at(x, 8.2, z + d / 2 - 0.3), roof, roofProps) -- door frame
	local top = Build.part(m, Vector3.new(w + 2, 1, d + 2), at(x, h + 0.5, z), roof, roofProps)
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

-- Trees: free Toolbox trees (oak, birch, pine...), with a simple block tree as fallback.
local TREE_KINDS = { "Oak1", "Birch2", "Oak2", "Branched1", "Oak3", "Birch3", "Pine2", "Branched2" }
local function tree(m: Model, at: At, x: number, z: number, h: number)
	local kind = TREE_KINDS[(math.floor(x * 7 + z * 3) % #TREE_KINDS) + 1]
	local model = Props.make("park/TreePack", at(x, 0, z) * CFrame.Angles(0, math.rad((x * 31 + z * 17) % 360), 0), h * 2 + 6, false, kind)
	if model then
		model.Parent = m
		return
	end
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
	local goals = Instance.new("Model")
	goals.Name = "DirtGoals"
	goals.Parent = m
	smallGoal(goals, at, NORTH_EDGE + 1, C.Wood)
	smallGoal(goals, at, SOUTH_EDGE - 1, C.Wood)
end

Builders.TicketBooth = function(m, at, theme)
	npcSpot(m, at(32, 3, 57.5), "Tickets", "Ticket Seller")
	-- free Toolbox ticket booth, with the club-coloured sign on top; a block booth if it is missing
	local booth = Props.make("tickets/TicketBoothBig", at(32, 0, 52) * CFrame.Angles(0, math.pi, 0), 10, true)
	if booth then
		booth.Parent = m
	else
		Build.part(m, Vector3.new(10, 8, 8), at(32, 4, 52), theme.primary)
		Build.part(m, Vector3.new(6, 3, 0.4), at(32, 5, 56.1), C.Glass, { transparency = 0.4 })
		Build.part(m, Vector3.new(12, 1, 10), at(32, 8.5, 52), theme.secondary)
	end
	local s = Build.part(m, Vector3.new(9, 2, 0.4), at(32, 11, 56), theme.secondary)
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
	-- centre circle and spot
	local R, N = 7, 28
	for i = 0, N - 1 do
		local a = (i + 0.5) / N * math.pi * 2
		local seg = Build.part(m, Vector3.new(0.4, 0.05, 2 * math.pi * R / N + 0.1), at(math.cos(a) * R, 0.3, PITCH_Z + math.sin(a) * R) * CFrame.Angles(0, -a, 0), C.White, { collide = false })
		seg.CastShadow = false
	end
	Build.part(m, Vector3.new(0.8, 0.05, 0.8), at(0, 0.31, PITCH_Z), C.White, { collide = false, shape = Enum.PartType.Cylinder }).CFrame = at(0, 0.31, PITCH_Z) * CFrame.Angles(0, 0, math.pi / 2)
	-- penalty boxes, goal boxes and penalty spots at both ends
	for _, dir in { 1, -1 } do
		local edge = if dir == 1 then NORTH_EDGE else SOUTH_EDGE
		local bw, bd = 26, 9
		line(bw, 0.4, 0, edge + dir * bd)
		line(0.4, bd, -bw / 2, edge + dir * bd / 2)
		line(0.4, bd, bw / 2, edge + dir * bd / 2)
		local gw, gd = 14, 3.5
		line(gw, 0.4, 0, edge + dir * gd)
		line(0.4, gd, -gw / 2, edge + dir * gd / 2)
		line(0.4, gd, gw / 2, edge + dir * gd / 2)
		line(0.8, 0.8, 0, edge + dir * 6.5)
	end
	-- real goals (free Toolbox model) instead of the wooden starter ones
	local dirt = m.Parent and m.Parent:FindFirstChild("DirtPitch")
	local old = dirt and dirt:FindFirstChild("DirtGoals")
	local placed = 0
	for _, dir in { 1, -1 } do
		local edge = if dir == 1 then NORTH_EDGE else SOUTH_EDGE
		-- the model's open side faces -Z; turn it to face the pitch
		local yaw = if dir == 1 then math.pi else 0
		local g = Props.make("pitch/Goal2", at(0, 0, edge - dir * 2.5) * CFrame.Angles(0, yaw, 0), 13, false)
		if g then
			g.Parent = m
			placed += 1
		end
	end
	if old and placed == 2 then
		old:Destroy()
	end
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
	-- walk-in locker room; lockers and bench come from Props
	room(m, at, -58, 45, Vector3.new(24, 11, 16), C.Concrete, theme.primary, C.Path, "LOCKER ROOM", theme.secondary, { wall = Enum.Material.Concrete, floor = Enum.Material.WoodPlanks })
end

Builders.Floodlights = function(m, at, _theme)
	for _, x in { -32, 32 } do
		for _, z in { NORTH_EDGE - 5, SOUTH_EDGE + 5 } do
			metal(Build.part(m, Vector3.new(1.2, 30, 1.2), at(x, 15, z), CLAD))
			local lamp = Build.part(m, Vector3.new(6, 3, 1.5), at(x, 31, z), Color3.fromRGB(255, 250, 235), { material = Enum.Material.Neon, transparency = 0.2 })
			Build.light(lamp, Color3.fromRGB(255, 245, 220), 60, 1.2, true)
			local head = Props.make("lights/Floodlight2", CFrame.lookAt(at(x, 29.5, z).Position, at(0, 29.5, PITCH_Z).Position), 7)
			if head then
				head.Parent = m
				lamp.Transparency = 1
			end
		end
	end
end

-- "Main Stand" (west), comes with its own roof.
Builders.SmallStand = function(m, at, theme)
	stand(m, at, theme, "West")
	standRoof(m, at, theme, "West")
end

Builders.SnackKiosk = function(m, at, theme)
	Build.part(m, Vector3.new(10, 7, 8), at(55, 3.5, 30), C.White, { material = Enum.Material.WoodPlanks })
	Build.part(m, Vector3.new(11, 0.6, 9), at(55, 7.3, 30), theme.secondary, { material = Enum.Material.Metal })
	Build.part(m, Vector3.new(12, 0.5, 3), at(55, 6, 35), theme.primary, { material = Enum.Material.Metal })
	local s = Build.part(m, Vector3.new(8, 2, 0.4), at(55, 9, 34), C.Yellow)
	label(s, "SNACKS")
	Build.part(m, Vector3.new(3, 3, 3), at(55, 11.5, 30), C.Orange, { shape = Enum.PartType.Ball })
end

Builders.Academy = function(m, at, theme)
	-- walk-in youth academy: a classroom with a tactics board, desks and benches
	room(m, at, 45, -82, Vector3.new(32, 13, 22), C.White, theme.primary, C.Path, "YOUTH ACADEMY", theme.secondary, { wall = Enum.Material.Brick, floor = Enum.Material.WoodPlanks })
	-- the inside face of the back wall is at z = -92
	local board = Build.part(m, Vector3.new(13, 4.6, 0.3), at(45, 7.1, -91.8), Color3.fromRGB(28, 92, 62))
	Build.sign(board, Enum.NormalId.Back, "⚽ TACTICS ⚽", C.White)
	Build.part(m, Vector3.new(13.6, 0.4, 0.5), at(45, 9.6, -91.8), C.Wood, { material = Enum.Material.Wood })
	-- teacher's desk in front of the board
	Build.part(m, Vector3.new(6.2, 0.3, 2.3), at(45, 3.5, -87.6), C.Wood, { material = Enum.Material.Wood })
	for _, dx in { -2.8, 2.8 } do
		Build.part(m, Vector3.new(0.3, 3, 2.1), at(45 + dx, 1.9, -87.6), C.Wood, { material = Enum.Material.WoodPlanks })
	end
	-- two rows of student desks, each with a bench seat facing the tactics board
	for _, z in { -84, -78 } do
		for _, x in { 36, 45, 54 } do
			Build.part(m, Vector3.new(4.4, 0.25, 1.8), at(x, 3.2, z), C.Wood, { material = Enum.Material.Wood })
			for _, dx in { -1.9, 1.9 } do
				Build.part(m, Vector3.new(0.25, 2.8, 1.8), at(x + dx, 1.8, z), C.Wood, { material = Enum.Material.WoodPlanks })
			end
			seat(m, Vector3.new(4.4, 0.5, 1.0), at(x, 1.65, z + 1.9), C.Wood, Enum.Material.Wood, "ClassSeat")
			for _, dx in { -1.7, 1.7 } do
				Build.part(m, Vector3.new(0.3, 1.0, 0.8), at(x + dx, 0.9, z + 1.9), C.Wood, { material = Enum.Material.WoodPlanks })
			end
		end
	end
	-- changing benches along the side wall, facing the room
	for _, z in { -86, -78 } do
		seat(m, Vector3.new(4.2, 0.6, 1.2), at(58.6, 1.7, z) * SEAT_ROT, C.Wood, Enum.Material.Wood, "ClassSeat")
		for _, dz in { -1.5, 1.5 } do
			Build.part(m, Vector3.new(0.9, 1.0, 0.3), at(58.6, 0.9, z + dz), C.Wood, { material = Enum.Material.WoodPlanks })
		end
	end
	-- small training pitch next to it
	local pitch = Build.part(m, Vector3.new(26, 0.3, 18), at(0, 0.1, -90), C.Grass)
	pitch.Material = Enum.Material.Grass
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
	room(m, at, -55, 85, Vector3.new(24, 11, 20), theme.secondary, theme.primary, C.Path, "FAN SHOP", C.White, { wall = Enum.Material.Brick, floor = Enum.Material.WoodPlanks })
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
		Build.part(m, Vector3.new(1.2, 22, 1.2), at(x, 11, z), C.Dark, { material = Enum.Material.Metal })
	end
	local board = Build.part(m, Vector3.new(24, 9, 1.4), at(0, 24, z), C.Dark, { material = Enum.Material.Metal })
	Build.sign(board, Enum.NormalId.Back, "HOME 0 - 0 AWAY", Color3.fromRGB(255, 230, 80))
	Build.part(m, Vector3.new(25, 1, 2), at(0, 29, z), theme.primary, { material = Enum.Material.Metal })
end

Builders.TrophyRoom = function(m, at, theme)
	-- walk-in trophy room: cups on marble plinths in glass cases (cups come from Props)
	room(m, at, 62, 50, Vector3.new(18, 11, 14), C.White, theme.primary, C.Path, "TROPHY ROOM", theme.secondary, { wall = Enum.Material.Marble, floor = Enum.Material.Marble })
	for _, x in { 56, 62, 68 } do
		Build.part(m, Vector3.new(3, 3, 3), at(x, 1.9, 45.5), C.White, { material = Enum.Material.Marble })
		Build.part(m, Vector3.new(3.2, 4, 3.2), at(x, 5.4, 45.5), C.Glass, { transparency = 0.75, collide = false })
		local spot = Build.part(m, Vector3.new(1, 0.2, 1), at(x, 10.6, 45.5), C.White, { transparency = 1, collide = false })
		Build.light(spot, Color3.fromRGB(255, 235, 200), 8, 1.2, true)
	end
	-- giant golden cup on the roof
	local gold = Color3.fromRGB(230, 185, 70)
	Build.part(m, Vector3.new(3, 1, 3), at(62, 12.5, 50), gold, { material = Enum.Material.Metal })
	Build.part(m, Vector3.new(1, 3, 1), at(62, 14.5, 50), gold, { material = Enum.Material.Metal })
	Build.part(m, Vector3.new(5, 4, 5), at(62, 18, 50), gold, { material = Enum.Material.Metal, shape = Enum.PartType.Cylinder })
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
		Build.part(m, Vector3.new(6.4, 0.6, 10.4), f(TIERS * TIER_DEPTH + 3, 22.3, z), theme.secondary, { material = Enum.Material.Metal })
	end
	local s = Build.part(m, Vector3.new(0.4, 2.4, 20), f(TIERS * TIER_DEPTH - 0.4, 23.8, 0), C.Dark)
	Build.sign(s, Enum.NormalId.Front, "VIP", Color3.fromRGB(255, 210, 60))
	Build.sign(s, Enum.NormalId.Back, "VIP", Color3.fromRGB(255, 210, 60))
end

Builders.StadiumFinish = function(m, at, theme)
	-- four corner towers + a giant club banner over the south stand
	for _, x in { -40, 40 } do
		for _, z in { NORTH_EDGE - 15, SOUTH_EDGE + 19 } do
			Build.part(m, Vector3.new(6, 30, 6), at(x, 15, z), CLAD, { material = Enum.Material.Metal })
			Build.part(m, Vector3.new(6.2, 2, 6.2), at(x, 22, z), theme.primary, { material = Enum.Material.Metal })
			metal(Build.part(m, Vector3.new(7, 2, 7), at(x, 31, z), METAL))
		end
	end
	local banner = Build.part(m, Vector3.new(40, 6, 0.6), at(0, 32, SOUTH_EDGE + 26), CLAD, { material = Enum.Material.Fabric })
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

Builders.Fountain = function(m, at, _theme)
	-- paved plaza; the fountain itself (it grows with the club) comes from Props
	local plaza = Build.part(m, Vector3.new(0.3, 22, 22), at(14, 0.12, 66) * CFrame.Angles(0, 0, math.rad(90)), C.Path, { shape = Enum.PartType.Cylinder })
	plaza.Material = Enum.Material.Cobblestone
end

Builders.PracticeGoals = function(m, at, theme)
	-- training ground: two practice goals (free Toolbox model; white block goals as fallback) and a slalom of cones.
	-- Benches, the ball and corner flags come from Props.
	for _, z in { -78, -96 } do
		-- the goal model's open side faces -Z; turn it to face the training ground (+X)
		local g = Props.make("pitch/Goal1", at(-66, 0, z) * CFrame.Angles(0, -math.pi / 2, 0), 10, true)
		if g then
			g.Parent = m
		else
			Build.part(m, Vector3.new(0.6, 6, 14), at(-64, 3, z), C.White, { transparency = 0.45 })
			Build.part(m, Vector3.new(4, 0.6, 14), at(-62, 6, z), theme.primary)
			for _, dz in { -7, 7 } do
				Build.part(m, Vector3.new(4, 6, 0.4), at(-62, 3, z + dz), C.White, { transparency = 0.5 })
			end
		end
	end
	-- dribble slalom: a zig-zag line of cones across the training ground
	for i = 0, 5 do
		local x = -59 + (if i % 2 == 0 then 1.6 else -1.6)
		local z = -97 + i * 3.6
		local cone = Build.part(m, Vector3.new(1.8, 1.5, 1.5), at(x, 0.85, z) * CFrame.Angles(0, 0, math.rad(90)), C.Orange, { collide = false, shape = Enum.PartType.Cylinder })
		cone.Name = "Cone"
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
	room(m, at, -68, -15, Vector3.new(18, 12, 26), C.Concrete, theme.primary, C.Dark, "GYM", theme.secondary, { wall = Enum.Material.Concrete, floor = Enum.Material.WoodPlanks })
	for i = 0, 2 do
		local z = -24 + i * 6
		Build.part(m, Vector3.new(5, 1, 2), at(-74, 1.6, z), theme.secondary, { material = Enum.Material.Fabric }) -- bench
		Build.part(m, Vector3.new(0.4, 0.4, 5), at(-72, 3.2, z), C.Dark, { material = Enum.Material.Metal }) -- barbell
		for _, dz in { -2.4, 2.4 } do
			Build.part(m, Vector3.new(1.6, 1.6, 0.5), at(-72, 3.2, z + dz), C.Dark, { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal })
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
	-- walk-in medical room; beds and first aid kit come from Props
	room(m, at, -68, 16, Vector3.new(16, 10, 14), C.White, C.Red, C.Path, "MEDICAL", nil, { wall = Enum.Material.Plaster, floor = Enum.Material.Pavement })
	Build.part(m, Vector3.new(4, 1.2, 0.4), at(-68, 16.5, 23.2), C.Red)
	Build.part(m, Vector3.new(1.2, 4, 0.4), at(-68, 16.5, 23.2), C.Red)
end

Builders.Parking = function(m, at, _theme)
	Build.part(m, Vector3.new(20, 0.2, 50), at(71, 0.1, -40), C.Dark, { material = Enum.Material.Asphalt })
	for i = 0, 4 do
		Build.part(m, Vector3.new(6, 0.05, 0.4), at(64, 0.25, -60 + i * 10), C.White, { collide = false })
	end
	-- the cars come from Props and get nicer as the club grows
end

Builders.ClubBus = function(m, at, theme)
	Build.part(m, Vector3.new(7, 7, 22), at(76, 4.2, -40), theme.primary, { material = Enum.Material.Metal })
	Build.part(m, Vector3.new(7.2, 2, 20), at(76, 5.5, -40), C.Glass, { transparency = 0.3 })
	Build.part(m, Vector3.new(7.3, 1.2, 22.2), at(76, 2, -40), theme.secondary, { material = Enum.Material.Metal })
	for _, z in { -48, -32 } do
		for _, x in { 72.4, 79.6 } do
			Build.part(m, Vector3.new(1, 2.6, 2.6), at(x, 1.3, z) * CFrame.Angles(0, 0, 0), C.Dark, { shape = Enum.PartType.Cylinder })
		end
	end
	local s = Build.part(m, Vector3.new(0.4, 1.6, 12), at(79.7, 7, -40), C.White)
	Build.sign(s, Enum.NormalId.Right, string.upper(theme.name or "TEAM BUS"), C.Dark)
end

Builders.ClubStatue = function(m, at, theme)
	Build.part(m, Vector3.new(7, 4, 7), at(-42, 2, 66), C.Concrete, { material = Enum.Material.Concrete })
	local gold = Color3.fromRGB(255, 200, 50)
	-- the statue itself comes from Props
	local plate = Build.part(m, Vector3.new(6, 1.4, 0.3), at(-42, 2, 69.6), C.Dark)
	Build.sign(plate, Enum.NormalId.Back, string.upper(theme.name or "LEGEND"), gold)
end

Builders.YouthDorms = function(m, at, theme)
	-- walk-in chill area: sofa, TV, bean bags, games table (sofa and drinks machine come from Props)
	room(m, at, 75, -88, Vector3.new(16, 11, 20), theme.secondary, theme.primary, C.Path, "DORMS", nil, { wall = Enum.Material.Brick, floor = Enum.Material.WoodPlanks })
	local rug = Build.part(m, Vector3.new(8, 0.1, 6), at(75, 0.45, -90), theme.primary, { collide = false })
	rug.Material = Enum.Material.Fabric
	local tv = Build.part(m, Vector3.new(7, 4, 0.3), at(75, 5.5, -97.3), C.Dark)
	Build.sign(tv, Enum.NormalId.Front, "⚽ MATCH OF THE DAY", Color3.fromRGB(120, 255, 140))
	for i, x in { 71, 79 } do -- bean bags
		local bag = Build.part(m, Vector3.new(2.6, 2, 2.6), at(x, 1.4, -86), if i == 1 then theme.primary else theme.secondary, { shape = Enum.PartType.Ball })
		bag.Material = Enum.Material.Fabric
	end
	-- table football
	Build.part(m, Vector3.new(4, 0.6, 2.4), at(80, 3, -81), C.Grass)
	Build.part(m, Vector3.new(4.2, 1, 2.6), at(80, 2.4, -81), C.Wood)
	for _, dx in { -1.6, 1.6 } do
		for _, dz in { -1, 1 } do
			Build.part(m, Vector3.new(0.3, 2.2, 0.3), at(80 + dx, 1.3, -81 + dz), C.Wood)
		end
	end
end

Builders.PressBox = function(m, at, theme)
	local f = frame(at, STANDS.East.x, STANDS.East.z, STANDS.East.yaw)
	metal(Build.part(m, Vector3.new(6, 5, 24), f(TIERS * TIER_DEPTH + 3.5, 15.5, 0), CLAD))
	Build.part(m, Vector3.new(0.4, 2.6, 22), f(TIERS * TIER_DEPTH + 0.4, 15.8, 0), C.Glass, { transparency = 0.3 })
	local s = Build.part(m, Vector3.new(0.4, 2, 14), f(TIERS * TIER_DEPTH + 6.7, 16, 0), theme.primary)
	Build.sign(s, Enum.NormalId.Front, "PRESS", C.White)
end

Builders.MerchStall = function(m, at, theme)
	-- walk-in market: food stands and club merch inside (models from Props), with a snack seller
	room(m, at, -72, 64, Vector3.new(14, 10, 16), C.White, theme.primary, C.Path, "MARKET", theme.secondary, { wall = Enum.Material.WoodPlanks, floor = Enum.Material.WoodPlanks, roof = Enum.Material.Metal })
	npcSpot(m, at(-72, 3.2, 61), "Snacks", "Market Max")
end

Builders.TicketGates = function(m, at, theme)
	for _, x in { -18, -10, 10, 18 } do
		Build.part(m, Vector3.new(1.4, 3.4, 3), at(x, 1.7, 104), theme.secondary, { collide = false, material = Enum.Material.Metal })
		Build.part(m, Vector3.new(3, 0.3, 0.3), at(x + 1.5, 2.8, 104), C.Concrete, { collide = false, material = Enum.Material.Metal })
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
		Build.part(m, Vector3.new(1.4, 22, 1.4), at(x, 11, z), C.Dark, { material = Enum.Material.Metal })
	end
	local screen = Build.part(m, Vector3.new(30, 12, 1), at(0, 26, z), C.Dark, { material = Enum.Material.Metal })
	Build.sign(screen, Enum.NormalId.Front, "⚽ GOAL! ⚽", Color3.fromRGB(120, 255, 140))
	Build.part(m, Vector3.new(31, 1, 2), at(0, 32.5, z), theme.primary, { material = Enum.Material.Metal })
end

---------------------------------------------------------------- stadium levels (after Stadium Finish)
-- The stadium grows upward: each new tier sits on the roof of the one below, inside the same footprint.

local GOLD = Color3.fromRGB(196, 168, 110) -- soft champagne, not shiny yellow
local SIDES = { "West", "East", "North", "South" }
local TOWERS = { { -40, NORTH_EDGE - 15 }, { 40, NORTH_EDGE - 15 }, { -40, SOUTH_EDGE + 19 }, { 40, SOUTH_EDGE + 19 } }

local function tierBase(k: number): number
	return 16.5 + (k - 1) * 14.5
end

-- Upper tier k (1 = second deck, 2 = third, 3 = fourth) on one side.
local function upperTier(m: Model, at: At, theme: Theme, side: string, k: number)
	local s = STANDS[side]
	local f = frame(at, s.x, s.z, s.yaw)
	local base = tierBase(k)
	local seats = math.floor(s.length / 5.8)
	for row = 0, 5 do
		local x = 1 + row * 3.2
		local h = 1.5 + row * 1.6
		Build.part(m, Vector3.new(3.2, h, s.length), f(x, base + h / 2, 0), C.Concrete, { material = Enum.Material.Concrete })
		for i = 0, seats - 1 do
			local z = -s.length / 2 + 3 + i * (s.length - 6) / math.max(1, seats - 1)
			local col = if row == 3 then theme.secondary else seatShade(theme.primary, if i % 2 == 0 then 0.05 * k else 0.05 * k + 0.12)
			seat(m, Vector3.new(2, 1, 3.5), f(x - 0.4, base + h + 0.5, z) * SEAT_ROT, col)
		end
	end
	Build.part(m, Vector3.new(1, 13, s.length), f(20, base + 6.5, 0), CLAD, { material = Enum.Material.Metal })
	for _, z in { -s.length / 2 + 0.5, s.length / 2 - 0.5 } do -- end walls: glass with a metal frame
		Build.part(m, Vector3.new(21, 13, 1), f(10, base + 6.5, z), C.Glass, { transparency = 0.5 })
		metal(Build.part(m, Vector3.new(21, 0.6, 1.2), f(10, base + 13, z), METAL))
	end
	Build.part(m, Vector3.new(0.6, 1.2, s.length), f(-0.8, base + 0.6, 0), CLAD, { collide = false })
	Build.part(m, Vector3.new(0.7, 0.3, s.length), f(-0.8, base + 1.1, 0), theme.primary, { collide = false })
end

-- Roof over upper tier k on one side.
local function tierRoof(m: Model, at: At, theme: Theme, side: string, k: number)
	local s = STANDS[side]
	local f = frame(at, s.x, s.z, s.yaw)
	local y = tierBase(k) + 14
	metal(Build.part(m, Vector3.new(14, 1, s.length + 4), f(16, y, 0), METAL))
	Build.part(m, Vector3.new(10, 0.4, s.length + 4), f(4, y + 0.2, 0), C.Glass, { transparency = 0.45 })
	metal(Build.part(m, Vector3.new(1.2, 1.2, s.length + 4), f(-1, y, 0), METAL))
	for _, z in { -s.length / 2 - 1.4, s.length / 2 + 1.4 } do
		metal(Build.part(m, Vector3.new(24, 0.6, 1.2), f(11, y + 0.6, z), CLAD))
	end
end

local function roofFront(at: At, side: string, _y: number): (At, number)
	local s = STANDS[side]
	return frame(at, s.x, s.z, s.yaw), s.length
end

Builders.StadiumLv2 = function(m, at, theme)
	upperTier(m, at, theme, "West", 1)
end
Builders.StadiumLv3 = function(m, at, theme)
	upperTier(m, at, theme, "East", 1)
end
Builders.StadiumLv4 = function(m, at, theme)
	upperTier(m, at, theme, "North", 1)
	upperTier(m, at, theme, "South", 1)
end
Builders.StadiumLv5 = function(m, at, theme)
	-- roof over the second decks with a glowing LED ring along the front
	for _, side in SIDES do
		tierRoof(m, at, theme, side, 1)
		local f, len = roofFront(at, side, 0)
		local led = Build.part(m, Vector3.new(0.4, 0.5, len + 4), f(-1.8, tierBase(1) + 13.6, 0), theme.primary, { material = Enum.Material.Neon, transparency = 0.25, collide = false })
		led.CastShadow = false
	end
end
Builders.StadiumLv6 = function(m, at, _theme)
	-- rows of floodlights on the front of the new roof
	for _, side in SIDES do
		local f, len = roofFront(at, side, 0)
		local y = tierBase(1) + 16
		for i = -2, 2 do
			local z = i * (len / 5)
			local lamp = Build.part(m, Vector3.new(1, 1, 1), f(0, y, z), C.White, { transparency = 1, collide = false })
			if i % 2 == 0 then
				Build.light(lamp, Color3.fromRGB(255, 250, 235), 45, 1)
			end
			-- the model looks along -Z of its frame; turn it to face the pitch (-X of the stand frame)
			local head = Props.make("lights/Floodlight2", f(1, y - 1, z) * CFrame.Angles(0, math.rad(-90), 0), 5)
			if head then
				head.Parent = m
			else
				Build.part(m, Vector3.new(1, 2.4, 5), f(0, y, z), Color3.fromRGB(255, 250, 235), { material = Enum.Material.Neon, collide = false })
			end
		end
	end
end
Builders.StadiumLv7 = function(m, at, theme)
	-- giant screens on top of the four corner towers, facing the pitch
	local centre = at(0, 44, PITCH_Z).Position
	for i, t in TOWERS do
		local pos = at(t[1], 44, t[2]).Position
		local cf = CFrame.lookAt(pos, Vector3.new(centre.X, pos.Y, centre.Z))
		Build.part(m, Vector3.new(1.4, 8, 1.4), cf * CFrame.new(0, -8, 1), C.Dark)
		local screen = Build.part(m, Vector3.new(16, 9, 1), cf, C.Dark)
		metal(Build.part(m, Vector3.new(17, 10, 0.6), cf * CFrame.new(0, 0, 0.6), CLAD))
		Build.part(m, Vector3.new(17, 0.5, 0.7), cf * CFrame.new(0, -4.8, 0.5), theme.primary)
		local text = ({ "⚽ GOAL! ⚽", string.upper(theme.name or "HOME"), "HOME 0 - 0 AWAY", "🔥 WHAT A SHOT 🔥" })[i]
		Build.sign(screen, Enum.NormalId.Front, text, Color3.fromRGB(120, 255, 140))
	end
end
Builders.StadiumLv8 = function(m, at, theme)
	upperTier(m, at, theme, "West", 2)
	upperTier(m, at, theme, "East", 2)
end
Builders.StadiumLv9 = function(m, at, theme)
	upperTier(m, at, theme, "North", 2)
	upperTier(m, at, theme, "South", 2)
end
Builders.StadiumLv10 = function(m, at, theme)
	for _, side in SIDES do
		tierRoof(m, at, theme, side, 2)
	end
	-- a grand arch over the whole stadium
	local R, H, N = 60, 78, 30
	local function point(i: number): Vector3
		local t = math.pi * i / N
		return at(-R * math.cos(t), H * math.sin(t), PITCH_Z).Position
	end
	for i = 0, N - 1 do
		local a, b = point(i), point(i + 1)
		local seg = Build.part(m, Vector3.new(2.2, 2.2, (b - a).Magnitude + 0.6), CFrame.lookAt((a + b) / 2, b), METAL, { collide = false })
		seg.Material = Enum.Material.Metal
		local _ = theme
	end
	for _, x in { -R, R } do
		Build.part(m, Vector3.new(6, 3, 6), at(x, 1.5, PITCH_Z), C.Concrete)
	end
end
Builders.StadiumLv11 = function(m, at, theme)
	-- fireworks launchers on the corner towers
	for _, t in TOWERS do
		local p = Build.part(m, Vector3.new(3, 2, 3), at(t[1], 50, t[2]), CLAD)
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(0, 1, 0)
		att.Parent = p
		local pe = Instance.new("ParticleEmitter")
		pe.Color = ColorSequence.new(theme.primary, theme.secondary)
		pe.LightEmission = 1
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
		pe.Lifetime = NumberRange.new(1.2, 2)
		pe.Speed = NumberRange.new(35, 50)
		pe.SpreadAngle = Vector2.new(18, 18)
		pe.Acceleration = Vector3.new(0, -30, 0)
		pe.Rate = 4
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Parent = att
	end
end
Builders.StadiumLv12 = function(m, at, _theme)
	-- golden trim on every roof front and golden domes on the towers
	for _, side in SIDES do
		local f, len = roofFront(at, side, 0)
		for _, y in { 16, tierBase(1) + 14, tierBase(2) + 14 } do
			Build.part(m, Vector3.new(0.8, 0.8, len + 4.4), f(-1.6, y + 1.1, 0), GOLD, { material = Enum.Material.Metal, collide = false })
		end
	end
	for _, t in TOWERS do
		Build.part(m, Vector3.new(5, 5, 5), at(t[1], 34, t[2]), GOLD, { shape = Enum.PartType.Ball, material = Enum.Material.Metal })
	end
end
Builders.StadiumLv13 = function(m, at, theme)
	upperTier(m, at, theme, "West", 3)
	upperTier(m, at, theme, "East", 3)
end
Builders.StadiumLv14 = function(m, at, theme)
	upperTier(m, at, theme, "North", 3)
	upperTier(m, at, theme, "South", 3)
end
Builders.StadiumLv15 = function(m, at, theme)
	-- top roof with a glowing crown, giant club name at both ends and light beams into the sky
	local top = tierBase(3) + 14
	for _, side in SIDES do
		tierRoof(m, at, theme, side, 3)
		local f, len = roofFront(at, side, 0)
		Build.part(m, Vector3.new(0.8, 1.6, len + 4), f(-1.2, top, 0), CLAD, { collide = false })
		Build.part(m, Vector3.new(0.5, 0.4, len + 4), f(-1.7, top - 0.4, 0), theme.primary, { material = Enum.Material.Neon, transparency = 0.25, collide = false })
		Build.part(m, Vector3.new(0.8, 0.8, len + 4.4), f(-1.6, top + 1.6, 0), GOLD, { material = Enum.Material.Metal, collide = false })
		for i = -3, 3 do -- slim masts with small club flags
			metal(Build.part(m, Vector3.new(0.5, 7, 0.5), f(20, top + 4, i * (len / 7)), METAL, { collide = false }))
			Build.part(m, Vector3.new(0.2, 1.6, 2.4), f(20, top + 6.6, i * (len / 7) + 1.4), theme.primary, { collide = false })
		end
	end
	for _, side in { "North", "South" } do
		local f = roofFront(at, side, 0)
		local banner = Build.part(m, Vector3.new(1, 8, 44), f(18, top + 6, 0), CLAD)
		label(banner, string.upper(theme.name or "LEGEND STADIUM"), C.White)
	end
	for _, t in TOWERS do
		local beam = Build.part(m, Vector3.new(1, 120, 1), at(t[1], 95, t[2]) * CFrame.Angles(math.rad(if t[2] < 0 then 8 else -8), 0, math.rad(if t[1] < 0 then -8 else 8)), Color3.fromRGB(255, 255, 230), { material = Enum.Material.Neon, transparency = 0.88, collide = false })
		beam.CastShadow = false
	end
end

return Builders
