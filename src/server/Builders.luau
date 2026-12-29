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
	if not name then
		-- stadium seats: a curved-looking back in the same colour, leaning away from the pitch
		local back = Build.part(m, Vector3.new(size.X, 2.1, 0.35), cf * CFrame.new(0, 1.35, size.Z / 2 - 0.35) * CFrame.Angles(math.rad(10), 0, 0), color, { collide = false })
		back.CastShadow = false
		back.CanQuery = false
	end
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

-- Extra detail for every walk-in building: stone base, metal corners, side windows, a roof edge with
-- machines on it, an awning, wall lamps, plants, ceiling beams and a mat. None of it blocks the way.
local function roomDetails(m: Model, at: At, x: number, z: number, size: Vector3, wall: Color3, theme: Theme)
	local w, h, d = size.X, size.Y, size.Z
	local front = z + d / 2
	local det = Build.model(m, "Details")
	local function deco(s: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, extra: Build.PartProps?): BasePart
		local props: Build.PartProps = extra or {}
		props.material = material
		props.collide = false
		local p = Build.part(det, s, cf, color, props)
		p.CastShadow = false
		p.CanQuery = false
		return p
	end
	local stone = Color3.fromRGB(120, 122, 130)
	local trim = wall:Lerp(Color3.new(1, 1, 1), 0.55)
	-- stone base around the walls (open at the door)
	local side = (w - 7) / 2
	for _, dx in { -1, 1 } do
		deco(Vector3.new(0.3, 1.6, d + 0.6), at(x + dx * (w / 2 + 0.1), 0.8, z), stone, Enum.Material.Cobblestone)
		deco(Vector3.new(side, 1.6, 0.3), at(x + dx * (3.5 + side / 2), 0.8, front + 0.1), stone, Enum.Material.Cobblestone)
		-- metal corners
		for _, cz in { front, z - d / 2 } do
			deco(Vector3.new(0.7, h, 0.7), at(x + dx * w / 2, h / 2, cz), METAL, Enum.Material.Metal)
		end
		-- side windows: thicker than the wall, so they show inside and outside
		local n = math.max(1, math.floor(d / 9))
		for i = 1, n do
			local wz = z - d / 2 + d / n * (i - 0.5)
			deco(Vector3.new(1.2, 3.4, 4), at(x + dx * (w / 2 - 0.5), h * 0.62, wz), trim, Enum.Material.SmoothPlastic)
			deco(Vector3.new(1.3, 2.8, 3.4), at(x + dx * (w / 2 - 0.5), h * 0.62, wz), Color3.fromRGB(150, 205, 235), Enum.Material.Glass, { transparency = 0.15 })
			deco(Vector3.new(1.35, 2.8, 0.2), at(x + dx * (w / 2 - 0.5), h * 0.62, wz), trim)
		end
		-- white frame around the front windows
		local fw = math.max(2, side - 3)
		for _, dy in { 3.35, 6.65 } do
			deco(Vector3.new(fw + 0.6, 0.3, 0.4), at(x + dx * (3.5 + side / 2), dy, front + 0.1), trim)
		end
		-- lamp and plant on each side of the door
		local lamp = deco(Vector3.new(0.5, 1, 0.5), at(x + dx * 4.4, 7, front + 0.4), Color3.fromRGB(255, 225, 160), Enum.Material.Neon)
		Build.light(lamp, Color3.fromRGB(255, 220, 160), 12, 0.8)
		deco(Vector3.new(1.4, 1.2, 1.4), at(x + dx * 4.9, 0.6, front + 1.2), C.Dark, Enum.Material.Slate)
		deco(Vector3.new(1.9, 1.9, 1.9), at(x + dx * 4.9, 1.9, front + 1.2), C.GrassDark, Enum.Material.Grass, { shape = Enum.PartType.Ball })
	end
	deco(Vector3.new(w + 0.6, 1.6, 0.3), at(x, 0.8, z - d / 2 - 0.1), stone, Enum.Material.Cobblestone)
	-- striped awning over the door
	for i = 0, 5 do
		deco(Vector3.new(1.5, 0.25, 2.8), at(x - 3.75 + i * 1.5, 9.1, front + 1.3) * CFrame.Angles(math.rad(18), 0, 0), if i % 2 == 0 then theme.primary else theme.secondary, Enum.Material.Fabric)
	end
	-- raised roof edge, air conditioning, pipe and skylight
	for _, dz in { -1, 1 } do
		deco(Vector3.new(w + 2, 0.8, 0.5), at(x, h + 1.4, z + dz * (d / 2 + 0.75)), METAL, Enum.Material.Metal)
	end
	for _, dx in { -1, 1 } do
		deco(Vector3.new(0.5, 0.8, d + 2), at(x + dx * (w / 2 + 0.75), h + 1.4, z), METAL, Enum.Material.Metal)
	end
	deco(Vector3.new(3.4, 1.8, 2.6), at(x + w / 4, h + 1.9, z - d / 4), METAL, Enum.Material.DiamondPlate)
	deco(Vector3.new(0.2, 1.8, 1.8), at(x + w / 4, h + 2.9, z - d / 4) * CFrame.Angles(0, 0, math.rad(90)), C.Dark, Enum.Material.Metal, { shape = Enum.PartType.Cylinder })
	deco(Vector3.new(2.4, 0.8, 0.8), at(x - w / 4, h + 2.2, z - d / 3) * CFrame.Angles(0, 0, math.rad(90)), METAL, Enum.Material.Metal, { shape = Enum.PartType.Cylinder })
	deco(Vector3.new(3.4, 0.4, 3.4), at(x - w / 4, h + 1.1, z + d / 5), C.Glass, Enum.Material.Glass, { transparency = 0.3 })
	-- inside: ceiling beams, skirting board and a mat in the club colour
	local beams = math.max(2, math.floor(d / 6))
	for i = 1, beams do
		deco(Vector3.new(w - 2, 0.5, 0.5), at(x, h - 0.3, z - d / 2 + d / (beams + 1) * i), C.Wood, Enum.Material.Wood)
	end
	deco(Vector3.new(w - 2, 0.7, 0.2), at(x, 0.75, z - d / 2 + 1.1), trim)
	deco(Vector3.new(6, 0.08, 3), at(x, 0.46, front - 2.6), theme.primary, Enum.Material.Fabric)
	-- club colours all around the top of the walls: a wide main stripe and a thin second one
	for _, band in { { y = h - 0.9, tall = 1.2, color = theme.primary }, { y = h - 1.8, tall = 0.4, color = theme.secondary } } do
		for _, dz in { -1, 1 } do
			deco(Vector3.new(w + 0.5, band.tall, 0.2), at(x, band.y, z + dz * (d / 2 + 0.12)), band.color)
		end
		for _, dx in { -1, 1 } do
			deco(Vector3.new(0.2, band.tall, d + 0.5), at(x + dx * (w / 2 + 0.12), band.y, z), band.color)
		end
	end
	-- a club flag on the roof
	deco(Vector3.new(0.25, 6, 0.25), at(x - w / 2 + 1, h + 4, front - 1), METAL, Enum.Material.Metal)
	deco(Vector3.new(3.2, 1, 0.12), at(x - w / 2 + 2.7, h + 6.4, front - 1), theme.primary, Enum.Material.Fabric)
	deco(Vector3.new(3.2, 1, 0.12), at(x - w / 2 + 2.7, h + 5.4, front - 1), theme.secondary, Enum.Material.Fabric)
end

---------------------------------------------------------------- building fronts: each one looks like what it is
type Deco = (size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?) -> BasePart
local function decorator(m: Model): Deco
	local folder = Build.model(m, "Front")
	return function(size, cf, color, material, shape)
		local p = Build.part(folder, size, cf, color, { material = material, shape = shape, collide = false })
		p.CastShadow = false
		p.CanQuery = false
		return p
	end
end

-- The club badge on a round plate. `cf` looks out of the building along +Z.
local function badge(deco: Deco, cf: CFrame, size: number, theme: Theme)
	deco(Vector3.new(0.3, size + 0.6, size + 0.6), cf * CFrame.Angles(0, math.rad(90), 0), C.White, Enum.Material.Metal, Enum.PartType.Cylinder)
	if not theme.crest then
		return
	end
	local plate = deco(Vector3.new(size, size, 0.1), cf * CFrame.new(0, 0, 0.2), C.White)
	plate.Transparency = 1
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.4
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = sg
	Crest.render(holder, theme.crest)
	sg.Parent = plate
end

