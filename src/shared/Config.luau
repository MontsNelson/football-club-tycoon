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
-- Club reset: needs Stadium Finish. Buildings and coins start again; each reset adds this much income for good.
Config.Rebirth = { bonus = 0.2, max = 10 } -- 20% more per reset, up to x3
function Config.rebirthMult(n: number): number
	return 1 + Config.Rebirth.bonus * math.clamp(n, 0, Config.Rebirth.max)
end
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
-- With the aid above: the stadium level to start at (1 = levels not bought yet).
Config.DebugStadiumLevel = 1

-- Stadium levels: after Stadium Finish the stadium keeps growing, up to level 15.
-- Each level is a pad (id "StadiumLv<n>") that needs the one before it.
-- Prices grow x1.6 per level, income x1.4, so each level takes a bit longer than the last.
Config.StadiumMaxLevel = 15
Config.StadiumLevelNames = {
	[2] = "West Upper Tier",
	[3] = "East Upper Tier",
	[4] = "End Upper Tiers",
	[5] = "LED Ring + New Roof",
	[6] = "Roof Floodlights",
	[7] = "Giant Corner Screens",
	[8] = "Top Tiers West & East",
	[9] = "Top Tiers at the Ends",
	[10] = "Sky Roof + Grand Arch",
	[11] = "Fireworks",
	[12] = "Golden Trim",
	[13] = "Sky Tiers West & East",
	[14] = "Sky Tiers at the Ends",
	[15] = "Legend Stadium",
}
do
	local price, income = 500000, 300
	for lv = 2, Config.StadiumMaxLevel do
		local nice = if price >= 1e7 then math.floor(price / 1e6 + 0.5) * 1e6 else math.floor(price / 1e5 + 0.5) * 1e5
		table.insert(Config.Pads, {
			id = "StadiumLv" .. lv,
			name = `Stadium Lv {lv}: {Config.StadiumLevelNames[lv]}`,
			price = nice,
			requires = if lv == 2 then Config.FinalPad else "StadiumLv" .. (lv - 1),
			income = math.floor(income / 10 + 0.5) * 10,
		})
		price *= 1.6
		income *= 1.4
	end
end

-- Stadium level of a player's Owned set (1 = finished stadium or less).
function Config.stadiumLevel(owned: { [string]: boolean }): number
	local lv = 1
	for i = 2, Config.StadiumMaxLevel do
		if owned["StadiumLv" .. i] then
			lv = i
		end
	end
	return lv
end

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
-- Club crest (badge): shape, pattern and icon, drawn in the club colours.
Config.CrestShapes = { "Circle", "Shield", "Diamond", "Square", "Oval", "Round Shield", "Crown Shield", "Star Circle", "Burst" }
Config.CrestPatterns = { "Plain", "Stripes", "Halves", "Band", "Ring", "Quarters", "Sash", "Hoops" }
Config.CrestIcons = { "⚽", "⭐", "🦁", "🐺", "🦅", "🐉", "⚡", "🔥", "👑", "🛡️", "🐂", "🦈", "🐯", "🌙", "💎", "🚀" }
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
	HalfLength = 70, -- goal lines at x = +-70
	HalfWidth = 44,
	GoalHalfWidth = 10,
	GoalHeight = 8,
	GoalDepth = 6,
	KeeperX = 67,
	BallRadius = 1.1,
}

Config.Match = {
	Duration = 180,
	GoalsToWin = 5, -- first team to 5 wins straight away
	Countdown = 3,
	WalkOut = 2.5, -- seconds before the first countdown while the teams come out of the tunnel
	-- Referee: a tackle from behind can be a foul (yellow card; the second one is red = time out)
	FoulChance = 0.35,
	FoulStun = 1.2,
	RedCardStun = 6,
	GoalPause = 3, -- celebration before the next kick-off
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
		-- your very first match: extra easy so you learn and win
		Guided = { walk = 10, keeperSave = 0.12, tacklePerSec = 0.12, shotSpeed = 55, shootRange = 18, reaction = 1.8, cashMult = 1, winTokens = 3 },
		Easy = { walk = 12, keeperSave = 0.3, tacklePerSec = 0.35, shotSpeed = 62, shootRange = 22, reaction = 1.4, cashMult = 1, winTokens = 2 },
		Medium = { walk = 14.5, keeperSave = 0.45, tacklePerSec = 0.7, shotSpeed = 78, shootRange = 26, reaction = 1.0, cashMult = 1.5, winTokens = 3 },
		Hard = { walk = 16.5, keeperSave = 0.6, tacklePerSec = 1.1, shotSpeed = 92, shootRange = 30, reaction = 0.6, cashMult = 2.5, winTokens = 5 },
		-- trophy bosses (1v1, started from the Trophy Room): each one is hard in its own way
		BossWall = { walk = 15, keeperSave = 0.72, tacklePerSec = 0.8, shotSpeed = 84, shootRange = 26, reaction = 0.8, cashMult = 2, winTokens = 5 },
		BossBolt = { walk = 19, keeperSave = 0.5, tacklePerSec = 1.2, shotSpeed = 92, shootRange = 30, reaction = 0.45, cashMult = 3, winTokens = 7 },
		BossTitan = { walk = 18.5, keeperSave = 0.68, tacklePerSec = 1.5, shotSpeed = 112, shootRange = 38, reaction = 0.35, cashMult = 4, winTokens = 10 },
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
	icon: string,
	desc: string,
	order: number,
	cooldown: number, -- seconds at level 1
	cooldownPerLevel: number, -- seconds removed per extra level (max 4 levels => small, skill still wins)
	maxLevel: number,
	needsBall: boolean, -- must have / be next to the ball
	unlockCash: number, -- 0 = everyone starts with it
	unlockTrophies: number, -- trophies needed too (0 everywhere: powers are bought with coins only)
	upgradeBase: number, -- cash for level 2; each level after costs x2.2
	-- effect numbers (only some are used by each power)
	speedMul: number?,
	maxSpeed: number?,
	keeperPenalty: number?,
	distance: number?,
	duration: number?,
	range: number?,
}

