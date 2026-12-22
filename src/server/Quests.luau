--!strict
-- Daily quests (3 new ones each day) and the season pass (a free track and a paid one).
-- The server counts progress and gives rewards; the client only shows them and asks to claim.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Progress = require(ReplicatedStorage.Shared.Progress)
local Data = require(script.Parent.Data)
local Plots = require(script.Parent.Plots)
local RateLimit = require(script.Parent.RateLimit)
local Robux = require(script.Parent.Robux)
local Squad = require(script.Parent.Squad)
local Track = require(script.Parent.Track)

local NotifyR = Net.event("Notify")
local FxR = Net.event("Fx")
local QuestsR = Net.event("Quests")
local StateR = Net.event("QuestsState")

local S = Config.Season

local QuestById: { [string]: any } = {}
for _, q in Config.Quests do
	QuestById[q.id] = q
end

local Quests = {}
local ready: { [Player]: boolean } = {} -- set once the plot is loaded, so quests fit the club

---------------------------------------------------------------- which quests make sense today
local function canDo(player: Player, d: Data.PlayerData, q: any): boolean
	if q.needs and not d.Owned[q.needs] then
		return false
	end
	local reach = d.Cash + d.Safe + Plots.incomePerSecond(player) * 1200 -- about 20 minutes of saving
	if q.kind == "builds" then
		for _, pad in Config.Pads do
			if not d.Owned[pad.id] and (pad.requires == nil or d.Owned[pad.requires]) and pad.price <= reach then
				return true
			end
		end
		return false
	elseif q.kind == "upgrades" then
		for id, level in d.Boots do
			if Config.Boots[id] and level < Config.BootMaxLevel and Config.bootUpgradeCost(id, level) <= reach then
				return true
			end
		end
		for id, level in d.Powers do
			if Config.Powers[id] and level < Config.Powers[id].maxLevel and Config.powerUpgradeCost(id, level) <= reach then
				return true
			end
		end
		return false
	elseif q.kind == "scouts" then
		return #d.Squad + q.goal <= Plots.squadSlots(player)
	end
	return true
end

local function questCash(player: Player): number
	local r = Config.QuestReward
	return math.floor(math.max(r.minCash, Plots.incomePerSecond(player) * r.incomeSecs))
end

local function bonusCash(player: Player): number
	local r = Config.QuestBonus
	return math.floor(math.max(r.minCash, Plots.incomePerSecond(player) * r.incomeSecs))
end

local function seasonCash(player: Player, reward: Config.SeasonReward): number
	return math.floor(math.max(reward.minCash or 0, Plots.incomePerSecond(player) * (reward.amount or 0)))
end

local function tierOf(d: Data.PlayerData): number
	return Progress.tier(d.Season.Xp, S.xpPerTier, S.tiers)
end

---------------------------------------------------------------- season rewards
-- Gives one tier's reward. Returns what it was, or nil if there is no room for the footballer.
local function giveTier(player: Player, d: Data.PlayerData, tier: number, paid: boolean): string?
	local reward = if paid then Config.SeasonPaidRewards[tier] else Config.SeasonRewards[tier]
	local text: string
	if reward.kind == "player" then
		if not Squad.hasRoom(player, d) then
			return nil
		end
		local def = Squad.give(player, reward.id :: string)
		if not def then
			return nil
		end
		text = `{def.name} ({def.rarity})`
	elseif reward.kind == "tokens" then
		d.Tokens += reward.amount or 0
		text = `+{reward.amount} 🎟️ Scout Tokens`
	elseif reward.kind == "boost" then
		d.CashBoostUntil = math.max(d.CashBoostUntil, os.time()) + (reward.amount or 0) * 60
		text = `2x Cash for {reward.amount} minutes`
	else
		local cash = seasonCash(player, reward)
		Data.addCash(player, cash)
		text = `+{Format.cash(cash)}`
	end
	local claimed = if paid then d.Season.PaidClaimed else d.Season.Claimed
	claimed["t" .. tier] = true
	return text
end

