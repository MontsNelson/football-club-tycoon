--!strict
-- Unlock, upgrade and equip football powers. Everything costs in-game Cash (and some
-- Trophies to unlock), so every power can be earned by playing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(script.Parent.Data)
local Track = require(script.Parent.Track)
local RateLimit = require(script.Parent.RateLimit)

local Notify = Net.event("Notify")

local Powers = {}
Powers.onChanged = nil :: ((player: Player) -> ())? -- set by PowerStands

-- action: "unlock" | "upgrade" | "equip". Used by the Powers window and by the stands at your club.
function Powers.act(player: Player, action: string, id: string)
	local d = Data.get(player)
	if not d then
		return
	end
	local def = Config.Powers[id]
	if not def then
		return
	end
	if player:GetAttribute("InMatch") then
		Notify:FireClient(player, { text = "Change powers after the match.", kind = "error" })
		return
	end
	local level = d.Powers[id]
	if action == "unlock" then
		if level then
			return
		end
		if d.Trophies < def.unlockTrophies then
			Notify:FireClient(player, { text = `You need {def.unlockTrophies} 🏆 trophies to unlock {def.name}. Win matches!`, kind = "error" })
			return
		end
		if not Data.spend(player, def.unlockCash) then
			Notify:FireClient(player, { text = `You need {Format.cash(def.unlockCash)} to unlock {def.name}.`, kind = "error" })
			return
		end
		d.Powers[id] = 1
		d.Equipped = id
		Notify:FireClient(player, { text = `{def.icon} Unlocked {def.name}! It's equipped — press F in a match.`, kind = "buy" })
	elseif action == "upgrade" then
		if not level or level >= def.maxLevel then
			return
		end
		local cost = Config.powerUpgradeCost(id, level)
		if not Data.spend(player, cost) then
			Notify:FireClient(player, { text = `You need {Format.cash(cost)} to upgrade {def.name}.`, kind = "error" })
			return
		end
		d.Powers[id] = level + 1
		Track.add(player, "upgrades")
		Notify:FireClient(player, { text = `{def.icon} {def.name} is now level {level + 1}!`, kind = "buy" })
	elseif action == "equip" then
		if not level then
			return
		end
		d.Equipped = id
		Notify:FireClient(player, { text = `{def.icon} {def.name} equipped.`, kind = "info" })
	else
		return
	end
	Data.sync(player)
	if Powers.onChanged then
		Powers.onChanged(player)
	end
end

local function onRequest(player: Player, msg: any)
	if type(msg) ~= "table" or not RateLimit.allow(player, "Powers", 4, 6) then
		return
	end
	if type(msg.action) == "string" and type(msg.id) == "string" then
		Powers.act(player, msg.action, msg.id)
	end
end

function Powers.init()
	Net.event("Powers").OnServerEvent:Connect(onRequest)
end

return Powers