-- Trophy bosses: beat one to win its cup for your Trophy Room, for good. Each boss opens the next one.
export type BossDef = { id: string, order: number, name: string, boss: string, cup: string, difficulty: string, primary: Color3, secondary: Color3, hint: string }
Config.Bosses = {
	Wall = { id = "Wall", order = 1, name = "Ironwall FC", boss = "The Wall", cup = "Challenge Cup", difficulty = "BossWall", primary = Color3.fromRGB(70, 75, 90), secondary = Color3.fromRGB(230, 185, 70), hint = "Hardest keeper around. Get close before you shoot!" },
	Bolt = { id = "Bolt", order = 2, name = "Thunder Town", boss = "Captain Bolt", cup = "Champions Cup", difficulty = "BossBolt", primary = Color3.fromRGB(255, 205, 40), secondary = Color3.fromRGB(40, 60, 170), hint = "Super fast. Shield the ball and dribble past!" },
	Titan = { id = "Titan", order = 3, name = "Titan United", boss = "The Titan", cup = "Golden Boot", difficulty = "BossTitan", primary = Color3.fromRGB(120, 20, 40), secondary = Color3.fromRGB(20, 20, 25), hint = "Shoots from miles out. Tackle early!" },
} :: { [string]: BossDef }

Config.PowerSlots = 1 -- equipped powers (Extra Power Slot pass / promotion later)

Config.Powers = {
	FireShot = {
		id = "FireShot", name = "Fire Shot", icon = "🔥", order = 1,
		desc = "A blazing fast shot. Keepers struggle to stop it.",
		cooldown = 20, cooldownPerLevel = 2, maxLevel = 5, needsBall = true,
		unlockCash = 0, unlockTrophies = 0, upgradeBase = 300,
		speedMul = 1.45, maxSpeed = 190, keeperPenalty = 0.35,
	},
	LightningDash = {
		id = "LightningDash", name = "Lightning Dash", icon = "⚡", order = 2,
		desc = "Teleport forward with the ball, past defenders.",
		cooldown = 12, cooldownPerLevel = 1, maxLevel = 5, needsBall = false,
		unlockCash = 500, unlockTrophies = 0, upgradeBase = 800,
		distance = 18,
	},
	IceTackle = {
		id = "IceTackle", name = "Ice Tackle", icon = "❄️", order = 3,
		desc = "Long-range tackle that freezes and slows the ball carrier.",
		cooldown = 15, cooldownPerLevel = 1.5, maxLevel = 5, needsBall = false,
		unlockCash = 1500, unlockTrophies = 0, upgradeBase = 2000,
		range = 14, duration = 2,
	},
	SpeedBurst = {
		id = "SpeedBurst", name = "Speed Burst", icon = "💨", order = 2.5,
		desc = "Run 30% faster for a few seconds. You can still be tackled.",
		cooldown = 16, cooldownPerLevel = 1.5, maxLevel = 5, needsBall = false,
		unlockCash = 1000, unlockTrophies = 0, upgradeBase = 1200,
		duration = 3,
	},
	CurveShot = {
		id = "CurveShot", name = "Curve Shot", icon = "🌀", order = 4,
		desc = "A shot that bends around players into the goal.",
		cooldown = 14, cooldownPerLevel = 1.5, maxLevel = 5, needsBall = true,
		unlockCash = 4000, unlockTrophies = 0, upgradeBase = 5000,
		speedMul = 1.2, maxSpeed = 160, keeperPenalty = 0.2,
	},
	MagnetControl = {
		id = "MagnetControl", name = "Magnet Control", icon = "🧲", order = 5,
		desc = "Pull a loose ball straight to your feet.",
		cooldown = 16, cooldownPerLevel = 1.5, maxLevel = 5, needsBall = false,
		unlockCash = 10000, unlockTrophies = 0, upgradeBase = 12000,
		range = 30,
	},
	TornadoDribble = {
		id = "TornadoDribble", name = "Tornado Dribble", icon = "🌪️", order = 6,
		desc = "Spin past everyone: faster and tackle-proof for a moment.",
		cooldown = 18, cooldownPerLevel = 1.5, maxLevel = 5, needsBall = false,
		unlockCash = 25000, unlockTrophies = 0, upgradeBase = 30000,
		duration = 1.5,
	},
	GiantKeeper = {
		id = "GiantKeeper", name = "Giant Keeper", icon = "🧤", order = 7,
		desc = "Your keeper grows huge and saves almost everything.",
		cooldown = 25, cooldownPerLevel = 2, maxLevel = 5, needsBall = false,
		unlockCash = 60000, unlockTrophies = 0, upgradeBase = 70000,
		duration = 4,
	},
} :: { [string]: PowerDef }