---------------------------------------------------------------- new day / new season
-- Returns true when something changed.
local function refresh(player: Player, d: Data.PlayerData): boolean
	local changed = false
	local season = Progress.season(os.time(), S.days)
	if d.Season.Id ~= season then
		if d.Season.Id ~= 0 then
			-- hand over anything reached but not claimed before the season starts again
			local got = 0
			for tier = 1, tierOf(d) do
				if not d.Season.Claimed["t" .. tier] and giveTier(player, d, tier, false) then
					got += 1
				end
				if d.Season.Paid and not d.Season.PaidClaimed["t" .. tier] and giveTier(player, d, tier, true) then
					got += 1
				end
			end
			local extra = if got > 0 then `\n{got} unclaimed rewards from last season are yours.` else ""
			NotifyR:FireClient(player, { text = `⭐ NEW SEASON!\nThe season pass starts again.{extra}`, kind = "popup" })
		end
		d.Season.Id = season
		d.Season.Xp = 0
		d.Season.Claimed = {}
		d.Season.Paid = false
		d.Season.PaidClaimed = {}
		changed = true
	end
	local today = os.time() // 86400
	if d.Quests.Day ~= today then
		local rng = Random.new()
		local ids = Progress.pickQuests(Config.Quests :: any, function(n)
			return rng:NextInteger(1, n)
		end, function(q)
			return canDo(player, d, q)
		end)
		d.Quests.Day = today
		d.Quests.Bonus = false
		d.Quests.List = {}
		for _, id in ids do
			table.insert(d.Quests.List, { id = id, have = 0, claimed = false })
		end
		changed = true
	end
	if changed then
		Data.sync(player)
	end
	return changed
end

local function sendState(player: Player, d: Data.PlayerData)
	local quests = {}
	for i, e in d.Quests.List do
		local q = QuestById[e.id]
		if q then
			table.insert(quests, { n = i, icon = q.icon, text = q.text, goal = q.goal, have = math.min(e.have, q.goal), claimed = e.claimed })
		end
	end
	local _, left = Progress.season(os.time(), S.days)
	local function rewardText(r: Config.SeasonReward): string
		if r.kind == "tokens" then
			return `🎟️ {r.amount} Scout Tokens`
		elseif r.kind == "player" then
			return `🌟 {r.id} footballer`
		elseif r.kind == "boost" then
			return `⏫ {r.amount} min 2x Cash`
		end
		return `💵 {Format.cash(seasonCash(player, r))}`
	end
	local tiers = {}
	for tier = 1, S.tiers do
		tiers[tier] = {
			text = rewardText(Config.SeasonRewards[tier]),
			claimed = d.Season.Claimed["t" .. tier] == true,
			paidText = rewardText(Config.SeasonPaidRewards[tier]),
			paidClaimed = d.Season.PaidClaimed["t" .. tier] == true,
		}
	end
	StateR:FireClient(player, {
		quests = quests,
		resetIn = 86400 - os.time() % 86400,
		bonus = d.Quests.Bonus,
		questCash = questCash(player),
		bonusCash = bonusCash(player),
		season = { xp = d.Season.Xp, tier = tierOf(d), left = left, tiers = tiers, paid = d.Season.Paid },
	})
end

---------------------------------------------------------------- progress
local function addXp(player: Player, d: Data.PlayerData, xp: number)
	local before = tierOf(d)
	d.Season.Xp += xp
	local after = tierOf(d)
	if after > before then
		NotifyR:FireClient(player, { text = `⭐ Season tier {after} reached! Open 📋 Quests to claim it.`, kind = "buy" })
	end
end

local function onTrack(player: Player, kind: string, amount: number)
	local d = Data.get(player)
	if not d or not ready[player] then
		return
	end
	refresh(player, d)
	local changed = false
	if kind == "matches" then
		addXp(player, d, S.matchXp)
		changed = true
	elseif kind == "wins" then
		addXp(player, d, S.winXp)
		changed = true
	end
	for _, e in d.Quests.List do
		local q = QuestById[e.id]
		if q and q.kind == kind and e.have < q.goal then
			e.have = math.min(q.goal, e.have + amount)
			changed = true
			if e.have >= q.goal then
				NotifyR:FireClient(player, { text = `✅ Quest done: {q.text}! Open 📋 Quests to claim it.`, kind = "buy" })
			end
		end
	end
	if changed then
		sendState(player, d)
	end
