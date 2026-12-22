--!strict
-- Rules for daily quests and the season pass. Pure functions, no Roblox services.

local Progress = {}

export type QuestDef = { id: string, kind: string, goal: number, icon: string, text: string, group: string, needs: string? }

-- Three quests for the day: one from the "match" group, one from "club", one from either.
-- `roll(n)` returns a whole number from 1 to n. `ok(def)` says if this player can do that quest today.
function Progress.pickQuests(pool: { QuestDef }, roll: (number) -> number, ok: (QuestDef) -> boolean): { string }
	local picked: { string } = {}
	local usedKind: { [string]: boolean } = {}
	for _, group in { "match", "club", "any" } do
		local options: { QuestDef } = {}
		for _, q in pool do
			if (group == "any" or q.group == group) and not usedKind[q.kind] and ok(q) then
				table.insert(options, q)
			end
		end
		if #options == 0 then
			-- nothing left in this group: take any other quest
			for _, q in pool do
				if not usedKind[q.kind] and ok(q) then
					table.insert(options, q)
				end
			end
		end
		if #options > 0 then
			local q = options[roll(#options)]
			usedKind[q.kind] = true
			table.insert(picked, q.id)
		end
	end
	return picked
end

-- Season number and the seconds left in it, from the time in seconds.
function Progress.season(now: number, days: number): (number, number)
	local length = days * 86400
	local id = math.floor(now / length)
	return id, (id + 1) * length - now
end

-- Tier reached with this much season XP (0 = none yet).
function Progress.tier(xp: number, perTier: number, maxTier: number): number
	return math.min(maxTier, math.floor(xp / perTier))
end

return Progress