function Config.powerCooldown(id: string, level: number): number
	local def = Config.Powers[id]
	return def.cooldown - (math.clamp(level, 1, def.maxLevel) - 1) * def.cooldownPerLevel
end

function Config.powerUpgradeCost(id: string, level: number): number
	-- cost to go from `level` to `level + 1`
	local def = Config.Powers[id]
	return math.floor(def.upgradeBase * 2.2 ^ (level - 1))
end

---------------------------------------------------------------- daily quests
-- Every player gets 3 new quests each day (at midnight UTC): one match, one club, one of either.
-- `needs` = a facility you must own first. Kinds are reported by the server (Track.luau).
-- Free gift codes for videos and updates. Each player can use each code once.
-- "seconds" gives that many seconds of the club's income (never less than cash). lastDay (optional) = the
-- last day it works, in UTC. Never sell codes, and never put anything here that makes a match easier.
Config.Codes = {
	KICKOFF = { cash = 250, seconds = 60, tokens = 2 },
	GOLAZO = { cash = 500, seconds = 120, tokens = 1 },
	POWERS = { cash = 500, seconds = 120, tokens = 1 },
} :: { [string]: { cash: number, seconds: number, tokens: number, lastDay: string? } }
Config.Quests = {
	{ id = "goals3", kind = "goals", goal = 3, icon = "⚽", text = "Score 3 goals yourself", group = "match" },
	{ id = "goals5", kind = "goals", goal = 5, icon = "⚽", text = "Score 5 goals yourself", group = "match" },
	{ id = "wins1", kind = "wins", goal = 1, icon = "🏆", text = "Win a match", group = "match" },
	{ id = "wins2", kind = "wins", goal = 2, icon = "🏆", text = "Win 2 matches", group = "match" },
	{ id = "matches2", kind = "matches", goal = 2, icon = "🏟️", text = "Finish 2 matches", group = "match" },
	{ id = "tackles4", kind = "tackles", goal = 4, icon = "🦵", text = "Win the ball with 4 tackles", group = "match" },
	{ id = "powers5", kind = "powers", goal = 5, icon = "⚡", text = "Use your special move 5 times", group = "match" },
	{ id = "builds1", kind = "builds", goal = 1, icon = "🏗️", text = "Build or upgrade something at your club", group = "club" },
	{ id = "scouts2", kind = "scouts", goal = 2, icon = "🎟️", text = "Scout 2 footballers", group = "club" },
	{ id = "upgrades1", kind = "upgrades", goal = 1, icon = "⬆️", text = "Upgrade your boots or a special move", group = "club" },
	{ id = "shop1", kind = "shop", goal = 1, icon = "🍔", text = "Buy a snack at the Burger Stand or train in the Gym", group = "club", needs = "BurgerStand" },
	{ id = "tickets3", kind = "tickets", goal = 3, icon = "🎫", text = "Collect ticket sales 3 times", group = "club", needs = "TicketBooth" },
}
-- Quests pay coins only (plus season XP).
Config.QuestReward = { incomeSecs = 60, minCash = 60, xp = 60 } -- for each quest
Config.QuestBonus = { incomeSecs = 120, minCash = 120, xp = 60 } -- extra for claiming all three

