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

return Config