-- A football shirt made of parts, for shop windows and signs: shaped body, short sleeves with cuffs,
-- a round collar, a sash, a hem and the number 10. Its front looks along +Z.
local function shirt(deco: Deco, cf: CFrame, k: number, body: Color3, sleeves: Color3)
	local cloth = Enum.Material.Fabric
	local shade = body:Lerp(Color3.new(0, 0, 0), 0.14)
	deco(Vector3.new(1.9, 1.5, 0.42) * k, cf * CFrame.new(0, -0.55 * k, 0), body, cloth) -- waist
	deco(Vector3.new(2.15, 1.2, 0.46) * k, cf * CFrame.new(0, 0.6 * k, 0), body, cloth) -- chest
	deco(Vector3.new(1.96, 0.16, 0.45) * k, cf * CFrame.new(0, -1.28 * k, 0), sleeves, cloth) -- hem
	for _, dx in { -1, 1 } do
		-- shoulder slope, sleeve and cuff
		deco(Vector3.new(0.95, 0.42, 0.44) * k, cf * CFrame.new(dx * 0.66 * k, 1.12 * k, 0) * CFrame.Angles(0, 0, math.rad(dx * -16)), body, cloth)
		local arm = cf * CFrame.new(dx * 1.32 * k, 0.72 * k, 0) * CFrame.Angles(0, 0, math.rad(dx * 34))
		deco(Vector3.new(0.72, 1.05, 0.4) * k, arm, body, cloth)
		deco(Vector3.new(0.78, 0.18, 0.44) * k, arm * CFrame.new(0, -0.52 * k, 0), sleeves, cloth)
		-- soft folds
		deco(Vector3.new(0.08, 1.7, 0.03) * k, cf * CFrame.new(dx * 0.72 * k, -0.35 * k, 0.225 * k), shade, cloth)
	end
	deco(Vector3.new(0.46, 0.86, 0.86) * k, cf * CFrame.new(0, 1.2 * k, 0) * CFrame.Angles(0, math.rad(90), 0), sleeves, cloth, Enum.PartType.Cylinder) -- collar
	deco(Vector3.new(0.48, 0.6, 0.6) * k, cf * CFrame.new(0, 1.24 * k, 0) * CFrame.Angles(0, math.rad(90), 0), shade, cloth, Enum.PartType.Cylinder)
	local number = deco(Vector3.new(1.2, 1.2, 0.02) * k, cf * CFrame.new(0, 0.05 * k, 0.25 * k), body)
	number.Transparency = 1
	Build.sign(number, Enum.NormalId.Back, "10", sleeves)
end

-- A walk-in building: floor, walls with a door in the +Z wall, roof, sign and a ceiling light.
-- mats picks the materials for the walls, floor and roof (default: smooth walls, wooden floor).
local function room(m: Model, at: At, x: number, z: number, size: Vector3, wall: Color3, roof: Color3, floor: Color3, text: string, signColor: Color3?, mats: { wall: Enum.Material?, floor: Enum.Material?, roof: Enum.Material? }?, theme: Theme?)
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
	local s = Build.part(m, Vector3.new(math.min(w - 2, 18), 2.4, 0.4), at(x, h + 3.1, z + d / 2), signColor or C.White) -- high enough to clear the roof edge
	label(s, text)
	roomDetails(m, at, x, z, size, wall, theme or { primary = roof, secondary = C.White })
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
	-- two dugouts: padded seats in the club colours under a glass roof
	for _, z in { PITCH_Z - 9, PITCH_Z + 9 } do
		Build.part(m, Vector3.new(4.4, 0.3, 13), at(28, 0.25, z), C.Concrete, { material = Enum.Material.Pavement })
		for i = -2, 2 do
			local sz = z + i * 2.4
			local seatPart = Build.part(m, Vector3.new(1.8, 0.5, 1.9), at(28, 1.6, sz), theme.primary, { material = Enum.Material.Fabric })
			seatPart.CastShadow = false
			Build.part(m, Vector3.new(0.4, 2.4, 1.9), at(29, 2.9, sz), if i % 2 == 0 then theme.primary else theme.secondary, { material = Enum.Material.Fabric })
			Build.part(m, Vector3.new(0.4, 1.2, 0.4), at(28, 0.8, sz), C.Dark, { material = Enum.Material.Metal })
		end
		Build.part(m, Vector3.new(0.4, 5.6, 13), at(29.9, 3, z), C.Glass, { transparency = 0.45, material = Enum.Material.Glass })
		Build.part(m, Vector3.new(4.6, 0.3, 13.4), at(28, 6, z) * CFrame.Angles(0, 0, math.rad(-8)), C.Glass, { transparency = 0.35, material = Enum.Material.Glass })
		for _, dz in { -6.6, 6.6 } do
			Build.part(m, Vector3.new(4, 5.6, 0.3), at(28, 3, z + dz), theme.secondary, { transparency = 0.1 })
		end
		Build.part(m, Vector3.new(0.4, 0.7, 13.4), at(25.8, 6.3, z), theme.primary, { material = Enum.Material.Metal })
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

-- Training cone: rubber base, tapered orange body and a white band.
local function trainingCone(m: Model, at: At, x: number, z: number)
	local cone = Build.model(m, "Cone")
	Build.part(cone, Vector3.new(1.9, 0.2, 1.9), at(x, 0.35, z), Color3.fromRGB(235, 95, 25), { collide = false, material = Enum.Material.Rubber })
	for i, width in { 1.35, 1.1, 0.85, 0.6, 0.4 } do
		local part = Build.part(cone, Vector3.new(0.42, width, width), at(x, 0.25 + i * 0.4, z) * CFrame.Angles(0, 0, math.rad(90)), if i == 3 then C.White else Color3.fromRGB(255, 115, 30), { collide = false, material = Enum.Material.Rubber, shape = Enum.PartType.Cylinder })
		part.CastShadow = false
	end
end

Builders.Cones = function(m, at, theme)
	-- striped training pitch with white lines
	for i = 0, 7 do
		local strip = Build.part(m, Vector3.new(18, 0.24, 4.25), at(-36, 0.1, -101 + i * 4.25), if i % 2 == 0 then C.Grass else C.GrassDark, { material = Enum.Material.Grass })
		strip.CastShadow = false
	end
	for _, dx in { -9, 9 } do
		Build.part(m, Vector3.new(0.35, 0.05, 34), at(-36 + dx, 0.25, -86), C.White, { collide = false })
	end
	for _, z in { -103, -69 } do
		Build.part(m, Vector3.new(18, 0.05, 0.35), at(-36, 0.25, z), C.White, { collide = false })
	end
	-- slalom: a straight line of cones; the youth player (Training) weaves through it
	for i = 0, 6 do
		trainingCone(m, at, -36, -98 + i * 4)
	end
	-- agility ladder and hoops in the club colours
	for i = 0, 6 do
		Build.part(m, Vector3.new(2.6, 0.08, 0.2), at(-42.5, 0.28, -96 + i * 1.6), theme.primary, { collide = false })
	end
	for _, dx in { -1.3, 1.3 } do
		Build.part(m, Vector3.new(0.2, 0.08, 9.8), at(-42.5 + dx, 0.28, -91.2), theme.secondary, { collide = false })
	end
	-- free-kick wall of dummies
	for i = -1, 1 do
		local x = -42.5 + i * 1.9
		Build.part(m, Vector3.new(1.5, 4.2, 0.5), at(x, 2.7, -76), theme.primary, { material = Enum.Material.Rubber, collide = false })
		Build.part(m, Vector3.new(1.2, 1.2, 1.2), at(x, 5.3, -76), theme.secondary, { shape = Enum.PartType.Ball, collide = false })
	end
	-- coach's bench with a roof
	Build.part(m, Vector3.new(1.8, 0.5, 9), at(-29.6, 1.6, -96), theme.primary, { material = Enum.Material.WoodPlanks })
	Build.part(m, Vector3.new(0.4, 5, 9.6), at(-28.4, 2.7, -96), C.Glass, { material = Enum.Material.Glass, transparency = 0.45 })
	Build.part(m, Vector3.new(3.2, 0.3, 10), at(-29.4, 5.3, -96), theme.secondary, { material = Enum.Material.Metal })
end