---------------------------------------------------------------- season pass
-- Two tracks: free for everyone, and an optional paid one (Robux product "SeasonPass", one season at a time).
-- The paid track gives extra coins, 2x Cash time and paidCash x more club coins all season. It never makes
-- you stronger in a match, and it holds no Scout Tokens or footballers. XP comes from matches and quests; it starts again each season.
-- About 240 XP a day from quests alone, so 30 tiers (6000 XP) fit in one 28-day season.
Config.Season = { days = 28, xpPerTier = 200, tiers = 30, matchXp = 15, winXp = 15, paidCash = 1.25 }
export type SeasonReward = { kind: "cash" | "tokens" | "player" | "boost", amount: number?, id: string?, minCash: number? }
-- cash: amount = seconds of your income (at least minCash) · boost: amount = minutes of 2x Cash
Config.SeasonRewards = {
	[3] = { kind = "tokens", amount = 2 },
	[8] = { kind = "tokens", amount = 3 },
	[10] = { kind = "player", id = "Rare" },
	[13] = { kind = "tokens", amount = 3 },
	[16] = { kind = "tokens", amount = 4 },
	[20] = { kind = "player", id = "Epic" },
	[23] = { kind = "tokens", amount = 5 },
	[26] = { kind = "tokens", amount = 5 },
	[30] = { kind = "player", id = "Legendary" },
} :: { [number]: SeasonReward }
Config.SeasonPaidRewards = {} :: { [number]: SeasonReward }
for tier = 1, Config.Season.tiers do
	Config.SeasonPaidRewards[tier] = if tier % 5 == 0
		then { kind = "boost", amount = 15 }
		else { kind = "cash", amount = 120 + tier * 15, minCash = 100 * tier }
	if not Config.SeasonRewards[tier] then
		Config.SeasonRewards[tier] = { kind = "cash", amount = 60 + tier * 10, minCash = 50 * tier }
	end
end

-- Match sizes for team modes
---------------------------------------------------------------- football boots
-- Bought with Cash (some also need Trophies), upgraded with Cash. Speed/shot are % bonuses at
-- level 1; each upgrade level adds BootLevelSpeed / BootLevelShot more. Special boots add an
-- effect to strong shots. Boots work the same in every match.
export type BootDef = {
	id: string, name: string, icon: string, order: number,
	color: Color3, accent: Color3, material: Enum.Material,
	price: number, trophies: number, speed: number, shot: number, special: string?, desc: string,
}
Config.Boots = {
	Classic = { id = "Classic", name = "Classic Boots", icon = "👟", order = 1, color = Color3.fromRGB(245, 245, 245), accent = Color3.fromRGB(220, 40, 40), material = Enum.Material.SmoothPlastic, price = 0, trophies = 0, speed = 0, shot = 0, desc = "Your first pair. Upgrade them!" },
	Swift = { id = "Swift", name = "Swift Blues", icon = "💨", order = 2, color = Color3.fromRGB(40, 120, 230), accent = Color3.fromRGB(255, 255, 255), material = Enum.Material.SmoothPlastic, price = 400, trophies = 0, speed = 5, shot = 3, desc = "Light boots for quick runs." },
	Golden = { id = "Golden", name = "Golden Strikers", icon = "🥇", order = 3, color = Color3.fromRGB(240, 190, 40), accent = Color3.fromRGB(30, 30, 35), material = Enum.Material.Foil, price = 4000, trophies = 6, speed = 6, shot = 10, desc = "Shiny gold, powerful shots." },
	Fire = { id = "Fire", name = "Fire Boots", icon = "🔥", order = 4, color = Color3.fromRGB(230, 70, 20), accent = Color3.fromRGB(255, 210, 50), material = Enum.Material.Neon, price = 20000, trophies = 15, speed = 7, shot = 12, special = "Fire", desc = "Strong shots catch fire: harder to save." },
	Lightning = { id = "Lightning", name = "Lightning Boots", icon = "⚡", order = 5, color = Color3.fromRGB(80, 200, 255), accent = Color3.fromRGB(255, 255, 120), material = Enum.Material.Neon, price = 60000, trophies = 30, speed = 10, shot = 12, special = "Lightning", desc = "Strong shots fly like lightning." },
	Ice = { id = "Ice", name = "Ice Boots", icon = "❄️", order = 6, color = Color3.fromRGB(190, 240, 255), accent = Color3.fromRGB(60, 140, 230), material = Enum.Material.Glass, price = 150000, trophies = 50, speed = 8, shot = 15, special = "Ice", desc = "Strong shots freeze the keeper." },
} :: { [string]: BootDef }
Config.BootMaxLevel = 10
Config.BootLevelSpeed = 1 -- % per upgrade level
Config.BootLevelShot = 1.5
function Config.bootUpgradeCost(id: string, level: number): number
	local def = Config.Boots[id]
	local base = math.max(60, def.price * 0.25)
	return math.floor(base * 1.6 ^ (level - 1) / 10 + 0.5) * 10
end
function Config.bootStats(id: string, level: number): (number, number)
	local def = Config.Boots[id] or Config.Boots.Classic
	local l = math.max(level, 1) - 1
	return def.speed + l * Config.BootLevelSpeed, def.shot + l * Config.BootLevelShot
end

