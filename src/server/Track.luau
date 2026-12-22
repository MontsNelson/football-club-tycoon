--!strict
-- Tells anyone interested (daily quests, season pass) that a player did something.
-- Its own tiny module so Match, Plots, Squad... don't have to know about quests.

local Track = {}

type Listener = (player: Player, kind: string, amount: number) -> ()
local listeners: { Listener } = {}

function Track.listen(fn: Listener)
	table.insert(listeners, fn)
end

-- kinds: goals, tackles, powers, matches, wins, builds, scouts, upgrades, shop, tickets
function Track.add(player: Player, kind: string, amount: number?)
	for _, fn in listeners do
		task.spawn(fn, player, kind, amount or 1)
	end
end

return Track
