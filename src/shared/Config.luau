--!strict
-- Game-wide tuning. Everything a designer may want to tweak lives here.

local Config = {}

Config.GameName = "Football Powers"

-- Roblox UserIds that get the in-game "Creator" title. The experience owner
-- (game.CreatorId) is added automatically at runtime; add the brother's id here.
Config.Creators = {} :: { [number]: boolean }

---------------------------------------------------------------- tycoon
Config.MaxPlots = 8
Config.PlotRingRadius = 330
Config.StartCash = 15 -- enough to buy the first pad right away
Config.OfflineRate = 0.25 -- share of normal income earned while away
Config.OfflineMaxSeconds = 8 * 3600
Config.SafeCollectRange = 14

export type PadDef = {
	id: string,
	name: string,
	price: number,
	requires: string?,
	income: number, -- Cash per second added once owned
}

-- Division 5 build path (~50 min for a new player without matches; tuned with a
-- simulation: prices grow about x1.36 per step, payback time grows from ~7 s to ~22 min).
-- Main path: pitch -> stands -> roof -> VIP boxes -> Stadium Finish. Side branches: decor and extras.
Config.Pads = {
	{ id = "DirtPitch", name = "Dirt Pitch", price = 0, requires = nil, income = 1 },
	{ id = "TicketBooth", name = "Ticket Booth", price = 10, requires = "DirtPitch", income = 2 },
	{ id = "Benches", name = "Team Benches", price = 20, requires = "TicketBooth", income = 3 },
	{ id = "Flags", name = "Club Flags", price = 30, requires = "TicketBooth", income = 3 },
	{ id = "GrassPitch", name = "Grass Pitch", price = 40, requires = "Benches", income = 3 },
	{ id = "Trees", name = "Trees", price = 55, requires = "Benches", income = 3 },
	{ id = "Cones", name = "Training Cones", price = 75, requires = "GrassPitch", income = 3 },
	{ id = "Fountain", name = "Fountain", price = 100, requires = "GrassPitch", income = 3 },
	{ id = "SnackKiosk", name = "Snack Kiosk", price = 140, requires = "GrassPitch", income = 3 },
	{ id = "LockerRoom", name = "Locker Room", price = 190, requires = "Cones", income = 3 },
	{ id = "PracticeGoals", name = "Practice Goals", price = 250, requires = "Cones", income = 3 },
	{ id = "BurgerStand", name = "Burger Stand", price = 350, requires = "SnackKiosk", income = 4 },
	{ id = "Floodlights", name = "Floodlights", price = 470, requires = "LockerRoom", income = 4 },
	{ id = "Gym", name = "Club Gym", price = 640, requires = "LockerRoom", income = 4 },
	{ id = "SmallStand", name = "Main Stand", price = 870, requires = "Floodlights", income = 5 },
	{ id = "Parking", name = "Car Park", price = 1200, requires = "Floodlights", income = 6 },
	{ id = "MedicalRoom", name = "Medical Room", price = 1600, requires = "Gym", income = 7 },
	{ id = "ClubStatue", name = "Club Statue", price = 2200, requires = "SmallStand", income = 8 },
	{ id = "Academy", name = "Youth Academy", price = 3000, requires = "SmallStand", income = 10 },
	{ id = "EastStand", name = "East Stand", price = 4100, requires = "SmallStand", income = 12 },
	{ id = "ClubBus", name = "Club Bus", price = 5500, requires = "Parking", income = 14 },
	{ id = "FanShop", name = "Fan Shop", price = 7500, requires = "EastStand", income = 17 },
	{ id = "NorthStand", name = "North Stand", price = 10000, requires = "EastStand", income = 20 },
	{ id = "YouthDorms", name = "Youth Dorms", price = 14000, requires = "Academy", income = 25 },
	{ id = "Scoreboard", name = "Scoreboard", price = 19000, requires = "NorthStand", income = 31 },
	{ id = "PressBox", name = "Press Box", price = 26000, requires = "EastStand", income = 39 },
	{ id = "SouthStand", name = "South Stand", price = 35000, requires = "NorthStand", income = 47 },
	{ id = "MerchStall", name = "Merch Stall", price = 47000, requires = "FanShop", income = 58 },
	{ id = "TicketGates", name = "Ticket Gates", price = 65000, requires = "SouthStand", income = 74 },
	{ id = "BigScreen", name = "Big Screen", price = 88000, requires = "Scoreboard", income = 92 },
	{ id = "TrophyRoom", name = "Trophy Room", price = 120000, requires = "SouthStand", income = 115 },
	{ id = "Roof", name = "Stadium Roof", price = 160000, requires = "TrophyRoom", income = 142 },
	{ id = "VIPBoxes", name = "VIP Boxes", price = 220000, requires = "Roof", income = 181 },
	{ id = "StadiumFinish", name = "Stadium Finish", price = 300000, requires = "VIPBoxes", income = 230 },
} :: { PadDef }

