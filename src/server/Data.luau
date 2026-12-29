--!strict
-- Player data with ProfileStore (session locking, autosave, retries).
-- All money changes go through this module so they are server-authoritative.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(ReplicatedStorage.Shared.Kit)
local ProfileStore = require(script.Parent.Vendor.ProfileStore)

local TEMPLATE = {
	Version = 1,
	Cash = Config.StartCash,
	Safe = 0, -- earned cash waiting in the Club Safe
	Owned = { DirtPitch = true } :: { [string]: boolean },
	Trophies = 0,
	Bosses = {} :: { [string]: boolean }, -- trophy bosses beaten: their cups stand in the Trophy Room
	Wins = 0,
	Draws = 0,
	Losses = 0,
	Goals = 0,
	TotalEarned = 0,
	Powers = { FireShot = 1 } :: { [string]: number },
	Equipped = "FireShot",
	Boots = { Classic = 1 } :: { [string]: number }, -- owned boots and their level
	BootsOn = "Classic",
	ShopBoosts = {} :: { [string]: number }, -- shop item id -> matches left
	Wearables = {} :: { [string]: boolean }, -- owned fan-shop items -> currently worn
	TicketAt = 0, -- next time the ticket seller has sales to collect
	-- Club identity from the club creator. Name "" = not created yet.
	Club = { Name = "", Primary = 1, Secondary = 10, Shape = 2, Pattern = 1, Icon = 1 },
	-- Kits (uniforms) designed in the Kits window; empty = made from the club colours on first use
	Kits = {} :: { Kit.KitData },
	ActiveKit = 1,
	-- Footballers (M3)
	Tokens = Config.StartTokens,
	Squad = {} :: { { id: string, uid: number } },
	NextUid = 1,
	Starters = {} :: { [string]: boolean | number }, -- uids (as text) you picked for the starting XI (number = the spot)
	Formation = 1,
	-- New-player hooks
	WelcomePack = false, -- free footballer on the first visit
	Playtime = 0, -- seconds played (for the early gifts)
	GiftStep = 0, -- early gifts already given
	DailyDay = 0, -- os.time() // 86400 of the last daily reward
	DailyStreak = 0,
	-- Daily quests: Day = os.time() // 86400 they were given for
	Quests = { Day = 0, Bonus = false, List = {} :: { { id: string, have: number, claimed: boolean } } },
	-- Season pass: Claimed uses text keys ("t5") so it saves cleanly
	Season = { Id = 0, Xp = 0, Claimed = {} :: { [string]: boolean }, Paid = false, PaidClaimed = {} :: { [string]: boolean } },
	Pity = 0, -- scouts since the last Epic+
	ScoutCount = 0,
	MarketBought = { Rotation = 0, Ids = {} :: { [string]: boolean } },
	AcademyAt = 0, -- os.time() when the next youth player is ready (0 = not started)
	LastOnline = 0,
	Rebirths = 0, -- club resets done (each one adds income for good)
	PurchaseIds = {} :: { [string]: boolean }, -- ProcessReceipt idempotency (M5)
	Passes = {} :: { [string]: boolean }, -- owned Robux passes (checked with Roblox on every join)
	CashBoostUntil = 0, -- os.time() when the 2x Cash boost from the Robux shop ends
	Codes = {} :: { [string]: boolean }, -- gift codes already used
	StarterPack = false, -- one-time Starter Pack already claimed
}

export type PlayerData = typeof(TEMPLATE)

local Store = ProfileStore.New("FootballPowers_Player_v1", TEMPLATE)

local Data = {}

local profiles: { [Player]: any } = {}
-- Minimal signal. (A BindableEvent would deep-copy the data table, so listeners
-- would edit a copy instead of the live profile data.)
type Listener = (Player, PlayerData) -> ()
local function signal()
	local listeners: { Listener } = {}
	return {
		Connect = function(_self: any, fn: Listener)
			table.insert(listeners, fn)
		end,
		Fire = function(player: Player, d: PlayerData)
			for _, fn in listeners do
				task.spawn(fn, player, d)
			end
		end,
	}
end
local loadedSignal = signal()
local releasingSignal = signal()

-- Fires (player, data) once the profile is ready. `data` is the live table.
Data.Loaded = loadedSignal
-- Fires (player, data) right before the profile session ends.
Data.Releasing = releasingSignal

function Data.get(player: Player): PlayerData?
	local profile = profiles[player]
	return profile and profile.Data or nil
end

function Data.isLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

-- Mirror the values the client needs as attributes (cheap, automatic replication).
function Data.sync(player: Player)
	local d = Data.get(player)
	if not d then
		return
	end
	player:SetAttribute("Cash", d.Cash)
	player:SetAttribute("Safe", d.Safe)
	player:SetAttribute("Trophies", d.Trophies)
	player:SetAttribute("Tokens", d.Tokens)
	player:SetAttribute("Equipped", d.Equipped)
	player:SetAttribute("PowerLevels", HttpService:JSONEncode(d.Powers))
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local cash = ls:FindFirstChild("Cash") :: NumberValue?
		local tro = ls:FindFirstChild("Trophies") :: IntValue?
		if cash then
			cash.Value = math.floor(d.Cash)
		end
		if tro then
			tro.Value = d.Trophies
		end
	end
end

function Data.addCash(player: Player, amount: number)
	local d = Data.get(player)
	if not d or amount ~= amount then
		return
	end
	d.Cash = math.max(0, d.Cash + amount)
	if amount > 0 then
		d.TotalEarned += amount
	end
	Data.sync(player)
end

-- Returns true and deducts if the player can afford it.
function Data.spend(player: Player, amount: number): boolean
	local d = Data.get(player)
	if not d or amount < 0 or d.Cash < amount then
		return false
	end
	d.Cash -= amount
	Data.sync(player)
	return true
end

function Data.addSafe(player: Player, amount: number)
	local d = Data.get(player)
	if not d then
		return
	end
	d.Safe += amount
	player:SetAttribute("Safe", d.Safe)
end

function Data.collectSafe(player: Player): number
	local d = Data.get(player)
	if not d or d.Safe < 1 then
		return 0
	end
	local amount = math.floor(d.Safe)
	d.Safe -= amount
	Data.addCash(player, amount)
	return amount
end

function Data.save(player: Player)
	local profile = profiles[player]
	if profile and profile:IsActive() then
		profile:Save()
	end
end

local function makeLeaderstats(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local cash = Instance.new("NumberValue")
	cash.Name = "Cash"
	cash.Parent = ls
	local tro = Instance.new("IntValue")
	tro.Name = "Trophies"
	tro.Parent = ls
	ls.Parent = player
end

local function onPlayerAdded(player: Player)
	local profile = Store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		player:Kick("We couldn't load your club data. Please rejoin in a moment.")
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		player:Kick("Your club was opened on another server. Please rejoin.")
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	makeLeaderstats(player)
	Data.sync(player)
	loadedSignal.Fire(player, profile.Data)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile then
		releasingSignal.Fire(player, profile.Data)
		profile.Data.LastOnline = os.time()
		profile:EndSession()
		profiles[player] = nil
	end
end

function Data.init()
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	-- Keep LastOnline fresh, also if a server crashes. (Clubs earn nothing while the player is away.)
	task.spawn(function()
		while true do
			task.wait(60)
			local now = os.time()
			for _, profile in profiles do
				profile.Data.LastOnline = now
			end
		end
	end)
end

return Data