---------------------------------------------------------------- NPC shops on your plot
-- Prices grow with your income: price = max(base, income per second x incomeSecs).
-- Boosts last a number of matches; buying again adds more matches.
--   speed: % faster in matches · shot: % stronger shots · stamina: % less stamina used when sprinting
export type ShopItem = {
	id: string, name: string, icon: string, desc: string, base: number, incomeSecs: number,
	kind: string, -- "boost" or "wear"
	speed: number?, shot: number?, stamina: number?, matches: number?,
}
Config.Shops = {
	Gym = {
		title = "🏋️ CLUB GYM", greeting = "Coach Muscles: Train hard, play harder!",
		items = {
			{ id = "SprintTraining", name = "Sprint Training", icon = "🏃", desc = "+10% speed for 3 matches", base = 120, incomeSecs = 25, kind = "boost", speed = 10, matches = 3 },
			{ id = "PowerTraining", name = "Power Training", icon = "💪", desc = "+12% shot power for 3 matches", base = 120, incomeSecs = 25, kind = "boost", shot = 12, matches = 3 },
			{ id = "CardioTraining", name = "Cardio Training", icon = "🫀", desc = "Use 30% less stamina for 3 matches", base = 100, incomeSecs = 20, kind = "boost", stamina = 30, matches = 3 },
		},
	},
	Snacks = {
		title = "🍔 BURGER STAND", greeting = "Chef Patty: Hungry? Snacks give you energy for your next match!",
		items = {
			{ id = "Burger", name = "Big Burger", icon = "🍔", desc = "Use 40% less stamina next match", base = 30, incomeSecs = 6, kind = "boost", stamina = 40, matches = 1 },
			{ id = "HotDog", name = "Hot Dog", icon = "🌭", desc = "+6% speed next match", base = 30, incomeSecs = 6, kind = "boost", speed = 6, matches = 1 },
			{ id = "EnergyDrink", name = "Energy Drink", icon = "🥤", desc = "+8% shot power next match", base = 30, incomeSecs = 6, kind = "boost", shot = 8, matches = 1 },
			{ id = "Popcorn", name = "Popcorn", icon = "🍿", desc = "+5% shot power next match. Perfect for the stands!", base = 25, incomeSecs = 5, kind = "boost", shot = 5, matches = 1 },
		},
	},
	FanShop = {
		title = "👕 FAN SHOP", greeting = "Shopkeeper Kit: Wear your club colours with pride!",
		items = {
			{ id = "ClubKit", name = "Club Kit", icon = "👕", desc = "Wear your club's shirt and shorts everywhere", base = 250, incomeSecs = 0, kind = "wear" },
			{ id = "ClubScarf", name = "Club Scarf", icon = "🧣", desc = "A scarf in your club colours", base = 150, incomeSecs = 0, kind = "wear" },
			{ id = "ClubCap", name = "Club Cap", icon = "🧢", desc = "A cap in your club colours", base = 200, incomeSecs = 0, kind = "wear" },
		},
	},
} :: { [string]: { title: string, greeting: string, items: { ShopItem } } }
Config.TicketSales = { cooldown = 120, incomeSecs = 20, min = 20 } -- ticket seller: collect every 2 minutes

