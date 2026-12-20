--!strict
-- Player data with ProfileStore (session locking, autosave, retries).
-- All money changes go through this module so they are server-authoritative.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ProfileStore = require(script.Parent.Vendor.ProfileStore)

local TEMPLATE = {
	Version = 1,
	Cash = Config.StartCash,
	Safe = 0, -- earned cash waiting in the Club Safe
	Owned = { DirtPitch = true } :: { [string]: boolean },
	Trophies = 0,
	Wins = 0,
	Draws = 0,
	Losses = 0,
	Goals = 0,
	TotalEarned = 0,
	Powers = { FireShot = 1 } :: { [string]: number },
	Equipped = "FireShot",
	LastOnline = 0,
	PurchaseIds = {} :: { [string]: boolean }, -- ProcessReceipt idempotency (M5)
}

export type PlayerData = typeof(TEMPLATE)

local Store = ProfileStore.New("FootballPowers_Player_v1", TEMPLATE)

local Data = {}

local profiles: { [Player]: any } = {}
local loadedEvent = Instance.new("BindableEvent")
local releasingEvent = Instance.new("BindableEvent")

-- Fires (player, data) once the profile is ready.
Data.Loaded = loadedEvent.Event
-- Fires (player, data) right before the profile session ends.
Data.Releasing = releasingEvent.Event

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
	loadedEvent:Fire(player, profile.Data)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile then
		releasingEvent:Fire(player, profile.Data)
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
	-- Keep LastOnline fresh so a server crash still gives fair offline earnings.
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