Config.FinalPad = "StadiumFinish"
-- Studio-only testing aid: start with every facility built. Has no effect in a live game.
Config.DebugOwnAllInStudio = false

---------------------------------------------------------------- club creator
Config.ClubNameMin = 3
Config.ClubNameMax = 22
Config.ClubColors = {
	Color3.fromRGB(220, 40, 50), -- red
	Color3.fromRGB(255, 140, 30), -- orange
	Color3.fromRGB(255, 210, 40), -- yellow
	Color3.fromRGB(60, 190, 80), -- green
	Color3.fromRGB(30, 150, 140), -- teal
	Color3.fromRGB(80, 180, 255), -- sky
	Color3.fromRGB(30, 60, 170), -- navy
	Color3.fromRGB(130, 60, 200), -- purple
	Color3.fromRGB(240, 100, 170), -- pink
	Color3.fromRGB(245, 245, 245), -- white
	Color3.fromRGB(40, 40, 45), -- black
	Color3.fromRGB(150, 150, 160), -- silver
}
-- Random club names are built only from these words, so they never need filtering.
Config.ClubWordsA = { "Thunder", "Rocket", "Golden", "Iron", "Rapid", "Royal", "Lightning", "Storm", "Crystal", "Shadow", "Blazing", "Mighty", "Lucky", "Turbo", "Cosmic", "Wild" }
Config.ClubWordsB = { "Rovers", "United", "Strikers", "Comets", "Lions", "Falcons", "Wanderers", "Dragons", "Rangers", "Stars", "Titans", "Wolves", "Sharks", "Athletic", "Phoenix", "Kickers" }

Config.PadById = {} :: { [string]: PadDef }
for _, p in Config.Pads do
	Config.PadById[p.id] = p
end

---------------------------------------------------------------- match
Config.Arena = {
	GroundY = 0,
	HalfLength = 60, -- goal lines at x = +-60
	HalfWidth = 38,
	GoalHalfWidth = 10,
	GoalHeight = 8,
	GoalDepth = 6,
	KeeperX = 57,
	BallRadius = 1.1,
}