-- Club coins multiplier with 1, 2 or 3 Roblox friends on the same server. More friends than that add nothing.
Config.FriendCash = { 1.5, 1.75, 2 }
function Config.friendMult(friends: any): number
	if type(friends) ~= "number" or friends < 1 then
		return 1
	end
	return Config.FriendCash[math.min(friends, #Config.FriendCash)]
end
Config.TeamSizes = { 1, 2, 3, 4 } -- outfield players per team (each team always has a keeper too)
Config.QuickFillSeconds = 15 -- after this, CPU players fill the empty slots
Config.InviteSeconds = 20
Config.PvPRewardsPerHour = 4 -- matches vs the same player that still give rewards per hour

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

-- New-player hooks: a free Rare+ footballer on your first visit, gifts during your first minutes,
-- a daily reward that grows with your streak, and an extra-easy first match.
Config.WelcomeOdds = { Rare = 85, Epic = 14, Legendary = 1 } :: { [string]: number }
Config.EarlyGifts = {
	{ at = 120, cash = 25, tokens = 0 },
	{ at = 300, cash = 0, tokens = 2 },
	{ at = 480, cash = 60, tokens = 0 },
	{ at = 720, cash = 120, tokens = 1 },
	{ at = 1200, cash = 250, tokens = 2 },
}
Config.DailyMaxStreak = 7 -- day 7 and after give the biggest reward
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
Config.MaxWalkers = 14 -- footballers shown on the plot: starting XI + a few subs (performance)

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
	{ id = "c01", name = "Sprintinho", rarity = "Common", pos = "MID", pace = 62, shot = 40, defense = 38 },
	{ id = "c02", name = "Nutmeg Navarro", rarity = "Common", pos = "FWD", pace = 55, shot = 52, defense = 30 },
	{ id = "c03", name = "Wallace Van Brick", rarity = "Common", pos = "DEF", pace = 40, shot = 30, defense = 60 },
	{ id = "c04", name = "Glovanni Safehands", rarity = "Common", pos = "GK", pace = 35, shot = 25, defense = 62 },
	{ id = "c05", name = "Chippy Chiparelli", rarity = "Common", pos = "MID", pace = 50, shot = 55, defense = 40 },
	{ id = "c06", name = "Corneria Flagg", rarity = "Common", pos = "MID", pace = 48, shot = 50, defense = 45 },
	{ id = "c07", name = "Offsido Olivera", rarity = "Common", pos = "FWD", pace = 60, shot = 50, defense = 25 },
	{ id = "c08", name = "Lenny Longthrow", rarity = "Common", pos = "DEF", pace = 45, shot = 35, defense = 56 },
	{ id = "c09", name = "Pedro Puddleton", rarity = "Common", pos = "DEF", pace = 42, shot = 32, defense = 55 },
	{ id = "c10", name = "Bea Boinga", rarity = "Common", pos = "FWD", pace = 58, shot = 48, defense = 30 },
	{ id = "c11", name = "Mo Muddinho", rarity = "Common", pos = "MID", pace = 52, shot = 44, defense = 46 },
	{ id = "c12", name = "Lucky Lukasso", rarity = "Common", pos = "GK", pace = 38, shot = 22, defense = 58 },
	{ id = "c13", name = "Wobbly Wally", rarity = "Common", pos = "DEF", pace = 42, shot = 30, defense = 57 },
	{ id = "c14", name = "Pickles McPunt", rarity = "Common", pos = "MID", pace = 51, shot = 45, defense = 43 },
	{ id = "c15", name = "Tiny Tornado Tess", rarity = "Common", pos = "FWD", pace = 59, shot = 49, defense = 27 },
	{ id = "c16", name = "Barnaby Bootloop", rarity = "Common", pos = "GK", pace = 36, shot = 24, defense = 60 },
	-- Uncommon
	{ id = "u01", name = "Vinnie Volleyano", rarity = "Uncommon", pos = "FWD", pace = 64, shot = 66, defense = 32 },
	{ id = "u02", name = "Hank Headerberg", rarity = "Uncommon", pos = "DEF", pace = 50, shot = 45, defense = 68 },
	{ id = "u03", name = "Stella Stepovera", rarity = "Uncommon", pos = "MID", pace = 68, shot = 58, defense = 40 },
	{ id = "u04", name = "Sid Slidetackovic", rarity = "Uncommon", pos = "DEF", pace = 55, shot = 35, defense = 70 },
	{ id = "u05", name = "Felix Feintini", rarity = "Uncommon", pos = "MID", pace = 66, shot = 60, defense = 42 },
	{ id = "u06", name = "Lola Lobsworth", rarity = "Uncommon", pos = "FWD", pace = 60, shot = 68, defense = 30 },
	{ id = "u07", name = "Gus Glovemann", rarity = "Uncommon", pos = "GK", pace = 40, shot = 28, defense = 70 },
	{ id = "u08", name = "Tilly Turbozzi", rarity = "Uncommon", pos = "MID", pace = 74, shot = 52, defense = 38 },
	{ id = "u09", name = "Bertie Bootsenko", rarity = "Uncommon", pos = "DEF", pace = 46, shot = 50, defense = 66 },
	{ id = "u10", name = "Slippery Salvatore", rarity = "Uncommon", pos = "MID", pace = 70, shot = 56, defense = 39 },
	{ id = "u11", name = "Chunky Chipolata", rarity = "Uncommon", pos = "FWD", pace = 62, shot = 67, defense = 30 },
	{ id = "u12", name = "Gravity Gregorio", rarity = "Uncommon", pos = "DEF", pace = 52, shot = 40, defense = 69 },
	{ id = "u13", name = "Pancake Pippa", rarity = "Uncommon", pos = "GK", pace = 41, shot = 29, defense = 71 },
	-- Rare
	{ id = "r01", name = "Carla Cannonetti", rarity = "Rare", pos = "FWD", pace = 70, shot = 80, defense = 35 },
	{ id = "r02", name = "Tom Tikitakis", rarity = "Rare", pos = "MID", pace = 72, shot = 70, defense = 55 },
	{ id = "r03", name = "Ivan Ironovic", rarity = "Rare", pos = "DEF", pace = 60, shot = 45, defense = 82 },
	{ id = "r04", name = "Rita Rabonita", rarity = "Rare", pos = "FWD", pace = 76, shot = 75, defense = 30 },
	{ id = "r05", name = "Esteban Spiderini", rarity = "Rare", pos = "GK", pace = 45, shot = 30, defense = 84 },
	{ id = "r06", name = "Curlos Bendinho", rarity = "Rare", pos = "MID", pace = 68, shot = 78, defense = 48 },
	{ id = "r07", name = "Dizzy Dribblesky", rarity = "Rare", pos = "MID", pace = 80, shot = 66, defense = 40 },
	{ id = "r08", name = "Mongoose Montoya", rarity = "Rare", pos = "MID", pace = 74, shot = 69, defense = 52 },
	{ id = "r09", name = "Elastic Eduardo", rarity = "Rare", pos = "FWD", pace = 78, shot = 74, defense = 33 },
	{ id = "r10", name = "Boulder Billingsworth", rarity = "Rare", pos = "DEF", pace = 62, shot = 44, defense = 81 },
	-- Epic
	{ id = "e01", name = "Cometo Goalazo", rarity = "Epic", pos = "FWD", pace = 86, shot = 88, defense = 40 },
	{ id = "e02", name = "Wolfgang Wallmeister", rarity = "Epic", pos = "DEF", pace = 66, shot = 50, defense = 92 },
	{ id = "e03", name = "Maximo Maestrini", rarity = "Epic", pos = "MID", pace = 80, shot = 84, defense = 62 },
	{ id = "e04", name = "Octo Grabowski", rarity = "Epic", pos = "GK", pace = 50, shot = 35, defense = 93 },
	{ id = "e05", name = "Rosa Rocketti", rarity = "Epic", pos = "FWD", pace = 92, shot = 82, defense = 36 },
	{ id = "e06", name = "Hurricane Hattie", rarity = "Epic", pos = "MID", pace = 84, shot = 82, defense = 60 },
	{ id = "e07", name = "Zigzag Zorrito", rarity = "Epic", pos = "FWD", pace = 90, shot = 85, defense = 38 },
	-- Legendary
	{ id = "l01", name = "Thunderio Golazzo", rarity = "Legendary", pos = "FWD", pace = 94, shot = 98, defense = 45 },
	{ id = "l02", name = "Señor Bicicleta", rarity = "Legendary", pos = "MID", pace = 92, shot = 94, defense = 70 },
	{ id = "l03", name = "El Fortaleza", rarity = "Legendary", pos = "GK", pace = 60, shot = 40, defense = 99 },
	{ id = "l04", name = "Súper Samba Solano", rarity = "Legendary", pos = "MID", pace = 93, shot = 93, defense = 68 },
} :: { FootballerDef }

Config.FootballerById = {} :: { [string]: FootballerDef }
Config.FootballersByRarity = {} :: { [string]: { FootballerDef } }
for _, f in Config.Footballers do
	Config.FootballerById[f.id] = f
	Config.FootballersByRarity[f.rarity] = Config.FootballersByRarity[f.rarity] or {}
	table.insert(Config.FootballersByRarity[f.rarity], f)
end

---------------------------------------------------------------- icons
-- The game's own icons (assets/upload/icons.png, 1024 x 1024). Upload it as an image and paste
-- "rbxassetid://<id>" here. While it is "" the game shows emoji instead.
Config.Icons = { Sheet = "rbxassetid://97458241595278" }

---------------------------------------------------------------- music and sounds
-- Free Creator Store audio (0 Robux), played with Roblox's AudioPlayer objects.
-- All IDs can be swapped for any other free audio asset from the Creator Store.
Config.Audio = {
	MusicVolume = 0.35, -- club / match music (0 = off)
	CrowdVolume = 0.25, -- stadium crowd ambience during matches
	SfxVolume = 0.5, -- kicks, whistle and goal cheers
	-- played in your club (one after another, in a loop)
	ClubTracks = {
		{ id = "9040102016", name = "Bringing It Home" }, -- feelgood indie, four-on-the-floor drums
		{ id = "1839956494", name = "Flying Home" }, -- funky retro pop with brass
	},
	-- played during matches
	MatchTracks = {
		{ id = "9043657229", name = "A Champion Among Us" }, -- heroic march
		{ id = "9042752909", name = "Well Done!" }, -- rousing sports-action theme
	},
	CrowdLoopId = "9119562527", -- stadium crowd ambience (loops during matches)
	Sfx = {
		Kick = "4458219865", -- soccer ball kick
		Whistle = "91782795105331", -- game whistle (match start and end)
		Cheer = "9120974507", -- crowd surge when a goal is scored
		-- pranks from the Robux shop (Pro Sound Effects, free on the Creator Store)
		PrankFart = "9114372701",
		PrankFlash = "9126082854",
		PrankHorn = "9114075901",
		-- our own sounds (assets/upload/sounds). Upload them in the Creator Dashboard and paste the ids here;
		-- while an id is "" the sound can't be bought.
		SoundVuvuzela = "102783465831563",
		SoundTrombone = "81820932244246",
		SoundDrumRoll = "119998653167891",
		SoundSamba = "111238864003519",
		SoundSiren = "129921750380214",
		SoundBoing = "125041464661202",
	},
}

---------------------------------------------------------------- Robux shop (M5)
-- The owner creates the game passes and developer products in the Creator Dashboard and pastes
-- their IDs here. ID 0 = not set up yet: the item shows "Coming soon" and can't be bought.
-- The robux numbers are suggested prices; the owner decides the final prices.
-- Scout Tokens are never sold, and nothing here makes you stronger in a match.
Config.Robux = {
	Passes = {
		{ id = "Cash2x", name = "2x Cash", icon = "💰", robux = 299, passId = 2134780700, desc = "Earn 2x Cash from your club, matches and ticket sales. Forever." },
		{ id = "AutoCollect", name = "Auto-Collect", icon = "🧲", robux = 149, passId = 2134784835, desc = "Your Club Safe is collected automatically every 15 seconds." },
		{ id = "ExtraPowerSlot", name = "Extra Power Slot", icon = "✨", robux = 249, passId = 0, wip = true, desc = "Coming soon: equip 2 powers at the same time." },
		{ id = "VipLounge", name = "VIP Lounge", icon = "👑", robux = 199, passId = 0, wip = true, desc = "Coming soon: private VIP room and chat tag." },
		{ id = "ClubCustomizer", name = "Club Customizer+", icon = "🎨", robux = 99, passId = 0, wip = true, desc = "Coming soon: extra crest icons and patterns." },
	},
	Products = {
		{ id = "CashSmall", name = "Pocket Cash", icon = "💵", robux = 25, productId = 0, kind = "cash", seconds = 600, minCash = 250, desc = "Club Cash: 10 minutes of your income." },
		{ id = "CashMedium", name = "Bag of Cash", icon = "💰", robux = 99, productId = 0, kind = "cash", seconds = 1800, minCash = 1000, desc = "Club Cash: 30 minutes of your income." },
		{ id = "CashLarge", name = "Safe Full of Cash", icon = "🏦", robux = 299, productId = 0, kind = "cash", seconds = 5400, minCash = 4000, desc = "Club Cash: 90 minutes of your income." },
		{ id = "Boost15", name = "2x Cash Boost (15 min)", icon = "⏫", robux = 39, productId = 0, kind = "boost", minutes = 15, desc = "Earn 2x Cash from your club for 15 minutes. Stacks with the 2x Cash pass." },
		{ id = "SeasonPass", name = "Season Pass", icon = "⭐", robux = 199, productId = 3754779923, kind = "season", seconds = 1800, desc = "This season only (28 days): the paid reward track and +25% club coins. No extra power in matches." },
		-- Pranks: a sound and a small effect for everyone on the server. They never touch a match.
		{ id = "PrankFart", name = "Giant Fart", icon = "💨", robux = 10, productId = 3754780541, kind = "prank", desc = "Everyone on the server hears it... and sees it was you." },
		{ id = "PrankFlash", name = "Thunder Flash", icon = "⚡", robux = 15, productId = 3754780758, kind = "prank", desc = "A flash and a thunderclap for the whole server." },
		{ id = "PrankHorn", name = "Mega Horn", icon = "📯", robux = 10, productId = 3754780945, kind = "prank", desc = "Blast a giant horn at the whole server." },
		-- Sounds: like pranks, everyone on the server hears them and sees who played them.
		{ id = "SoundVuvuzela", name = "Vuvuzela", icon = "📯", robux = 5, productId = 3755470431, kind = "prank", desc = "The loudest horn in football, for the whole server." },
		{ id = "SoundSamba", name = "Samba Drums", icon = "🎉", robux = 10, productId = 3755470834, kind = "prank", desc = "A drum band starts playing for everyone." },
		{ id = "SoundTrombone", name = "Sad Trombone", icon = "😂", robux = 5, productId = 3755471374, kind = "prank", desc = "Womp womp womp... for when somebody misses." },
		{ id = "SoundDrumRoll", name = "Drum Roll", icon = "🎲", robux = 5, productId = 3755471522, kind = "prank", desc = "Something big is about to happen. Crash!" },
		{ id = "SoundSiren", name = "Goal Siren", icon = "⚽", robux = 10, productId = 3755471701, kind = "prank", desc = "The stadium goal horn, for the whole server." },
		{ id = "SoundBoing", name = "Boing", icon = "😂", robux = 5, productId = 3755471826, kind = "prank", desc = "A giant spring. Nobody knows why." },
		{ id = "StarterPack", name = "Starter Pack", icon = "🎁", robux = 99, productId = 3754780290, kind = "starter", seconds = 3600, minCash = 1500, minutes = 30, desc = "One-time pack: 1 hour of your income in Cash + a 30-minute 2x Cash boost." },
	},
	AutoCollectSeconds = 15,
	PrankGap = 5, -- seconds between two pranks on a server (the rest wait their turn)
}

return Config
