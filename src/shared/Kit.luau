--!strict
-- Club kits (uniforms): shirt + pattern colours, shorts, socks, pattern, number, name and crest.
-- Kit.draw builds the shirt as GUI, used for the editor preview (client) and on avatars (server SurfaceGuis).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Crest = require(ReplicatedStorage.Shared.Crest)

local Kit = {}

export type KitData = {
	Name: string, -- "Home", "Away", "Third"
	Shirt: number, -- colour indexes into Config.ClubColors
	Trim: number,
	Shorts: number,
	Socks: number,
	Pattern: number,
	Number: number, -- 0 = no number
	Player: string, -- name on the back ("" = none); filtered by the server
	Crest: boolean,
}

Kit.Patterns = { "Plain", "Stripes", "Hoops", "Halves", "Sash", "Pinstripes", "Checks", "Chevron", "Fade" }
Kit.SlotNames = { "Home", "Away", "Third" }
Kit.MaxKits = 3
Kit.NameMax = 12

local function colour(i: number, default: number): Color3
	return Config.ClubColors[i] or Config.ClubColors[default]
end

function Kit.default(slot: number, primary: number, secondary: number): KitData
	local home = slot ~= 2
	return {
		Name = Kit.SlotNames[slot] or "Kit",
		Shirt = if home then primary else secondary,
		Trim = if home then secondary else primary,
		Shorts = if home then secondary else primary,
		Socks = if home then primary else secondary,
		Pattern = if slot == 3 then 3 else 1,
		Number = 10,
		Player = "",
		Crest = true,
	}
end

-- Check a kit sent by a client. Returns a clean copy, or nil. The name is checked separately (filtering).
function Kit.sanitize(raw: any, slot: number): KitData?
	if type(raw) ~= "table" then
		return nil
	end
	local function col(v: any): number?
		if type(v) == "number" and v == math.floor(v) and Config.ClubColors[v] then
			return v
		end
		return nil
	end
	local shirt, trim, shorts, socks = col(raw.Shirt), col(raw.Trim), col(raw.Shorts), col(raw.Socks)
	local pattern = if type(raw.Pattern) == "number" and Kit.Patterns[raw.Pattern] then raw.Pattern else nil
	local number = if type(raw.Number) == "number" and raw.Number == math.floor(raw.Number) and raw.Number >= 0 and raw.Number <= 99 then raw.Number else nil
	if not (shirt and trim and shorts and socks and pattern and number) then
		return nil
	end
	local name = if type(raw.Player) == "string" then raw.Player else ""
	return {
		Name = Kit.SlotNames[slot] or "Kit",
		Shirt = shirt,
		Trim = trim,
		Shorts = shorts,
		Socks = socks,
		Pattern = pattern,
		Number = number,
		Player = string.sub(name, 1, 40),
		Crest = raw.Crest == true,
	}
end

function Kit.colors(k: KitData): (Color3, Color3, Color3, Color3)
	return colour(k.Shirt, 1), colour(k.Trim, 10), colour(k.Shorts, 10), colour(k.Socks, 1)
end

local function lum(c: Color3): number
	return 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
end

-- Readable colour for the number/name on this shirt.
function Kit.textColor(k: KitData): Color3
	local shirt, trim = Kit.colors(k)
	if math.abs(lum(trim) - lum(shirt)) > 0.3 and k.Pattern ~= 2 and k.Pattern ~= 7 then
		return trim
	end
	return if lum(shirt) > 0.55 then Color3.fromRGB(25, 25, 30) else Color3.new(1, 1, 1)
end

local function box(parent: Instance, x: number, y: number, w: number, h: number, c: Color3, z: number?): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundColor3 = c
	f.ZIndex = z or 2
	f.Parent = parent
	return f
end

local function pattern(root: Frame, k: KitData, back: boolean)
	local shirt, trim = Kit.colors(k)
	local p = Kit.Patterns[k.Pattern] or "Plain"
	if p == "Stripes" then
		for i = 0, 3 do
			box(root, 0.08 + i * 0.24, 0, 0.12, 1, trim)
		end
	elseif p == "Hoops" then
		for i = 0, 3 do
			box(root, 0, 0.08 + i * 0.25, 1, 0.12, trim)
		end
	elseif p == "Halves" then
		box(root, if back then 0.5 else 0, 0, 0.5, 1, trim)
	elseif p == "Sash" then
		-- stepped diagonal band (low-poly look), from the shoulder down across
		for i = 0, 9 do
			local x = if back then 0.9 - i * 0.1 else i * 0.1
			box(root, x - 0.04, i * 0.1 - 0.02, 0.18, 0.16, trim)
		end
	elseif p == "Pinstripes" then
		for i = 0, 8 do
			box(root, 0.06 + i * 0.11, 0, 0.025, 1, trim)
		end
	elseif p == "Checks" then
		for cx = 0, 3 do
			for cy = 0, 4 do
				if (cx + cy) % 2 == 0 then
					box(root, cx * 0.25, cy * 0.2, 0.25, 0.2, trim)
				end
			end
		end
	elseif p == "Chevron" then
		for i = 0, 9 do
			local x = i * 0.1
			local y = 0.2 + math.abs(i - 4.5) * -0.045 + 0.2
			box(root, x, y, 0.1, 0.1, trim)
		end
	elseif p == "Fade" then
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Color = ColorSequence.new(shirt, trim)
		g.Parent = root
	end
end

-- Draw one side of the shirt inside `parent` (fills it). side = "front" or "back".
-- crest: the club's crest data (shown on the front when the kit has Crest = true).
function Kit.draw(parent: Instance, k: KitData, side: string, crest: Crest.CrestData?): Frame
	local shirt, trim = Kit.colors(k)
	local back = side == "back"
	local root = Instance.new("Frame")
	root.Name = "KitShirt"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = if Kit.Patterns[k.Pattern] == "Fade" then Color3.new(1, 1, 1) else shirt
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.Parent = parent
	pattern(root, k, back)
	-- collar
	box(root, 0.36, 0, 0.28, 0.06, trim, 3)
	local tc = Kit.textColor(k)
	local function label(text: string, y: number, h: number)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(0.05, y)
		t.Size = UDim2.fromScale(0.9, h)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.Text = text
		t.TextColor3 = tc
		t.TextStrokeTransparency = 0.4
		t.TextStrokeColor3 = if lum(tc) > 0.5 then Color3.new(0, 0, 0) else Color3.new(1, 1, 1)
		t.ZIndex = 4
		t.Parent = root
	end
	if back then
		if k.Player ~= "" then
			label(string.upper(k.Player), 0.1, 0.16)
		end
		if k.Number > 0 then
			label(tostring(k.Number), 0.28, 0.52)
		end
	else
		if k.Crest and crest then
			local slot = Instance.new("Frame")
			slot.BackgroundTransparency = 1
			slot.Position = UDim2.fromScale(0.6, 0.12)
			slot.Size = UDim2.fromScale(0.26, 0.26)
			slot.ZIndex = 4
			local ar = Instance.new("UIAspectRatioConstraint")
			ar.AspectRatio = 1
			ar.Parent = slot
			slot.Parent = root
			Crest.render(slot, crest)
		end
		if k.Number > 0 then
			label(tostring(k.Number), 0.5, 0.22)
		end
	end
	return root
end

return Kit
