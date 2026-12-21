--!strict
-- Club kits: up to 3 designs per player (Home / Away / Third), edited in the Kits window.
-- The active kit is worn in matches, and around the club when the Fan Shop "Club Kit" is worn.
-- Names printed on shirts are filtered with TextService.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Kit = require(ReplicatedStorage.Shared.Kit)
local Crest = require(ReplicatedStorage.Shared.Crest)
local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(script.Parent.Data)
local RateLimit = require(script.Parent.RateLimit)

local KitsR = Net.event("Kits")
local KitsState = Net.event("KitsState")
local Notify = Net.event("Notify")

local Kits = {}

-- Set by init: re-dress the player after their active kit changed.
Kits.onChanged = nil :: ((player: Player) -> ())?

function Kits.ensure(d: Data.PlayerData)
	if #d.Kits == 0 then
		for slot = 1, 2 do
			table.insert(d.Kits, Kit.default(slot, d.Club.Primary, d.Club.Secondary))
		end
	end
	if not d.Kits[d.ActiveKit] then
		d.ActiveKit = 1
	end
end

function Kits.active(d: Data.PlayerData): Kit.KitData
	Kits.ensure(d)
	return d.Kits[d.ActiveKit]
end

function Kits.crestOf(d: Data.PlayerData): Crest.CrestData
	return { Shape = d.Club.Shape, Pattern = d.Club.Pattern, Icon = d.Club.Icon, Primary = d.Club.Primary, Secondary = d.Club.Secondary }
end

-- Returns the filtered shirt name, or nil + a reason.
local function filterName(player: Player, raw: string): (string?, string?)
	local name = raw:gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
	if name == "" then
		return "", nil
	end
	if utf8.len(name) == nil or (utf8.len(name) :: number) > Kit.NameMax then
		return nil, `Shirt names can have up to {Kit.NameMax} letters.`
	end
	if not name:match("^[%a%s%.%-']+$") then
		return nil, "Use only letters, spaces, . - and ' on the shirt."
	end
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(name, player.UserId, Enum.TextFilterContext.PublicChat)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		-- filtering does not work in an unpublished Studio place; never skipped in a live game
		if RunService:IsStudio() then
			return name, nil
		end
		return nil, "Couldn't check that name right now. Please try again."
	end
	if typeof(result) ~= "string" or result ~= name or result:find("#") then
		return nil, "That name isn't allowed on a shirt. Try another one!"
	end
	return name, nil
end

local function sendState(player: Player)
	local d = Data.get(player)
	if not d then
		return
	end
	Kits.ensure(d)
	KitsState:FireClient(player, { kits = d.Kits, active = d.ActiveKit, crest = Kits.crestOf(d) })
end

local function changed(player: Player)
	if Kits.onChanged then
		task.spawn(Kits.onChanged, player)
	end
end

local function onKits(player: Player, msg: any)
	if type(msg) ~= "table" or not RateLimit.allow(player, "Kits", 1, 4) then
		return
	end
	local d = Data.get(player)
	if not d then
		return
	end
	Kits.ensure(d)
	local slot = if type(msg.slot) == "number" and msg.slot == math.floor(msg.slot) then msg.slot else nil
	if msg.action == "state" then
		sendState(player)
	elseif msg.action == "add" then
		if #d.Kits < Kit.MaxKits then
			local new = Kit.default(#d.Kits + 1, d.Club.Primary, d.Club.Secondary)
			table.insert(d.Kits, new)
			Notify:FireClient(player, { text = `New {new.Name} kit added!`, kind = "buy" })
		end
		sendState(player)
	elseif msg.action == "save" and slot and d.Kits[slot] then
		local kit = Kit.sanitize(msg.kit, slot)
		if not kit then
			return
		end
		if kit.Player ~= d.Kits[slot].Player then
			local name, reason = filterName(player, kit.Player)
			if not name then
				Notify:FireClient(player, { text = reason or "That name isn't allowed.", kind = "error" })
				sendState(player)
				return
			end
			kit.Player = name
		end
		d.Kits[slot] = kit
		if msg.wear == true then
			d.ActiveKit = slot
		end
		Notify:FireClient(player, { text = if msg.wear == true then `Wearing your {kit.Name} kit! 👕` else `{kit.Name} kit saved! 👕`, kind = "buy" })
		sendState(player)
		changed(player)
	end
end

function Kits.init()
	KitsR.OnServerEvent:Connect(onKits)
end

return Kits
