--!strict
-- New-player hooks: welcome pack, early gifts while you play, daily login reward.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(script.Parent.Data)
local Plots = require(script.Parent.Plots)
local Squad = require(script.Parent.Squad)

local NotifyR = Net.event("Notify")
local FxR = Net.event("Fx")

local Rewards = {}

local function nextGift(d: Data.PlayerData)
	return Config.EarlyGifts[d.GiftStep + 1]
end

local function showNextGift(player: Player, d: Data.PlayerData)
	local g = nextGift(d)
	player:SetAttribute("GiftIn", if g then math.max(0, g.at - d.Playtime) else nil)
end

local function giftText(cash: number, tokens: number): string
	local parts = {}
	if cash > 0 then
		table.insert(parts, `+{Format.cash(cash)}`)
	end
	if tokens > 0 then
		table.insert(parts, `+{tokens} 🎟️ Scout Tokens`)
	end
	return table.concat(parts, " and ")
end

local function daily(player: Player, d: Data.PlayerData)
	local today = os.time() // 86400
	if d.DailyDay == today then
		return
	end
	d.DailyStreak = if d.DailyDay == today - 1 then d.DailyStreak + 1 else 1
	d.DailyDay = today
	local day = math.min(d.DailyStreak, Config.DailyMaxStreak)
	local cash = math.max(50 * day, Plots.incomePerSecond(player) * 30 * day)
	local tokens = 1 + day // 2
	Data.addCash(player, cash)
	d.Tokens += tokens
	Data.sync(player)
	NotifyR:FireClient(player, { text = `📅 DAY {d.DailyStreak} REWARD!\n{giftText(cash, tokens)}\nCome back tomorrow for more.`, kind = "popup" })
	FxR:FireClient(player, { kind = "Confetti" })
end

function Rewards.init()
	Data.Loaded:Connect(function(player: Player, d: Data.PlayerData)
		task.wait(4)
		if not player.Parent then
			return
		end
		if not d.WelcomePack then
			-- wait until the club creator is closed (the client tells us by setting nothing; we just
			-- give it after a short delay and the squad screen shows it when the creator is gone)
			d.WelcomePack = true
			local rarity = Squad.weightedPick(Random.new(), Config.WelcomeOdds, { "Rare", "Epic", "Legendary" })
			local def = Squad.give(player, rarity)
			if def then
				NotifyR:FireClient(player, { text = `🎁 WELCOME PACK!\n{def.name} ({def.rarity}) joined your club!\nNow press ⚽ PLAY for your first match.`, kind = "popup" })
				FxR:FireClient(player, { kind = "Confetti" })
			end
		else
			daily(player, d)
		end
		if d.DailyDay == 0 then
			d.DailyDay = os.time() // 86400 -- first day counts as visited; the daily reward starts tomorrow
			d.DailyStreak = 1
		end
		showNextGift(player, d)
	end)

	-- early gifts: count play time, give the next gift when it's due
	task.spawn(function()
		while true do
			task.wait(5)
			for _, player in Players:GetPlayers() do
				local d = Data.get(player)
				if d then
					d.Playtime += 5
					local g = nextGift(d)
					if g and d.Playtime >= g.at then
						d.GiftStep += 1
						if g.cash > 0 then
							Data.addCash(player, g.cash)
						end
						d.Tokens += g.tokens
						Data.sync(player)
						NotifyR:FireClient(player, { text = `🎁 Gift! {giftText(g.cash, g.tokens)}`, kind = "buy" })
						FxR:FireClient(player, { kind = "Confetti" })
					end
					showNextGift(player, d)
				end
			end
		end
	end)
end

return Rewards
