--!strict
-- Sorts Quick Match groups (1 player, or 2 mates who teamed up) into two teams. Mates always stay
-- together. Pure function, no Roblox services.

local Teams = {}

-- sizes[i] = players in waiting group i, longest wait first. Returns a side for each group
-- (1, 2 or 0 = keeps waiting), and the players on each side. The longest-waiting group always plays;
-- after that it picks two sides over one, then the most players, then the most even teams.
function Teams.split(sizes: { number }, teamSize: number): ({ number }, number, number)
	local n = math.min(#sizes, 8)
	local best: { number } = {}
	local bestA, bestB, bestScore = 0, 0, -1
	local side: { number } = {}
	local function try(i: number, a: number, b: number)
		if i > n then
			local both = if a > 0 and b > 0 then 1000 else 0
			local score = both + (a + b) * 10 - math.abs(a - b)
			if score > bestScore then
				bestScore, bestA, bestB = score, a, b
				for k = 1, n do
					best[k] = side[k]
				end
			end
			return
		end
		local s = sizes[i]
		if a + s <= teamSize then
			side[i] = 1
			try(i + 1, a + s, b)
		end
		if i > 1 then
			if b + s <= teamSize then
				side[i] = 2
				try(i + 1, a, b + s)
			end
			side[i] = 0
			try(i + 1, a, b)
		end
	end
	if n > 0 and sizes[1] <= teamSize then
		try(1, 0, 0)
	end
	for k = 1, #sizes do
		best[k] = best[k] or 0
	end
	return best, bestA, bestB
end

return Teams
