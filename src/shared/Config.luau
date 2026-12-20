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

-- Ordered main path + a couple of branches (SnackKiosk, Scoreboard).
Config.Pads = {
	{ id = "DirtPitch", name = "Dirt Pitch", price = 0, requires = nil, income = 1 },
	{ id = "TicketBooth", name = "Ticket Booth", price = 10, requires = "DirtPitch", income = 2 },
	{ id = "Benches", name = "Team Benches", price = 40, requires = "TicketBooth", income = 3 },
	{ id = "GrassPitch", name = "Grass Pitch", price = 120, requires = "Benches", income = 6 },
	{ id = "Cones", name = "Training Cones", price = 260, requires = "GrassPitch", income = 8 },
	{ id = "SnackKiosk", name = "Snack Kiosk", price = 450, requires = "GrassPitch", income = 12 },
	{ id = "LockerRoom", name = "Locker Room", price = 700, requires = "Cones", income = 15 },
	{ id = "Floodlights", name = "Floodlights", price = 1500, requires = "LockerRoom", income = 22 },
	{ id = "SmallStand", name = "Main Stand", price = 3200, requires = "Floodlights", income = 40 },
	{ id = "Scoreboard", name = "Scoreboard", price = 5000, requires = "SmallStand", income = 55 },
	{ id = "FanShop", name = "Fan Shop", price = 7500, requires = "SmallStand", income = 70 },
	{ id = "Academy", name = "Youth Academy", price = 12000, requires = "FanShop", income = 110 },
} :: { PadDef }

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
