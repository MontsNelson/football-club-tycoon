--!strict
-- Starting XI and formations. The players you mark as starters come first; empty places are
-- filled with your best other footballers, each in the position they play. Used by the squad screen, the plot and matches.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Lineup = {}

Lineup.Size = 11

-- Spots on the plot's training pitch: x across (-20..20), depth 0 = own goal .. 1 = other goal.
-- Order: GK, defenders, midfielders, forwards.
Lineup.Formations = {
	{ name = "4-4-2", spots = {
		{ 0, 0.03, "GK" },
		{ -15, 0.2, "DEF" }, { -5, 0.17, "DEF" }, { 5, 0.17, "DEF" }, { 15, 0.2, "DEF" },
		{ -15, 0.46, "MID" }, { -5, 0.42, "MID" }, { 5, 0.42, "MID" }, { 15, 0.46, "MID" },
		{ -6, 0.7, "FWD" }, { 6, 0.7, "FWD" },
	} },
	{ name = "4-3-3", spots = {
		{ 0, 0.03, "GK" },
		{ -15, 0.2, "DEF" }, { -5, 0.17, "DEF" }, { 5, 0.17, "DEF" }, { 15, 0.2, "DEF" },
		{ -10, 0.43, "MID" }, { 0, 0.4, "MID" }, { 10, 0.43, "MID" },
		{ -14, 0.68, "FWD" }, { 0, 0.72, "FWD" }, { 14, 0.68, "FWD" },
	} },
	{ name = "3-5-2", spots = {
		{ 0, 0.03, "GK" },
		{ -10, 0.2, "DEF" }, { 0, 0.17, "DEF" }, { 10, 0.2, "DEF" },
		{ -17, 0.46, "MID" }, { -8, 0.42, "MID" }, { 0, 0.38, "MID" }, { 8, 0.42, "MID" }, { 17, 0.46, "MID" },
		{ -6, 0.7, "FWD" }, { 6, 0.7, "FWD" },
	} },
}

local RANK: { [string]: number } = {}
for i, r in Config.Rarities do
	RANK[r] = i
end

local function score(id: string): number
	local def = Config.FootballerById[id]
	return if def then RANK[def.rarity] * 1000 + def.pace + def.shot + def.defense else 0
end

export type Entry = { id: string, uid: number }

-- Returns (starters in spot order, bench, spot index of each starter). `marked` holds the uids (as strings) you
-- picked: true = somewhere in the team, a number = on that spot.
function Lineup.split(squad: { Entry }, marked: { [string]: boolean | number }?, formation: number?): ({ Entry }, { Entry }, { number })
	local list = table.clone(squad)
	table.sort(list, function(a, b)
		return score(a.id) > score(b.id)
	end)
	local f = Lineup.Formations[formation or 1] or Lineup.Formations[1]
	local placed: { [number]: Entry } = {}
	local used: { [Entry]: boolean } = {}
	local function mark(e: Entry): (boolean | number)?
		return if marked then marked[tostring(e.uid)] else nil
	end
	-- 1. the ones you put on a spot yourself
	for _, e in list do
		local spot = mark(e)
		if type(spot) == "number" and f.spots[spot] and not placed[spot] then
			placed[spot] = e
			used[e] = true
		end
	end
	-- 2. the rest of the ones you picked, 3. everybody else: first where they play best, then wherever is left
	for _, picked in { true, false } do
		for _, own in { true, false } do
			for si, spot in f.spots do
				if placed[si] then
					continue
				end
				for _, e in list do
					local def = Config.FootballerById[e.id]
					if not used[e] and (mark(e) ~= nil) == picked and (not own or (def and def.pos == spot[3])) then
						placed[si] = e
						used[e] = true
						break
					end
				end
			end
		end
	end
	local bench = {}
	for _, e in list do
		if not used[e] then
			table.insert(bench, e)
		end
	end
	local ordered, spotIdx = {}, {}
	for si = 1, #f.spots do
		if placed[si] then
			table.insert(ordered, placed[si])
			table.insert(spotIdx, si)
		end
	end
	return ordered, bench, spotIdx
end

return Lineup