end

---------------------------------------------------------------- claiming
local function claimQuest(player: Player, d: Data.PlayerData, n: number)
	local e = d.Quests.List[n]
	local q = e and QuestById[e.id]
	if not e or not q or e.claimed or e.have < q.goal then
		return
	end
	e.claimed = true
	local cash = questCash(player)
	addXp(player, d, Config.QuestReward.xp)
	local all = true
	for _, other in d.Quests.List do
		all = all and other.claimed
	end
	if all and not d.Quests.Bonus then
		d.Quests.Bonus = true
		cash += bonusCash(player)
		addXp(player, d, Config.QuestBonus.xp)
		NotifyR:FireClient(player, { text = `🎉 ALL QUESTS DONE!\n+{Format.cash(cash)} with the bonus!\nNew quests tomorrow.`, kind = "popup" })
	else
		NotifyR:FireClient(player, { text = `{q.icon} +{Format.cash(cash)} and +{Config.QuestReward.xp} season XP!`, kind = "cash" })
	end
	Data.addCash(player, cash)
	FxR:FireClient(player, { kind = "Confetti" })
end

local function claimTier(player: Player, d: Data.PlayerData, tier: number, paid: boolean)
	if tier > tierOf(d) or (paid and not d.Season.Paid) then
		return
	end
	if (if paid then d.Season.PaidClaimed else d.Season.Claimed)["t" .. tier] then
		return
	end
	local text = giveTier(player, d, tier, paid)
	if not text then
		NotifyR:FireClient(player, { text = "Squad full! Sell a footballer first, then claim this one.", kind = "error" })
		return
	end
	NotifyR:FireClient(player, { text = `⭐ Tier {tier}: {text}!`, kind = "buy" })
	FxR:FireClient(player, { kind = "Confetti" })
end

local function onRequest(player: Player, msg: any)
	if type(msg) ~= "table" or not RateLimit.allow(player, "Quests", 5, 8) then
		return
	end
	local d = Data.get(player)
	if not d or not ready[player] then
		return
	end
	local newDay = refresh(player, d)
	local n = msg.n
	-- a claim sent just as the day or season changed was for the old list, so it is dropped
	if not newDay and type(n) == "number" and n == math.floor(n) and n >= 1 and n <= S.tiers then
		if msg.action == "quest" then
			claimQuest(player, d, n)
		elseif msg.action == "tier" then
			claimTier(player, d, n, false)
		elseif msg.action == "paidTier" then
			claimTier(player, d, n, true)
		end
		Data.sync(player)
	end
	sendState(player, d)
end

function Quests.init()
	Track.listen(onTrack)
	QuestsR.OnServerEvent:Connect(onRequest)
	Robux.onSeasonPass = function(player: Player): boolean
		local d = Data.get(player) :: Data.PlayerData
		refresh(player, d) -- so it counts for the season that is running now
		if d.Season.Paid then
			return false
		end
		d.Season.Paid = true
		NotifyR:FireClient(player, { text = "⭐ SEASON PASS ACTIVE!\n+25% club coins and the paid rewards are yours this season. Open 📋 Quests to claim.", kind = "popup" })
		sendState(player, d)
		return true
	end
	Data.Loaded:Connect(function(player: Player, d: Data.PlayerData)
		local t0 = os.clock()
		while not Plots.slotOf(player) and player.Parent and os.clock() - t0 < 10 do
			task.wait(0.2)
		end
		if not player.Parent or Data.get(player) ~= d then
			return
		end
		ready[player] = true
		refresh(player, d)
		sendState(player, d)
	end)
	Players.PlayerRemoving:Connect(function(player)
		ready[player] = nil
	end)
	-- new quests at midnight for players who are already in the game
	task.spawn(function()
		while true do
			task.wait(20)
			for player in ready do
				local d = Data.get(player)
				if d and refresh(player, d) then
					NotifyR:FireClient(player, { text = "📋 New daily quests are here!", kind = "info" })
					sendState(player, d)
				end
			end
		end
	end)
end

return Quests
