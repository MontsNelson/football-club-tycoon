--!strict
-- Single place that defines every remote. The server creates them, clients wait for them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = {
	"Notify", -- server -> client: { text, kind? }
	"Boots", -- client -> server: { action, id }
	"BootsState", -- server -> client: owned boots
	"Shop", -- client -> server: { action, shop, id }
	"ShopOpen", -- server -> client: shop window contents
	"MatchState", -- server -> client: scoreboard / phase
	"Fx", -- server -> client: { kind, ... } visual effects
	"Kick", -- client -> server: (velocity, ballPos)
	"Claim", -- client -> server: ()
	"Tackle", -- client -> server: ()
	"Dribble", -- client -> server: ()
	"Power", -- client -> server: (velocity?, ballPos?) uses the equipped power
	"OpenClub", -- server -> client: { name, primary, secondary, first }
	"SetClub", -- client -> server: { name?, primary, secondary, random? }
	"Squad", -- client -> server: { action = "state" | "scout" | "buy" | "sell", id?, uid? }
	"SquadState", -- server -> client: tokens, squad, market, academy, reveal?
	"Powers", -- client -> server: { action = "unlock" | "upgrade" | "equip", id }
	"Lobby", -- client -> server: { action = "cpu" | "quick" | "cancel" | "challenge" | "team" | "leaveTeam" | "respond", size?, userId?, accept? }
	"LobbyState", -- server -> client: { queued?, size?, since?, invite? }
	"Kits", -- client -> server: { action = "state" | "add" | "save", slot?, kit?, wear? }
	"KitsState", -- server -> client: { kits, active, crest }
	"Quests", -- client -> server: { action = "state" | "quest" | "tier" | "paidTier", n? }
	"QuestsState", -- server -> client: { quests, resetIn, bonus, season }
	"Code", -- client -> server: (text) use a gift code
	"Rebirth", -- client -> server: () start the club again for more income
	"RobuxShop", -- client -> server: { action = "state" | "buyPass" | "buyProduct", id? }
	"RobuxState", -- server -> client: { passes, products }
}

local Net = {}

local folder: Folder
if RunService:IsServer() then
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing then
		folder = existing :: Folder
	else
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in EVENTS do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Net.event(name: string): RemoteEvent
	assert(table.find(EVENTS, name), "Unknown remote " .. name)
	return folder:WaitForChild(name) :: RemoteEvent
end

-- Type helpers for validating client input on the server.
function Net.isVector3(v: any): boolean
	if typeof(v) ~= "Vector3" then
		return false
	end
	local x, y, z = v.X, v.Y, v.Z
	return x == x and y == y and z == z and math.abs(x) < 1e5 and math.abs(y) < 1e5 and math.abs(z) < 1e5
end

return Net