Config.Match = {
	Duration = 180,
	Countdown = 3,
	GoalPause = 3,
	WalkSpeed = 16,
	SprintSpeed = 24,
	StaminaDrain = 0.28,
	StaminaRegen = 0.2,
	KickCooldown = 0.3,
	MaxKickSpeed = 135,
	ClaimRange = 6,
	TackleRange = 9,
	TackleCooldown = 1.5,
	StunTime = 1.0,
	DribbleCooldown = 3,
	DribbleImmune = 0.6,
	-- CPU difficulty
	Difficulty = {
		Easy = { walk = 12, keeperSave = 0.3, tacklePerSec = 0.35, shotSpeed = 62, shootRange = 22, reaction = 1.4 },
		Medium = { walk = 14.5, keeperSave = 0.45, tacklePerSec = 0.7, shotSpeed = 78, shootRange = 26, reaction = 1.0 },
		Hard = { walk = 16.5, keeperSave = 0.6, tacklePerSec = 1.1, shotSpeed = 92, shootRange = 30, reaction = 0.6 },
	},
	OwnKeeperSave = 0.6,
	-- Rewards (multiplied by your income per second, with a floor)
	WinIncomeSeconds = 90,
	WinMinCash = 100,
	WinTrophies = 3,
	DrawTrophies = 1,
	LossShare = 0.25,
	-- Scout Tokens (earned only, never sold)
	WinTokens = 3,
	DrawTokens = 2,
	LossTokens = 1,
}

---------------------------------------------------------------- powers
export type PowerDef = {
	id: string,
	name: string,
	cooldown: number, -- seconds at level 1
	cooldownPerLevel: number, -- seconds removed per extra level
	maxLevel: number,
	speedMul: number,
	maxSpeed: number,
	keeperPenalty: number, -- subtracted from keeper save chance
}

Config.Powers = {
	FireShot = {
		id = "FireShot",
		name = "Fire Shot",
		cooldown = 20,
		cooldownPerLevel = 2,
		maxLevel = 5,
		speedMul = 1.45,
		maxSpeed = 190,
		keeperPenalty = 0.35,
	},
} :: { [string]: PowerDef }

---------------------------------------------------------------- rival CPU clubs (original, fictional)
Config.RivalClubs = {
	{ name = "Thames Thunder FC", primary = Color3.fromRGB(28, 40, 92), secondary = Color3.fromRGB(240, 190, 40) },
	{ name = "Meseta Royals", primary = Color3.fromRGB(240, 240, 245), secondary = Color3.fromRGB(110, 60, 170) },
	{ name = "Costa Mariners", primary = Color3.fromRGB(20, 150, 150), secondary = Color3.fromRGB(245, 130, 40) },
	{ name = "Mill Town Bees", primary = Color3.fromRGB(30, 30, 30), secondary = Color3.fromRGB(250, 210, 40) },
	{ name = "Navigli Falcons", primary = Color3.fromRGB(200, 30, 40), secondary = Color3.fromRGB(245, 245, 245) },
	{ name = "Alpine Lions", primary = Color3.fromRGB(190, 30, 50), secondary = Color3.fromRGB(150, 150, 160) },
	{ name = "Seine Comets", primary = Color3.fromRGB(30, 70, 170), secondary = Color3.fromRGB(200, 205, 215) },
	{ name = "Riachuelo Tango", primary = Color3.fromRGB(120, 190, 235), secondary = Color3.fromRGB(20, 35, 80) },
	{ name = "Copacabana Waves", primary = Color3.fromRGB(40, 160, 70), secondary = Color3.fromRGB(250, 215, 40) },
	{ name = "Muralla Pirates", primary = Color3.fromRGB(240, 120, 30), secondary = Color3.fromRGB(25, 25, 25) },
}


---------------------------------------------------------------- footballers
export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"
export type FootballerDef = {
	id: string,
	name: string,
	rarity: Rarity,
	pos: "GK" | "DEF" | "MID" | "FWD",
	pace: number,
	shot: number,
	defense: number,
}

Config.StartTokens = 3
Config.ScoutCost = 1 -- tokens per scout