Builders.LockerRoom = function(m, at, theme)
	-- walk-in locker room; two metal lockers and the bench come from Props
	room(m, at, -58, 45, Vector3.new(24, 11, 16), C.Concrete, theme.primary, C.Path, "LOCKER ROOM", theme.secondary, { wall = Enum.Material.Concrete, floor = Enum.Material.WoodPlanks }, theme)
	-- wooden players' bays along both side walls: shelf, club-colour cushion, light and a hanging shirt
	local bays = decorator(m)
	local wood = Color3.fromRGB(176, 122, 71)
	for _, side in { -1, 1 } do
		for i = 0, 2 do
			local bay = at(-58 + side * 9.4, 0.4, 42.3 + i * 3.7) * CFrame.Angles(0, math.rad(-90 * side), 0) -- opens towards the room
			Build.part(m, Vector3.new(3.5, 7.4, 0.3), bay * CFrame.new(0, 3.7, -1.1), C.Dark, { material = Enum.Material.WoodPlanks })
			for _, dx in { -1.7, 1.7 } do
				Build.part(m, Vector3.new(0.25, 7.4, 2.4), bay * CFrame.new(dx, 3.7, 0), wood, { material = Enum.Material.WoodPlanks })
			end
			Build.part(m, Vector3.new(3.4, 1.4, 2.4), bay * CFrame.new(0, 0.7, 0), wood, { material = Enum.Material.WoodPlanks })
			bays(Vector3.new(3.3, 0.35, 2.5), bay * CFrame.new(0, 1.55, 0.05), theme.primary, Enum.Material.Fabric)
			bays(Vector3.new(3.4, 0.25, 2.3), bay * CFrame.new(0, 6.4, 0), wood, Enum.Material.WoodPlanks)
			local plate = bays(Vector3.new(3.4, 0.8, 0.2), bay * CFrame.new(0, 7, 1.1), theme.primary)
			Build.sign(plate, Enum.NormalId.Back, tostring(if side < 0 then 7 + i else 10 + i), C.White)
			bays(Vector3.new(3, 0.12, 0.2), bay * CFrame.new(0, 6.2, 0.9), Color3.fromRGB(255, 240, 210), Enum.Material.Neon)
			shirt(bays, bay * CFrame.new(0, 4.3, -0.5), 0.95, theme.primary, theme.secondary)
		end
	end
	-- front (z = 53): a row of shirts on the wall like in a changing room, and the club badge
	local deco = decorator(m)
	for _, dx in { -1, 1 } do
		deco(Vector3.new(7.6, 0.3, 0.3), at(-58 + dx * 7.8, 8.2, 53.3), METAL, Enum.Material.Metal)
		for i = -1, 1 do
			shirt(deco, at(-58 + dx * 7.8 + i * 2.5, 6.9, 53.4), 0.7, if i == 0 then theme.secondary else theme.primary, if i == 0 then theme.primary else theme.secondary)
		end
	end
	badge(deco, at(-58, 17.2, 52.6), 4, theme)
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
	room(m, at, 45, -82, Vector3.new(32, 13, 22), C.White, theme.primary, C.Path, "YOUTH ACADEMY", theme.secondary, { wall = Enum.Material.Brick, floor = Enum.Material.WoodPlanks }, theme)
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
	-- front (z = -71): school entrance with columns, a pointed roof with the club badge, and a clock
	local deco = decorator(m)
	for _, dx in { -5.5, 5.5 } do
		deco(Vector3.new(11.5, 1.3, 1.3), at(45 + dx, 5.75, -69.4) * CFrame.Angles(0, 0, math.rad(90)), C.White, Enum.Material.Marble, Enum.PartType.Cylinder)
		deco(Vector3.new(2, 0.6, 2), at(45 + dx, 0.3, -69.4), C.White, Enum.Material.Marble)
	end
	deco(Vector3.new(14.5, 0.8, 3.4), at(45, 11.8, -69.6), C.White, Enum.Material.Marble)
	for _, dx in { -1, 1 } do
		deco(Vector3.new(8.6, 0.7, 3.4), at(45 + dx * 3.7, 20, -70.6) * CFrame.Angles(0, 0, math.rad(-dx * 28)), theme.primary, Enum.Material.Metal)
	end
	badge(deco, at(45, 17.6, -69.6), 3, theme)
	-- colourful pencils by the wall
	for i, col in { theme.primary, theme.secondary, theme.primary } do
		local px = 55 + i * 1.6
		deco(Vector3.new(6, 0.9, 0.9), at(px, 3, -70.2) * CFrame.Angles(0, 0, math.rad(90)), col, nil, Enum.PartType.Cylinder)
		deco(Vector3.new(0.9, 0.9, 0.9), at(px, 6.1, -70.2), C.Wood, Enum.Material.Wood, Enum.PartType.Ball)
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
	room(m, at, -55, 85, Vector3.new(24, 11, 20), theme.secondary, theme.primary, C.Path, "FAN SHOP", C.White, { wall = Enum.Material.Brick, floor = Enum.Material.WoodPlanks }, theme)
	local rack = decorator(m)
	for _, dx in { -9, 9 } do
		Build.part(m, Vector3.new(0.3, 0.3, 11), at(-55 + dx, 6, 85), METAL, { material = Enum.Material.Metal }) -- rail
		for i = -2, 2 do
			local a = if i % 2 == 0 then theme.primary else theme.secondary
			local b = if i % 2 == 0 then theme.secondary else theme.primary
			shirt(rack, at(-55 + dx, 4.5, 85 + i * 2) * CFrame.Angles(0, math.rad(if dx < 0 then 62 else -62), 0), 0.95, a, b)
		end
	end
	Build.part(m, Vector3.new(10, 3.4, 2.5), at(-55, 1.9, 79), C.Wood) -- counter
	Build.part(m, Vector3.new(10.4, 0.4, 2.9), at(-55, 3.8, 79), theme.primary)
	-- scarves and caps on the back wall
	for i = -2, 2 do
		Build.part(m, Vector3.new(1, 4, 0.3), at(-55 + i * 3, 6.5, 75.8), if i % 2 == 0 then theme.primary else theme.secondary)
	end
	npcSpot(m, at(-55, 3.2, 77), "FanShop", "Shopkeeper Kit")
	-- front (z = 95): shop windows with your shirts on show, and a big shirt over the sign
	local deco = decorator(m)
	for _, dx in { -1, 1 } do
		local wx = -55 + dx * 7.7
		deco(Vector3.new(7.4, 6.4, 0.3), at(wx, 4.9, 95.1), C.White)
		deco(Vector3.new(6.8, 5.8, 0.4), at(wx, 4.9, 95.1), Color3.fromRGB(255, 240, 205), Enum.Material.Neon).Transparency = 0.35
		shirt(deco, at(wx - 1.7, 5.4, 95.5), 0.95, theme.primary, theme.secondary)
		shirt(deco, at(wx + 1.7, 5.4, 95.5), 0.95, theme.secondary, theme.primary)
		local pane = deco(Vector3.new(6.8, 5.8, 0.1), at(wx, 4.9, 95.9), C.Glass, Enum.Material.Glass)
		pane.Transparency = 0.75
		deco(Vector3.new(7.6, 0.5, 1.3), at(wx, 1.8, 95.6), theme.primary)
		local sale = deco(Vector3.new(5, 0.9, 0.15), at(wx, 2.9, 96), theme.primary)
		Build.sign(sale, Enum.NormalId.Back, if dx < 0 then "NEW KIT" else "OPEN", C.White)
	end
	shirt(deco, at(-55, 17.6, 94.6), 1.9, theme.primary, theme.secondary)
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
	room(m, at, 62, 50, Vector3.new(18, 11, 14), C.White, theme.primary, C.Path, "TROPHY ROOM", theme.secondary, { wall = Enum.Material.Marble, floor = Enum.Material.Marble }, theme)
	-- front (z = 57): marble columns, a red carpet and a giant golden cup on the roof
	local deco = decorator(m)
	local cupGold = Color3.fromRGB(255, 200, 60)
	for _, dx in { -7.6, -4.6, 4.6, 7.6 } do
		deco(Vector3.new(10, 1.2, 1.2), at(62 + dx, 5, 58.2) * CFrame.Angles(0, 0, math.rad(90)), C.White, Enum.Material.Marble, Enum.PartType.Cylinder)
	end
	deco(Vector3.new(18, 0.8, 2.6), at(62, 10.4, 58), cupGold, Enum.Material.Metal)
	deco(Vector3.new(5, 0.12, 8), at(62, 0.1, 61), theme.primary, Enum.Material.Fabric)
	deco(Vector3.new(3, 1, 3), at(62, 15.5, 55.5), C.Dark, Enum.Material.Marble)
	deco(Vector3.new(1.6, 0.9, 0.9), at(62, 16.8, 55.5) * CFrame.Angles(0, 0, math.rad(90)), cupGold, Enum.Material.Metal, Enum.PartType.Cylinder)
	deco(Vector3.new(3.6, 3.6, 3.6), at(62, 19, 55.5), cupGold, Enum.Material.Metal, Enum.PartType.Ball)
	deco(Vector3.new(1.2, 3.8, 3.8), at(62, 20.4, 55.5) * CFrame.Angles(0, 0, math.rad(90)), cupGold, Enum.Material.Metal, Enum.PartType.Cylinder)
	for _, dx in { -1, 1 } do
		deco(Vector3.new(0.5, 2.4, 0.5), at(62 + dx * 2.7, 19.4, 55.5), cupGold, Enum.Material.Metal)
		deco(Vector3.new(1.2, 0.5, 0.5), at(62 + dx * 2.2, 18.3, 55.5), cupGold, Enum.Material.Metal)
	end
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
	local banner = Build.part(m, Vector3.new(40, 6, 0.6), at(0, 36.5, SOUTH_EDGE + 26), CLAD, { material = Enum.Material.Fabric })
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
		trainingCone(m, at, x, z)
	end
