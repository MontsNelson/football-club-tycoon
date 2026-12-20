--!strict
-- Token bucket per (player, key). Returns false when a client spams a remote.

local Players = game:GetService("Players")

local RateLimit = {}

local buckets: { [Player]: { [string]: { tokens: number, t: number } } } = {}

function RateLimit.allow(player: Player, key: string, perSecond: number, burst: number?): boolean
	local cap = burst or perSecond
	local pb = buckets[player]
	if not pb then
		pb = {}
		buckets[player] = pb
	end
	local now = os.clock()
	local b = pb[key]
	if not b then
		b = { tokens = cap, t = now }
		pb[key] = b
	end
	b.tokens = math.min(cap, b.tokens + (now - b.t) * perSecond)
	b.t = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

Players.PlayerRemoving:Connect(function(p)
	buckets[p] = nil
end)

return RateLimit