Config.Rarities = { "Common", "Uncommon", "Rare", "Epic", "Legendary" } :: { Rarity }
Config.RarityInfo = {
	-- odds in percent (must add up to 100). Shown to players exactly as written here.
	-- bonus: % added to your facility income; flat: extra $/s.
	Common = { odds = 55, bonus = 3, flat = 1, color = Color3.fromRGB(200, 205, 215), sellSeconds = 20 },
	Uncommon = { odds = 27, bonus = 6, flat = 2, color = Color3.fromRGB(90, 220, 110), sellSeconds = 50 },
	Rare = { odds = 12, bonus = 12, flat = 4, color = Color3.fromRGB(80, 160, 255), sellSeconds = 130 },
	Epic = { odds = 5, bonus = 25, flat = 8, color = Color3.fromRGB(190, 90, 255), sellSeconds = 400 },
	Legendary = { odds = 1, bonus = 50, flat = 16, color = Color3.fromRGB(255, 200, 40), sellSeconds = 1000 },
}
-- Pity: at most this many scouts in a row without Epic or better; the next one is guaranteed Epic+.
Config.PityEvery = 30

-- Squad size: base slots + slots from facilities.
Config.BaseSquadSlots = 3
Config.SquadSlotsFrom = {
	Benches = 1, LockerRoom = 1, SmallStand = 2, Academy = 2, EastStand = 1,
	NorthStand = 1, SouthStand = 1, YouthDorms = 2, StadiumFinish = 2,
} :: { [string]: number }
Config.MaxWalkers = 8 -- footballers shown training on the plot (performance)

-- Transfer Market: a few specific footballers for Cash, no randomness in what you get.
Config.MarketSize = 4
Config.MarketRotateSeconds = 600
Config.MarketWeights = { Common = 40, Uncommon = 35, Rare = 20, Epic = 5 } :: { [string]: number }
-- price = max(min, facility income per second * seconds)
Config.MarketPrice = {
	Common = { min = 60, seconds = 60 },
	Uncommon = { min = 250, seconds = 150 },
	Rare = { min = 1200, seconds = 400 },
	Epic = { min = 7000, seconds = 1200 },
} :: { [string]: { min: number, seconds: number } }

-- Academy: trains a free youth player every few minutes once built.
Config.AcademySeconds = 600
Config.AcademyDormsSeconds = 360 -- with Youth Dorms
Config.AcademyOdds = { Common = 80, Uncommon = 18, Rare = 2 } :: { [string]: number }