end

Builders.BurgerStand = function(m, at, theme)
	-- a little burger house: serving counter under a striped awning, pitched roof, a window with flowers,
	-- stools, and a giant burger on top. Chef Patty serves from behind the counter.
	local X, Z = 64, 9
	local W, D, H = 14, 10, 8.5
	local front = Z + D / 2 -- 14
	local cream = Color3.fromRGB(246, 231, 200)
	local wood = Color3.fromRGB(154, 99, 56)
	local plaster = { material = Enum.Material.Plaster }
	Build.part(m, Vector3.new(W + 2, 0.4, D + 6), at(X, 0.2, Z + 2), C.Path, { material = Enum.Material.Pavement })
	Build.part(m, Vector3.new(W, H, 0.6), at(X, H / 2, Z - D / 2 + 0.3), cream, plaster) -- back
	for _, dx in { -1, 1 } do
		Build.part(m, Vector3.new(0.6, H, D), at(X + dx * (W / 2 - 0.3), H / 2, Z), cream, plaster)
	end
	-- front wall with an open serving hatch on the left (x 58..67) and a window on the right
	Build.part(m, Vector3.new(W, 3, 0.6), at(X, 1.7, front - 0.3), cream, plaster)
	Build.part(m, Vector3.new(W, 1.6, 0.6), at(X, H - 0.8, front - 0.3), cream, plaster)
	Build.part(m, Vector3.new(1.4, 4, 0.6), at(X - 6.3, 5.1, front - 0.3), cream, plaster)
	Build.part(m, Vector3.new(4.4, 4, 0.6), at(X + 4.8, 5.1, front - 0.3), cream, plaster)
	Build.part(m, Vector3.new(8.6, 0.35, 2.2), at(X - 1.5, 3.3, front + 0.4), wood, { material = Enum.Material.WoodPlanks }) -- counter

	local deco = decorator(m)
	for k = 0, 10 do
		deco(Vector3.new(W / 11, 2.6, 0.15), at(X - W / 2 + (k + 0.5) * W / 11, 1.7, front + 0.08), if k % 2 == 0 then C.White else theme.primary)
	end
	deco(Vector3.new(3, 3.2, 0.3), at(X + 4.8, 5.4, front + 0.05), wood, Enum.Material.Wood)
	deco(Vector3.new(2.5, 2.7, 0.4), at(X + 4.8, 5.4, front + 0.05), Color3.fromRGB(159, 216, 245), Enum.Material.Glass)
	deco(Vector3.new(0.2, 2.7, 0.5), at(X + 4.8, 5.4, front + 0.05), wood, Enum.Material.Wood)
	deco(Vector3.new(3.4, 0.6, 0.9), at(X + 4.8, 3.5, front + 0.5), wood, Enum.Material.Wood)
	for k = -1, 1 do
		deco(Vector3.new(0.9, 0.9, 0.9), at(X + 4.8 + k, 4.1, front + 0.5), C.GrassDark, nil, Enum.PartType.Ball)
		deco(Vector3.new(0.45, 0.45, 0.45), at(X + 4.8 + k, 4.55, front + 0.75), theme.primary, nil, Enum.PartType.Ball)
	end
	-- pitched roof: overlapping rows of tiles in the club colour
	local rise, over = 4, 1.2
	local slope = math.atan2(rise, D / 2)
	local len = (D / 2 + over) / math.cos(slope)
	for _, dz in { -1, 1 } do
		for r = 0, 4 do
			local along = (r + 0.5) / 5 * (D / 2 + over)
			local tile = Build.part(m, Vector3.new(W + 2, 0.35, len / 5 + 0.35), at(X, H + rise - along * rise / (D / 2) + 0.2, Z + dz * along) * CFrame.Angles(dz * slope, 0, 0), if r % 2 == 0 then theme.primary else seatShade(theme.primary, 0.18), { collide = r < 4 })
			tile.CastShadow = r == 2
		end
	end
	for _, dx in { -1, 1 } do -- closed gable ends
		for _, dz in { -1, 1 } do
			local g = Build.part(m, Vector3.new(0.6, rise, D / 2), at(X + dx * (W / 2 - 0.3), H + rise / 2, Z + dz * D / 4) * CFrame.Angles(0, if dz > 0 then math.pi else 0, 0), cream, { class = "WedgePart", material = Enum.Material.Plaster })
			g.CastShadow = false
		end
	end
	deco(Vector3.new(W + 2.2, 0.6, 0.7), at(X, H + rise + 0.45, Z), wood, Enum.Material.Wood)
	-- striped awning over the counter
	for k = 0, 8 do
		local ax = X - 5.6 + k * 1.02
		deco(Vector3.new(1.02, 0.2, 3.2), at(ax, 7, front + 1.5) * CFrame.Angles(math.rad(18), 0, 0), if k % 2 == 0 then theme.primary else C.White, Enum.Material.Fabric)
		deco(Vector3.new(0.2, 1.02, 1.02), at(ax, 6.4, front + 3) * CFrame.Angles(0, math.rad(90), 0), if k % 2 == 0 then theme.primary else C.White, Enum.Material.Fabric, Enum.PartType.Cylinder)
	end
	-- sign with light-bulb letters
	local sign = Build.part(m, Vector3.new(9.5, 2, 0.4), at(X - 1, H + 1.3, front + 1.3), C.Dark, { collide = false })
	Build.sign(sign, Enum.NormalId.Back, "BURGERS", C.Yellow)
	-- inside: grill, drinks and a menu board
	Build.part(m, Vector3.new(10, 3.2, 2), at(X - 1, 1.8, Z - D / 2 + 1.7), METAL, { material = Enum.Material.Metal })
	for k = 0, 2 do
		deco(Vector3.new(0.3, 0.9, 0.9), at(X - 4.5 + k * 1.2, 3.6, Z - D / 2 + 1.7) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(110, 60, 40), nil, Enum.PartType.Cylinder)
	end
	for k = 0, 3 do
		deco(Vector3.new(1.1, 0.6, 0.6), at(X + k * 0.8, 3.95, Z - D / 2 + 1.7) * CFrame.Angles(0, 0, math.rad(90)), if k % 2 == 0 then C.Red else C.White, nil, Enum.PartType.Cylinder)
	end
	local menu = deco(Vector3.new(6, 2.4, 0.2), at(X - 1, 6.4, Z - D / 2 + 0.75), C.Dark)
	Build.sign(menu, Enum.NormalId.Back, "BURGER · FRIES · COLA", C.Yellow)
	local lamp = deco(Vector3.new(3, 0.2, 1), at(X - 1, H - 0.2, Z), Color3.fromRGB(255, 236, 200), Enum.Material.Neon)
	Build.light(lamp, Color3.fromRGB(255, 225, 170), 16, 1.3)
	-- stools
	for k = 0, 2 do
		local sx = X - 4.4 + k * 2.9
		Build.part(m, Vector3.new(1.9, 0.35, 0.35), at(sx, 1.3, front + 2.6) * CFrame.Angles(0, 0, math.rad(90)), METAL, { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal, collide = false })
		Build.part(m, Vector3.new(0.4, 1.5, 1.5), at(sx, 2.4, front + 2.6) * CFrame.Angles(0, 0, math.rad(90)), theme.primary, { shape = Enum.PartType.Cylinder, material = Enum.Material.Fabric, collide = false })
	end
	-- the giant burger
	local by = H + rise + 0.6
	local bun = Color3.fromRGB(226, 160, 76)
	local function slice(y: number, tall: number, wide: number, color: Color3)
		deco(Vector3.new(tall, wide, wide), at(X, y, Z) * CFrame.Angles(0, 0, math.rad(90)), color, nil, Enum.PartType.Cylinder)
	end
	slice(by + 0.6, 1.2, 5.4, bun)
	slice(by + 1.6, 0.9, 5.7, Color3.fromRGB(107, 58, 32))
	deco(Vector3.new(4.6, 0.2, 4.6), at(X, by + 2.15, Z) * CFrame.Angles(0, math.rad(20), 0), C.Yellow)
	slice(by + 2.45, 0.4, 5.3, Color3.fromRGB(224, 57, 43))
	slice(by + 2.8, 0.35, 6, C.Grass)
	deco(Vector3.new(5.6, 5.6, 5.6), at(X, by + 2.7, Z), bun, nil, Enum.PartType.Ball)
	for k = 0, 8 do
		local a, t = k * 2.4, 0.35 + 0.08 * k
		deco(Vector3.new(0.3, 0.3, 0.3), at(X + math.cos(a) * math.sin(t) * 2.8, by + 2.7 + math.cos(t) * 2.8, Z + math.sin(a) * math.sin(t) * 2.8), C.White, nil, Enum.PartType.Ball)
	end
	npcSpot(m, at(X - 1.5, 3.4, front - 2) * CFrame.Angles(0, 0, 0), "Snacks", "Chef Patty")