-- Original, made-up footballers (no real players).
Config.Footballers = {
	-- Common
	{ id = "c01", name = "Sprinty Sam", rarity = "Common", pos = "MID", pace = 62, shot = 40, defense = 38 },
	{ id = "c02", name = "Nutmeg Ned", rarity = "Common", pos = "FWD", pace = 55, shot = 52, defense = 30 },
	{ id = "c03", name = "Wall Walter", rarity = "Common", pos = "DEF", pace = 40, shot = 30, defense = 60 },
	{ id = "c04", name = "Safe Hands Sally", rarity = "Common", pos = "GK", pace = 35, shot = 25, defense = 62 },
	{ id = "c05", name = "Chip Charlie", rarity = "Common", pos = "MID", pace = 50, shot = 55, defense = 40 },
	{ id = "c06", name = "Corner Cora", rarity = "Common", pos = "MID", pace = 48, shot = 50, defense = 45 },
	{ id = "c07", name = "Offside Ollie", rarity = "Common", pos = "FWD", pace = 60, shot = 50, defense = 25 },
	{ id = "c08", name = "Long Throw Lenny", rarity = "Common", pos = "DEF", pace = 45, shot = 35, defense = 56 },
	{ id = "c09", name = "Puddle Pete", rarity = "Common", pos = "DEF", pace = 42, shot = 32, defense = 55 },
	{ id = "c10", name = "Bouncy Bea", rarity = "Common", pos = "FWD", pace = 58, shot = 48, defense = 30 },
	{ id = "c11", name = "Muddy Mo", rarity = "Common", pos = "MID", pace = 52, shot = 44, defense = 46 },
	{ id = "c12", name = "Lucky Lou", rarity = "Common", pos = "GK", pace = 38, shot = 22, defense = 58 },
	-- Uncommon
	{ id = "u01", name = "Volley Vinnie", rarity = "Uncommon", pos = "FWD", pace = 64, shot = 66, defense = 32 },
	{ id = "u02", name = "Header Hank", rarity = "Uncommon", pos = "DEF", pace = 50, shot = 45, defense = 68 },
	{ id = "u03", name = "Stepover Stella", rarity = "Uncommon", pos = "MID", pace = 68, shot = 58, defense = 40 },
	{ id = "u04", name = "Slide Tackle Sid", rarity = "Uncommon", pos = "DEF", pace = 55, shot = 35, defense = 70 },
	{ id = "u05", name = "Feint Felix", rarity = "Uncommon", pos = "MID", pace = 66, shot = 60, defense = 42 },
	{ id = "u06", name = "Lob Lola", rarity = "Uncommon", pos = "FWD", pace = 60, shot = 68, defense = 30 },
	{ id = "u07", name = "Glove Gus", rarity = "Uncommon", pos = "GK", pace = 40, shot = 28, defense = 70 },
	{ id = "u08", name = "Turbo Tilly", rarity = "Uncommon", pos = "MID", pace = 74, shot = 52, defense = 38 },
	{ id = "u09", name = "Big Bertie Boots", rarity = "Uncommon", pos = "DEF", pace = 46, shot = 50, defense = 66 },
	-- Rare
	{ id = "r01", name = "Cannon Carla", rarity = "Rare", pos = "FWD", pace = 70, shot = 80, defense = 35 },
	{ id = "r02", name = "Tiki Taka Tom", rarity = "Rare", pos = "MID", pace = 72, shot = 70, defense = 55 },
	{ id = "r03", name = "Iron Ivan", rarity = "Rare", pos = "DEF", pace = 60, shot = 45, defense = 82 },
	{ id = "r04", name = "Rabona Rita", rarity = "Rare", pos = "FWD", pace = 76, shot = 75, defense = 30 },
	{ id = "r05", name = "Spider Steve", rarity = "Rare", pos = "GK", pace = 45, shot = 30, defense = 84 },
	{ id = "r06", name = "Curly Curve", rarity = "Rare", pos = "MID", pace = 68, shot = 78, defense = 48 },
	{ id = "r07", name = "Dizzy Dribbler", rarity = "Rare", pos = "MID", pace = 80, shot = 66, defense = 40 },
	-- Epic
	{ id = "e01", name = "Captain Comet", rarity = "Epic", pos = "FWD", pace = 86, shot = 88, defense = 40 },
	{ id = "e02", name = "The Great Wall", rarity = "Epic", pos = "DEF", pace = 66, shot = 50, defense = 92 },
	{ id = "e03", name = "Maestro Max", rarity = "Epic", pos = "MID", pace = 80, shot = 84, defense = 62 },
	{ id = "e04", name = "Octopus Otto", rarity = "Epic", pos = "GK", pace = 50, shot = 35, defense = 93 },
	{ id = "e05", name = "Rocket Rosa", rarity = "Epic", pos = "FWD", pace = 92, shot = 82, defense = 36 },
	-- Legendary
	{ id = "l01", name = "Thunderfoot", rarity = "Legendary", pos = "FWD", pace = 94, shot = 98, defense = 45 },
	{ id = "l02", name = "Mister Magic", rarity = "Legendary", pos = "MID", pace = 92, shot = 94, defense = 70 },
	{ id = "l03", name = "The Fortress", rarity = "Legendary", pos = "GK", pace = 60, shot = 40, defense = 99 },
} :: { FootballerDef }

Config.FootballerById = {} :: { [string]: FootballerDef }
Config.FootballersByRarity = {} :: { [string]: { FootballerDef } }
for _, f in Config.Footballers do
	Config.FootballerById[f.id] = f
	Config.FootballersByRarity[f.rarity] = Config.FootballersByRarity[f.rarity] or {}
	table.insert(Config.FootballersByRarity[f.rarity], f)
end

return Config