end

Builders.Gym = function(m, at, theme)
	-- walk-in gym: weights, benches, mats and the coach
	room(m, at, -68, -15, Vector3.new(18, 12, 26), C.Concrete, theme.primary, C.Dark, "GYM", theme.secondary, { wall = Enum.Material.Concrete, floor = Enum.Material.WoodPlanks }, theme)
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
	-- front (z = -2): a giant dumbbell in the club colours over the sign, and tall glass with people training behind it
	local deco = decorator(m)
	local dy, dz = 18.4, -2.6
	deco(Vector3.new(9, 0.9, 0.9), at(-68, dy, dz), METAL, Enum.Material.Metal, Enum.PartType.Cylinder)
	for _, dx in { -1, 1 } do
		deco(Vector3.new(1, 4.6, 4.6), at(-68 + dx * 3.4, dy, dz), theme.primary, Enum.Material.Metal, Enum.PartType.Cylinder)
		deco(Vector3.new(0.9, 3.4, 3.4), at(-68 + dx * 4.4, dy, dz), theme.secondary, Enum.Material.Metal, Enum.PartType.Cylinder)
		deco(Vector3.new(0.6, 4, 0.6), at(-68 + dx * 2, 15, dz), C.Dark, Enum.Material.Metal)
		-- window with the shape of somebody lifting a barbell
		local wx = -68 + dx * 6.2
		local pane = deco(Vector3.new(4.6, 7, 0.3), at(wx, 5.4, -1.8), Color3.fromRGB(150, 205, 235), Enum.Material.Glass)
		pane.Transparency = 0.2
		deco(Vector3.new(1.1, 1.1, 1.1), at(wx, 6.3, -1.75), C.Dark, nil, Enum.PartType.Ball)
		deco(Vector3.new(1.3, 2, 0.35), at(wx, 4.7, -1.75), C.Dark)
		deco(Vector3.new(1.1, 1.8, 0.35), at(wx, 3, -1.75), C.Dark)
		for _, ax in { -1, 1 } do
			deco(Vector3.new(0.35, 2.4, 0.35), at(wx + ax * 0.95, 6.5, -1.75), C.Dark)
			deco(Vector3.new(0.4, 1.5, 0.35), at(wx + ax * 1.8, 7.8, -1.75), theme.primary)
		end
		deco(Vector3.new(3.8, 0.25, 0.35), at(wx, 7.8, -1.75), C.Dark)
	end
	-- weight rack along the left wall
	for i = 0, 4 do
		deco(Vector3.new(0.6, 1.5, 1.5), at(-76, 2.2, -6 - i * 0.9), if i % 2 == 0 then theme.primary else theme.secondary, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
end

Builders.MedicalRoom = function(m, at, theme)
	-- walk-in medical room; beds and first aid kit come from Props
	room(m, at, -68, 16, Vector3.new(16, 10, 14), C.White, theme.primary, C.Path, "MEDICAL", nil, { wall = Enum.Material.Plaster, floor = Enum.Material.Pavement }, theme)
	-- front (z = 23): green pharmacy-style cross on a white plate (the red cross is a protected symbol)
	local deco = decorator(m)
	local green = Color3.fromRGB(40, 190, 100)
	deco(Vector3.new(0.4, 5.6, 5.6), at(-68, 16.8, 23) * CFrame.Angles(0, math.rad(90), 0), C.White, Enum.Material.Metal, Enum.PartType.Cylinder)
	deco(Vector3.new(4, 1.3, 0.4), at(-68, 16.8, 23.3), green, Enum.Material.Neon)
	deco(Vector3.new(1.3, 4, 0.4), at(-68, 16.8, 23.3), green, Enum.Material.Neon)
	-- heartbeat line along the front wall
	local points = { { -75.4, 0 }, { -73.6, 0 }, { -73.2, 0.9 }, { -72.6, -0.9 }, { -72.2, 0 }, { -71.8, 0 } }
	for _, shift in { 0, 11.2 } do
		for i = 1, #points - 1 do
			local a = at(points[i][1] + shift, 7.6 + points[i][2], 23.25).Position
			local b = at(points[i + 1][1] + shift, 7.6 + points[i + 1][2], 23.25).Position
			deco(Vector3.new(0.18, 0.18, (b - a).Magnitude + 0.1), CFrame.lookAt((a + b) / 2, b), green, Enum.Material.Neon)
		end
	end
end

Builders.Parking = function(m, at, _theme)
	Build.part(m, Vector3.new(20, 0.2, 50), at(71, 0.1, -40), C.Dark, { material = Enum.Material.Asphalt })
	for i = 0, 4 do
		Build.part(m, Vector3.new(6, 0.05, 0.4), at(64, 0.25, -60 + i * 10), C.White, { collide = false })
	end
	-- the cars come from Props and get nicer as the club grows
end

-- The team coach, in the club colours. It faces the entrance (+Z); its frame is centred under the bus.
Builders.ClubBus = function(m, at, theme)
	local bus = decorator(m)
	local W, L = 7.4, 27 -- width, length
	local function b(x: number, y: number, z: number): CFrame
		return at(76, 0, -40) * CFrame.new(x, y, z)
	end
	local plastic, neon, metalM = Enum.Material.SmoothPlastic, Enum.Material.Neon, Enum.Material.Metal
	local tint = Color3.fromRGB(22, 28, 38)
	local dark = theme.primary:Lerp(Color3.new(0, 0, 0), 0.35)
	-- one solid block to walk into; everything else is only for looks
	Build.part(m, Vector3.new(W, 9.4, L), b(0, 5.7, 0), theme.primary, { transparency = 1 })
	-- body: skirt, lower half, window band, roof
	bus(Vector3.new(W - 0.2, 1, L - 1), b(0, 1.5, 0), C.Dark, metalM)
	bus(Vector3.new(W, 3.4, L), b(0, 3.4, 0), theme.primary, plastic)
	bus(Vector3.new(W - 0.1, 3.4, L - 1.4), b(0, 6.8, -0.3), tint, Enum.Material.Glass)
	bus(Vector3.new(W, 1.3, L - 1), b(0, 9.1, -0.3), theme.primary, plastic)
	bus(Vector3.new(W - 1.4, 0.5, L - 3), b(0, 9.9, -0.3), dark, plastic)
	-- rounded roof edges
	for _, dx in { -1, 1 } do
		bus(Vector3.new(L - 1.2, 1, 1), b(dx * (W / 2 - 0.5), 9.6, -0.3) * CFrame.Angles(0, math.rad(90), 0), theme.primary, plastic, Enum.PartType.Cylinder)
	end
	-- front: big windscreen leaning back, bumper, grille, lights, number plate, destination board
	bus(Vector3.new(W - 0.4, 4.6, 0.3), b(0, 6.4, L / 2 - 0.35) * CFrame.Angles(math.rad(-7), 0, 0), tint, Enum.Material.Glass)
	bus(Vector3.new(W + 0.1, 1.2, 0.9), b(0, 1.9, L / 2), dark, plastic)
	bus(Vector3.new(3.4, 0.7, 0.2), b(0, 3.2, L / 2 + 0.05), C.Dark, metalM)
	bus(Vector3.new(2, 0.55, 0.1), b(0, 1.9, L / 2 + 0.48), Color3.fromRGB(250, 220, 90), plastic)
	for _, dx in { -1, 1 } do
		bus(Vector3.new(1.3, 0.7, 0.3), b(dx * 2.8, 3.2, L / 2 + 0.05), Color3.fromRGB(255, 250, 225), neon)
		bus(Vector3.new(0.5, 0.35, 0.3), b(dx * 3.3, 2.55, L / 2 + 0.05), C.Orange, neon)
		-- wipers and mirrors
		bus(Vector3.new(2.6, 0.1, 0.1), b(dx * 1.6, 4.7, L / 2 + 0.05) * CFrame.Angles(0, 0, math.rad(dx * 12)), C.Dark, metalM)
		bus(Vector3.new(0.9, 0.15, 0.15), b(dx * (W / 2 + 0.3), 8.2, L / 2 - 0.3), C.Dark, metalM)
		bus(Vector3.new(0.5, 1.5, 0.7), b(dx * (W / 2 + 0.7), 7.5, L / 2 - 0.3), dark, plastic)
		-- back lights
		bus(Vector3.new(0.7, 1.6, 0.2), b(dx * 3.1, 3.3, -L / 2 - 0.05), Color3.fromRGB(230, 30, 35), neon)
	end
	local board = bus(Vector3.new(4.6, 0.9, 0.2), b(0, 9.1, L / 2 - 0.75), Color3.fromRGB(15, 15, 18), plastic)
	Build.sign(board, Enum.NormalId.Back, "MATCH DAY", C.Yellow)
	-- back: window and engine grille
	bus(Vector3.new(W - 1, 2.6, 0.2), b(0, 7, -L / 2 + 0.35), tint, Enum.Material.Glass)
	bus(Vector3.new(4, 1.2, 0.2), b(0, 2.4, -L / 2 - 0.05), C.Dark, metalM)
	-- both sides: window posts, stripes, luggage doors, wheels, badge and club name
	for _, dx in { -1, 1 } do
		local side = dx * W / 2
		for i = 0, 5 do
			bus(Vector3.new(0.12, 3.4, 0.35), b(side, 6.8, -10.4 + i * 4.1), theme.primary, plastic)
		end
		bus(Vector3.new(0.12, 0.7, L - 0.6), b(side, 4.9, 0), theme.secondary, plastic)
		bus(Vector3.new(0.12, 0.25, L - 0.6), b(side, 4.2, 0), theme.secondary, plastic)
		-- three slanted stripes sweeping up at the back
		for i = 0, 2 do
			bus(Vector3.new(0.14, 5.6, 0.9), b(side, 5.4, -11.4 + i * 1.5) * CFrame.Angles(math.rad(24), 0, 0), if i == 1 then dark else theme.secondary, plastic)
		end
		for i = -1, 1 do
			bus(Vector3.new(0.1, 1.7, 0.1), b(side, 2.9, i * 2.9), dark, plastic)
		end
		for _, z in { -8.6, 8.4 } do
			local axle = CFrame.new() -- cylinders already run along X, like an axle
			bus(Vector3.new(0.3, 3.6, 3.6), b(side - dx * 0.05, 1.9, z) * axle, tint, plastic, Enum.PartType.Cylinder)
			bus(Vector3.new(0.9, 3, 3), b(side - dx * 0.2, 1.6, z) * axle, Color3.fromRGB(28, 28, 32), plastic, Enum.PartType.Cylinder)
			bus(Vector3.new(0.95, 1.6, 1.6), b(side - dx * 0.17, 1.6, z) * axle, METAL, metalM, Enum.PartType.Cylinder)
			bus(Vector3.new(1, 0.6, 0.6), b(side - dx * 0.15, 1.6, z) * axle, theme.secondary, metalM, Enum.PartType.Cylinder)
		end
		local plate = bus(Vector3.new(0.1, 1.5, 12), b(side + dx * 0.04, 3.15, 0), theme.primary, plastic)
		Build.sign(plate, if dx > 0 then Enum.NormalId.Right else Enum.NormalId.Left, string.upper(theme.name or "TEAM BUS"), C.White)
		badge(bus, b(side + dx * 0.15, 6.8, 6.2) * CFrame.Angles(0, math.rad(dx * 90), 0), 2.8, theme)
	end
	-- front door, towards the car park
	bus(Vector3.new(0.14, 6, 2.6), b(-W / 2, 5, 11.4), tint, Enum.Material.Glass)
	bus(Vector3.new(0.16, 6, 0.15), b(-W / 2, 5, 11.4), METAL, metalM)
	-- air conditioning on the roof
	bus(Vector3.new(4, 0.9, 5), b(0, 10.4, -5), METAL, metalM)
	bus(Vector3.new(4, 0.9, 3), b(0, 10.4, 5), METAL, metalM)
end

Builders.ClubStatue = function(m, at, theme)
	Build.part(m, Vector3.new(7, 4, 7), at(-42, 2, 66), C.Concrete, { material = Enum.Material.Concrete })
	local gold = Color3.fromRGB(255, 200, 50)
	-- the statue itself comes from Props
	local plate = Build.part(m, Vector3.new(6, 1.4, 0.3), at(-42, 2, 69.6), C.Dark)
	Build.sign(plate, Enum.NormalId.Back, string.upper(theme.name or "LEGEND"), gold)
end

-- A football match on a TV: grass stripes, lines, two teams of dots and a score bar.
local function tvMatch(tv: BasePart, theme: Theme)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0
	local function box(x: number, y: number, w: number, h: number, color: Color3, round: boolean?): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(w, h)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = f
		end
		f.Parent = sg
		return f
	end
	for k = 0, 7 do
		box((k + 0.5) / 8, 0.5, 1 / 8, 1, if k % 2 == 0 then C.Grass else C.GrassDark)
	end
	box(0.5, 0.55, 0.006, 0.84, C.White)
	for _, x in { 0.03, 0.97, 0.14, 0.86 } do
		box(x, 0.55, 0.006, if x == 0.03 or x == 0.97 then 0.84 else 0.4, C.White)
	end
	local spots = { { 0.2, 0.4 }, { 0.32, 0.72 }, { 0.44, 0.35 }, { 0.62, 0.6 }, { 0.72, 0.3 }, { 0.82, 0.66 } }
	for k, p in spots do
		box(p[1], p[2], 0.028, 0.05, if k % 2 == 0 then theme.primary else C.White, true)
	end
	box(0.47, 0.42, 0.014, 0.025, C.Yellow, true)
	box(0.24, 0.07, 0.44, 0.11, C.Dark)
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Position = UDim2.fromScale(0.03, 0.02)
	tl.Size = UDim2.fromScale(0.42, 0.1)
	tl.Font = Enum.Font.FredokaOne
	tl.TextScaled = true
	tl.Text = string.upper(string.sub(theme.name or "HOME", 1, 12)) .. "  2 - 1"
	tl.TextColor3 = C.White
	tl.Parent = sg
	sg.Parent = tv
end

Builders.YouthDorms = function(m, at, theme)
	-- walk-in chill area: sofa, TV, bean bags, games table (sofa and drinks machine come from Props)
	room(m, at, 75, -95, Vector3.new(18, 14, 34), theme.secondary, theme.primary, C.Path, "DORMS", nil, { wall = Enum.Material.Brick, floor = Enum.Material.WoodPlanks }, theme)
	-- front (z = -78): a second floor with lit bedroom windows and flower boxes
	local deco = decorator(m)
	deco(Vector3.new(16, 7, 30), at(75, 18.5, -96), theme.secondary, Enum.Material.Brick)
	deco(Vector3.new(17.4, 0.8, 31.4), at(75, 22.4, -96), theme.primary, Enum.Material.Metal)
	for _, dx in { -5, 0, 5 } do
		deco(Vector3.new(3, 3.4, 0.3), at(75 + dx, 19.4, -80.9), C.White)
		deco(Vector3.new(2.4, 2.8, 0.4), at(75 + dx, 19.4, -80.9), Color3.fromRGB(255, 225, 150), Enum.Material.Neon).Transparency = 0.25
		deco(Vector3.new(0.2, 2.8, 0.5), at(75 + dx, 19.4, -80.9), C.White)
		deco(Vector3.new(3.2, 0.7, 0.9), at(75 + dx, 17.4, -80.5), C.Wood, Enum.Material.Wood)
		for i = -1, 1 do
			deco(Vector3.new(0.8, 0.8, 0.8), at(75 + dx + i, 18, -80.5), if i == 0 then theme.primary else C.GrassDark, nil, Enum.PartType.Ball)
		end
	end
	local rug = Build.part(m, Vector3.new(11, 0.1, 9), at(75, 0.45, -103), theme.primary, { collide = false })
	rug.Material = Enum.Material.Fabric
	-- the big TV: a cabinet, a wide screen on the back wall and a live match on it
	Build.part(m, Vector3.new(12, 1.8, 2), at(75, 1.3, -109.8), C.Wood, { material = Enum.Material.WoodPlanks })
	Build.part(m, Vector3.new(12.4, 7.2, 0.4), at(75, 6.4, -110.6), C.Dark)
	local tv = Build.part(m, Vector3.new(11.8, 6.6, 0.2), at(75, 6.4, -110.3), Color3.fromRGB(46, 160, 80), { material = Enum.Material.Neon, collide = false })
	tv.Transparency = 0.15
	tvMatch(tv, theme)
	Build.light(tv, Color3.fromRGB(150, 255, 170), 14, 0.9)
	-- bunk beds along the walls, with club-colour blankets and white pillows
	for _, side in { -1, 1 } do
		for n = 0, 1 do
			local bz = -88 - n * 7.4
			local bx = 75 + side * 6.3
			for _, by in { 1.6, 5.8 } do
				Build.part(m, Vector3.new(3.4, 0.5, 6.6), at(bx, by, bz), C.Wood, { material = Enum.Material.WoodPlanks })
				deco(Vector3.new(3.2, 0.5, 6.3), at(bx, by + 0.5, bz), C.White, Enum.Material.Fabric)
				deco(Vector3.new(3.3, 0.55, 4.2), at(bx, by + 0.55, bz + 1.05), if n == 0 then theme.primary else theme.secondary, Enum.Material.Fabric)
				deco(Vector3.new(2.4, 0.5, 1.2), at(bx, by + 0.95, bz - 2.3), C.White, Enum.Material.Fabric)
			end
			for _, px in { -1.6, 1.6 } do
				for _, pz in { -3.2, 3.2 } do
					Build.part(m, Vector3.new(0.3, 7.6, 0.3), at(bx + px, 4.2, bz + pz), C.Wood, { material = Enum.Material.Wood })
				end
			end
		end
	end
	for i, x in { 69.4, 80.6 } do -- bean bags
		local bag = Build.part(m, Vector3.new(2.6, 2, 2.6), at(x, 1.4, -105.5), if i == 1 then theme.primary else theme.secondary, { shape = Enum.PartType.Ball })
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
	-- press conference corner near the entrance; the desk and TV camera come from Props
	Build.part(m, Vector3.new(16, 0.4, 13), at(44, 0.2, 98), CLAD, { material = Enum.Material.WoodPlanks })
	local wall = Build.part(m, Vector3.new(16, 8, 0.5), at(44, 4.4, 92), CLAD, { material = Enum.Material.Metal })
	Build.part(m, Vector3.new(16, 0.5, 0.7), at(44, 8.6, 92), theme.primary, { collide = false })
	Build.sign(wall, Enum.NormalId.Back, string.upper(theme.name or "PRESS CONFERENCE"), C.White)
end

Builders.MerchStall = function(m, at, theme)
	-- walk-in market: food stands and club merch inside (models from Props), with a snack seller
	room(m, at, -72, 64, Vector3.new(14, 10, 16), C.White, theme.primary, C.Path, "MARKET", theme.secondary, { wall = Enum.Material.WoodPlanks, floor = Enum.Material.WoodPlanks, roof = Enum.Material.Metal }, theme)
	-- front (z = 72): striped market roof and crates of fruit
	local deco = decorator(m)
	for i = 0, 6 do
		deco(Vector3.new(2, 0.3, 4.4), at(-78 + i * 2, 9.6, 74) * CFrame.Angles(math.rad(20), 0, 0), if i % 2 == 0 then theme.primary else theme.secondary, Enum.Material.Fabric)
	end
	local fruit = { Color3.fromRGB(230, 60, 50), Color3.fromRGB(255, 150, 40), Color3.fromRGB(110, 200, 70) }
	for i, dx in { -5.6, 5.6 } do
		deco(Vector3.new(2.6, 1.6, 2), at(-72 + dx, 0.8, 74.6), C.Wood, Enum.Material.WoodPlanks)
		for k = 0, 5 do
			deco(Vector3.new(0.8, 0.8, 0.8), at(-72 + dx - 0.8 + (k % 3) * 0.8, 1.9, 74.2 + (k // 3) * 0.8), fruit[(i + k // 3) % #fruit + 1], nil, Enum.PartType.Ball)
		end
	end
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

-- Round staircases in three corners (the locker room fills the south-west one). Each winds around a round
-- core that hides the corner tower, with a landing and two walkways per tier. Every stand is reached by one.
-- Which end of each stand (local z, -1 or 1) has a doorway:
local STAIR_DOORS: { [string]: { [number]: boolean } } = {
	West = { [1] = true },
	East = { [-1] = true, [1] = true },
	North = { [-1] = true, [1] = true },
	South = { [-1] = true },
}
local STAIR_IN, STAIR_OUT = 4.9, 9.2
local LAND_FROM, LAND_TO = 10, 110 -- degrees; 0 = along the end stand, 90 = towards the side stand

local function landingY(k: number): number
	return tierBase(k) + 4.7 -- level with row 2 of the tier
end

-- Corner coordinates: a = towards the middle of the end stand, b = towards the pitch.
local function cornerAt(at: At, sx: number, sz: number): (a: number, b: number, y: number) -> CFrame
	local cz = if sz < 0 then NORTH_EDGE - 15 else SOUTH_EDGE + 19
	return function(a: number, b: number, y: number): CFrame
		return at(sx * (40 - a), y, cz - sz * b)
	end
end

local function stairs(m: Model, at: At, theme: Theme, sx: number, sz: number, k: number)
	local p = cornerAt(at, sx, sz)
	local endB = if sz < 0 then 4.6 else 8.6 -- where the end stand's walkway leaves
	local top = landingY(k)
	local from = if k == 1 then 0 else landingY(k - 1)
	-- a box at this angle whose local X points outward
	local function polar(deg: number, radius: number, y: number): CFrame
		local t = math.rad(deg)
		local yaw = math.atan2(sz * math.sin(t), -sx * math.cos(t))
		return p(math.cos(t) * radius, math.sin(t) * radius, y) * CFrame.Angles(0, yaw, 0)
	end
	local function sector(deg: number, width: number, y: number, color: Color3, rail: string?)
		local long = 2 * STAIR_OUT * math.tan(math.rad(width / 2)) + 0.3
		Build.part(m, Vector3.new(STAIR_OUT - STAIR_IN + 0.4, 0.9, long), polar(deg, (STAIR_OUT + STAIR_IN) / 2 - 0.2, y - 0.45), color, { material = Enum.Material.DiamondPlate })
		if rail then
			Build.part(m, Vector3.new(0.2, 3, long), polar(deg, STAIR_OUT - 0.1, y + 1.5), C.Glass, { transparency = 0.55, name = rail })
			Build.part(m, Vector3.new(0.35, 0.3, long), polar(deg, STAIR_OUT - 0.1, y + 3.1), theme.primary, { material = Enum.Material.Metal, collide = false, name = rail })
		end
	end
	-- steps
	local n = if k == 1 then 24 else 16
	local first = if k == 1 then LAND_FROM - n * 15.5 else LAND_TO
	local last = if k == 1 then LAND_FROM else LAND_FROM + 360
	local wide = (last - first) / n
	for i = 1, n do
		sector(first + (i - 0.5) * wide, wide, from + (top - from) * i / (n + 1), if i % 2 == 0 then METAL else METAL:Lerp(C.Dark, 0.12), "StairRail")
	end
	-- landing: open where the walkways leave
	for i = 0, 7 do
		local w = (LAND_TO - LAND_FROM) / 8
		local deg = LAND_FROM + (i + 0.5) * w
		local a, b = math.cos(math.rad(deg)) * STAIR_OUT, math.sin(math.rad(deg)) * STAIR_OUT
		local rail: string? = "StairRail"
		if math.abs(a - 0.6) < 2.6 then
			rail = nil
		elseif math.abs(b - endB) < 2.6 then
			rail = "EndRail" -- removed when the end stand's walkway is built
		end
		sector(deg, w, top - 0.03, METAL, rail)
	end
	-- the round core, with rings in the club colours
	local low, high = if k == 1 then 0 else landingY(k - 1) + 7, top + 7
	Build.part(m, Vector3.new(high - low, STAIR_IN * 2, STAIR_IN * 2), p(0, 0, (low + high) / 2) * CFrame.Angles(0, 0, math.pi / 2), CLAD, { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal })
	for i, y in { high - 0.6, high - 2 } do
		Build.part(m, Vector3.new(0.7, STAIR_IN * 2 + 0.2, STAIR_IN * 2 + 0.2), p(0, 0, y) * CFrame.Angles(0, 0, math.pi / 2), if i == 1 then theme.primary else theme.secondary, { shape = Enum.PartType.Cylinder, material = Enum.Material.Metal, collide = false })
	end
	-- walkway to the side stand (West or East)
	local far = if sz < 0 then 15 else 19
	Build.part(m, Vector3.new(3.4, 0.9, far - 8), p(0.6, (far + 8) / 2, top - 0.45), METAL, { material = Enum.Material.DiamondPlate })
	for _, a in { -1.1, 2.3 } do
		local start = math.sqrt(STAIR_OUT ^ 2 - a * a)
		Build.part(m, Vector3.new(0.2, 3, far - start), p(a, (far + start) / 2, top + 1.5), C.Glass, { transparency = 0.55 })
	end
	if k == 1 then
		local mark = Build.part(m, Vector3.new(1, 1, 1), polar(first - 8, 7, 4), C.White, { transparency = 1, collide = false })
		Build.billboard(mark, "⬆ UPPER STANDS", 2, nil, 24)
	end
end

-- Walkways from the landings of tier k to the North and South stands. `built` = the models with those stairs.
local function endWalkways(m: Model, at: At, k: number, built: { string })
	for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 } } do
		local p = cornerAt(at, c[1], c[2])
		local b0 = if c[2] < 0 then 4.6 else 8.6
		local top = landingY(k)
		local near = if c[2] < 0 then 5.5 else 2.4 -- overlaps the round landing
		Build.part(m, Vector3.new(12 - near, 0.9, 3.4), p((12 + near) / 2, b0, top - 0.46), METAL, { material = Enum.Material.DiamondPlate })
		for _, b in { b0 - 1.7, b0 + 1.7 } do
			local start = math.sqrt(math.max(0, STAIR_OUT ^ 2 - b * b))
			local from = math.max(start, near)
			Build.part(m, Vector3.new(12 - from, 3, 0.2), p((12 + from) / 2, b, top + 1.5), C.Glass, { transparency = 0.55 })
		end
	end
	local plot = m.Parent
	for _, name in built do
		local other = plot and plot:FindFirstChild(name)
		if other then
			for _, r in other:GetChildren() do
				if r.Name == "EndRail" then
					r:Destroy()
				end
			end
		end
	end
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
			if i == 0 or i == seats - 1 then
				continue -- aisle at each end, to walk up from the stairs
			end
			local z = -s.length / 2 + 3 + i * (s.length - 6) / math.max(1, seats - 1)
			local col = if row == 3 then theme.secondary else seatShade(theme.primary, if i % 2 == 0 then 0.05 * k else 0.05 * k + 0.12)
			seat(m, Vector3.new(2, 1, 3.5), f(x - 0.4, base + h + 0.5, z) * SEAT_ROT, col)
		end
	end
	Build.part(m, Vector3.new(1, 13, s.length), f(20, base + 6.5, 0), CLAD, { material = Enum.Material.Metal })
	for _, e in { -1, 1 } do -- end walls: glass with a metal frame
		local z = e * (s.length / 2 - 0.5)
		if STAIR_DOORS[side][e] then
			-- a doorway onto row 2, where the corner staircase arrives
			Build.part(m, Vector3.new(6.3, 13, 1), f(2.65, base + 6.5, z), C.Glass, { transparency = 0.5 })
			Build.part(m, Vector3.new(11.5, 13, 1), f(14.75, base + 6.5, z), C.Glass, { transparency = 0.5 })
			Build.part(m, Vector3.new(3.2, 1.8, 1), f(7.4, base + 12.1, z), theme.primary, { material = Enum.Material.Metal })
		else
			Build.part(m, Vector3.new(21, 13, 1), f(10, base + 6.5, z), C.Glass, { transparency = 0.5 })
		end
		for row = 1, 5 do -- half steps up the aisle
			Build.part(m, Vector3.new(1, 0.8, 4), f(row * 3.2 - 1.1, base + 1.5 + (row - 1) * 1.6 + 0.4, e * (s.length / 2 - 3.2)), C.Concrete, { material = Enum.Material.Concrete })
		end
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
	stairs(m, at, theme, -1, -1, 1)
end
Builders.StadiumLv3 = function(m, at, theme)
	upperTier(m, at, theme, "East", 1)
	stairs(m, at, theme, 1, -1, 1)
	stairs(m, at, theme, 1, 1, 1)
end
Builders.StadiumLv4 = function(m, at, theme)
	upperTier(m, at, theme, "North", 1)
	upperTier(m, at, theme, "South", 1)
	endWalkways(m, at, 1, { "StadiumLv2", "StadiumLv3" })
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
				Build.light(lamp, Color3.fromRGB(255, 250, 235), 30, 0.3)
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
-- Giant screens on top of the four corner towers, facing the pitch, at height y.
local function cornerScreens(m: Model, at: At, theme: Theme, y: number)
	local centre = at(0, y, PITCH_Z).Position
	for i, t in TOWERS do
		local pos = at(t[1], y, t[2]).Position
		local cf = CFrame.lookAt(pos, Vector3.new(centre.X, pos.Y, centre.Z))
		Build.part(m, Vector3.new(1.4, y - 35, 1.4), cf * CFrame.new(0, -(y - 27) / 2, 1), C.Dark)
		local screen = Build.part(m, Vector3.new(16, 9, 1), cf, C.Dark)
		metal(Build.part(m, Vector3.new(17, 10, 0.6), cf * CFrame.new(0, 0, 0.6), CLAD))
		Build.part(m, Vector3.new(17, 0.5, 0.7), cf * CFrame.new(0, -4.8, 0.5), theme.primary)
		local text = ({ "⚽ GOAL! ⚽", string.upper(theme.name or "HOME"), "HOME 0 - 0 AWAY", "🔥 WHAT A SHOT 🔥" })[i]
		Build.sign(screen, Enum.NormalId.Front, text, Color3.fromRGB(120, 255, 140))
	end
end
-- Fireworks launchers above the screens.
local function cornerFireworks(m: Model, at: At, theme: Theme, y: number)
	for _, t in TOWERS do
		local p = Build.part(m, Vector3.new(3, 2, 3), at(t[1], y, t[2]), CLAD)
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
-- The staircases grow with the stadium, so the screens (and fireworks) move up out of their way.
local function liftTowers(m: Model, at: At, theme: Theme, y: number)
	local plot = m.Parent
	for name, build in { StadiumLv7 = cornerScreens, StadiumLv11 = cornerFireworks } do
		local old = plot and plot:FindFirstChild(name)
		if old then
			old:ClearAllChildren()
			build(old :: Model, at, theme, if name == "StadiumLv7" then y else y + 6)
		end
	end
end
Builders.StadiumLv7 = function(m, at, theme)
	cornerScreens(m, at, theme, 44)
end
Builders.StadiumLv8 = function(m, at, theme)
	upperTier(m, at, theme, "West", 2)
	upperTier(m, at, theme, "East", 2)
	for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 } } do
		stairs(m, at, theme, c[1], c[2], 2)
	end
	liftTowers(m, at, theme, 50)
end
Builders.StadiumLv9 = function(m, at, theme)
	upperTier(m, at, theme, "North", 2)
	upperTier(m, at, theme, "South", 2)
	endWalkways(m, at, 2, { "StadiumLv8" })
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
	cornerFireworks(m, at, theme, 56)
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
	for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 } } do
		stairs(m, at, theme, c[1], c[2], 3)
	end
	liftTowers(m, at, theme, 64)
end
Builders.StadiumLv14 = function(m, at, theme)
	upperTier(m, at, theme, "North", 3)
	upperTier(m, at, theme, "South", 3)
	endWalkways(m, at, 3, { "StadiumLv13" })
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
