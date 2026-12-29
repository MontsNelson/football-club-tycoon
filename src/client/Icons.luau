--!strict
-- The game's own icons, all on one picture (Config.Icons.Sheet: 10 across, 102 px each).
-- Texts keep their emoji in the code. When the picture is set, an emoji at the start or the end of any
-- label or button is taken out of the text and drawn as an icon beside it; a label that is only an emoji
-- becomes the icon. Without the picture (Sheet = "") nothing changes and the emoji stay.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Icons = {}

local CELL, ACROSS = 102, 10

-- order on the picture
local NAMES = {
	"ball", "ticket", "trophy", "star", "friends", "bolt", "crown", "gift", "shirt", "list",
	"check", "fire", "wind", "magnet", "grad", "lock", "party", "repeat", "snow", "stadium",
	"shoe", "bag", "flag", "burger", "up", "cart", "shield", "moon", "leg", "run",
	"cup", "cash", "horn", "search", "play", "lion", "wolf", "eagle", "dragon", "bull",
	"shark", "tiger", "gem", "rocket", "cyclone", "glove", "crane", "medal", "dumb", "heart",
	"hotdog", "popcorn", "scarf", "cap", "palette", "bank", "laugh", "calendar", "help", "sun",
	"rain", "swords", "target", "sound", "mute", "time", "redcard", "yellowcard", "dice", "green",
	"yellow", "red", "p_FireShot", "p_LightningDash", "p_IceTackle", "p_SpeedBurst", "p_CurveShot", "p_MagnetControl", "p_TornadoDribble", "p_GiantKeeper",
	"boot_base", "boot_accent", "face", "bust", "hair1", "hair2", "hair3", "hair4", "hair5", "hair6",
}
local INDEX: { [string]: number } = {}
for i, n in NAMES do
	INDEX[n] = i - 1
end

local EMOJI: { [string]: string } = {
	["⚽"] = "ball", ["🎟"] = "ticket", ["🎫"] = "ticket", ["🏆"] = "trophy", ["⭐"] = "star", ["🌟"] = "star",
	["★"] = "star", ["✨"] = "star", ["👫"] = "friends", ["⚡"] = "bolt", ["👑"] = "crown", ["🎁"] = "gift",
	["👕"] = "shirt", ["📋"] = "list", ["✍"] = "list", ["✔"] = "check", ["✅"] = "check", ["🔥"] = "fire",
	["💨"] = "wind", ["🧲"] = "magnet", ["🎓"] = "grad", ["🔒"] = "lock", ["🎉"] = "party", ["🔁"] = "repeat",
	["❄"] = "snow", ["🏟"] = "stadium", ["👟"] = "shoe", ["🦶"] = "shoe", ["💰"] = "bag", ["🏳"] = "flag",
	["🍔"] = "burger", ["⏫"] = "up", ["⬆"] = "up", ["🛒"] = "cart", ["🛡"] = "shield", ["🌙"] = "moon",
	["🦵"] = "leg", ["🏃"] = "run", ["🥤"] = "cup", ["💵"] = "cash", ["📯"] = "horn", ["🔎"] = "search",
	["▶"] = "play", ["🦁"] = "lion", ["🐺"] = "wolf", ["🦅"] = "eagle", ["🐉"] = "dragon", ["🐂"] = "bull",
	["🦈"] = "shark", ["🐯"] = "tiger", ["💎"] = "gem", ["🚀"] = "rocket", ["🌀"] = "cyclone", ["🌪"] = "cyclone",
	["🧤"] = "glove", ["🏗"] = "crane", ["🥇"] = "medal", ["🏋"] = "dumb", ["💪"] = "dumb", ["🫀"] = "heart",
	["🌭"] = "hotdog", ["🍿"] = "popcorn", ["🧣"] = "scarf", ["🧢"] = "cap", ["🎨"] = "palette", ["🏦"] = "bank",
	["😋"] = "laugh", ["😂"] = "laugh", ["📅"] = "calendar", ["❔"] = "help", ["❓"] = "help", ["☀"] = "sun",
	["🌤"] = "sun", ["🌧"] = "rain", ["⚔"] = "swords", ["🎯"] = "target", ["🔊"] = "sound", ["🔇"] = "mute",
	["⏳"] = "time", ["🟥"] = "redcard", ["🟨"] = "yellowcard", ["🎲"] = "dice", ["🟢"] = "green", ["🟡"] = "yellow",
	["🔴"] = "red",
}
local VARIATION = utf8.char(0xFE0F)

function Icons.on(): boolean
	return Config.Icons.Sheet ~= ""
end

function Icons.set(img: ImageLabel, name: string)
	local i = INDEX[name] or 0
	img.Image = Config.Icons.Sheet
	img.ImageRectOffset = Vector2.new((i % ACROSS) * CELL, (i // ACROSS) * CELL)
	img.ImageRectSize = Vector2.new(CELL, CELL)
end

-- An icon by name. nil while the picture is not set, so the caller can show something else.
function Icons.image(parent: Instance, name: string, size: UDim2, pos: UDim2, tint: Color3?): ImageLabel?
	if not Icons.on() or not INDEX[name] then
		return nil
	end
	local img = Instance.new("ImageLabel")
	img.Name = "Icon_" .. name
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Fit
	img.Size = size
	img.Position = pos
	if tint then
		img.ImageColor3 = tint
	end
	Icons.set(img, name)
	img.Parent = parent
	return img
end

-- text -> (text without its emoji, icon name, "all" | "left" | "right")
function Icons.split(text: string): (string, string?, string?)
	local clean = string.gsub(text, VARIATION, "")
	if string.find(clean, "\n", 1, true) then
		-- several lines: only an emoji that opens the whole text can be an icon
		local first = string.match(clean, "^" .. utf8.charpattern)
		local name = first and EMOJI[first]
		if not name then
			return text, nil, nil
		end
		return (string.gsub(string.sub(clean, #(first :: string) + 1), "^ +", "")), name, "left"
	end
	local trimmed = string.match(clean, "^%s*(.-)%s*$") or clean
	local first = string.match(trimmed, "^" .. utf8.charpattern)
	if first and EMOJI[first] then
		local rest = string.gsub(string.sub(trimmed, #first + 1), "^%s+", "")
		return rest, EMOJI[first], if rest == "" then "all" else "left"
	end
	local lastAt = utf8.offset(trimmed, -1)
	local last = if lastAt and lastAt > 0 then string.sub(trimmed, lastAt) else ""
	if EMOJI[last] then
		return (string.gsub(string.sub(trimmed, 1, lastAt - 1), "%s+$", "")), EMOJI[last], "right"
	end
	return text, nil, nil
end

type Label = TextLabel | TextButton
local seen: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function dress(label: Label)
	if seen[label] then
		return
	end
	seen[label] = true
	local icon: ImageLabel? = nil
	local pad: UIPadding? = nil
	local own: string? = nil -- the text this module wrote itself
	local side: string? = nil

	-- everything is a share of the label's own size, so it also holds on scaled-down phone windows
	local function place()
		local img = icon
		local size = label.AbsoluteSize
		if not img or not side or size.X < 1 or size.Y < 1 then
			return
		end
		if side == "all" then
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.Position = UDim2.fromScale(0.5, 0.5)
			img.Size = UDim2.fromScale(1, 1)
			return
		end
		local w = math.min(size.Y * 0.92, size.X * 0.24) / size.X -- the icon's share of the width
		if pad then
			pad.PaddingLeft = UDim.new(if side == "left" then w * 1.12 else 0, 0)
			pad.PaddingRight = UDim.new(if side == "right" then w * 1.12 else 0, 0)
		end
		local inner = 1 - w * 1.12 -- children are measured inside the padding
		img.Size = UDim2.fromScale(w / inner, 0.92)
		img.AnchorPoint = Vector2.new(if side == "left" then 1 else 0, 0.5)
		img.Position = UDim2.fromScale(if side == "left" then -0.12 * w / inner else 1 + 0.12 * w / inner, 0.5)
	end

	local function update()
		local text = label.Text
		if text == own then
			return
		end
		local rest, name, where = Icons.split(text)
		if not name then
			own = nil
			side = nil
			if icon then
				icon.Visible = false
				if pad then
					pad.PaddingLeft = UDim.new()
					pad.PaddingRight = UDim.new()
				end
			end
			return
		end
		if not icon then
			local img = Instance.new("ImageLabel")
			img.Name = "Icon"
			img.BackgroundTransparency = 1
			img.ScaleType = Enum.ScaleType.Fit
			img.Active = false
			img.Parent = label
			icon = img
			if not label:FindFirstChildOfClass("UIPadding") then
				local p = Instance.new("UIPadding")
				p.Parent = label
				pad = p
			else
				pad = label:FindFirstChildOfClass("UIPadding")
			end
		end
		local img = icon :: ImageLabel
		Icons.set(img, name)
		img.Visible = true
		img.ZIndex = label.ZIndex + 1
		side = where
		own = rest
		label.Text = rest
		if where == "all" and pad then
			pad.PaddingLeft = UDim.new()
			pad.PaddingRight = UDim.new()
		end
		place()
	end
	label:GetPropertyChangedSignal("Text"):Connect(update)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	-- fading labels (messages) take their icon with them
	label:GetPropertyChangedSignal("TextTransparency"):Connect(function()
		if icon then
			icon.ImageTransparency = label.TextTransparency
		end
	end)
	update()
end

local function watch(root: Instance)
	local function check(d: Instance)
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			dress(d :: any)
		end
	end
	root.DescendantAdded:Connect(check)
	for _, d in root:GetDescendants() do
		check(d)
	end
end

function Icons.init()
	if not Icons.on() then
		return
	end
	watch(Players.LocalPlayer:WaitForChild("PlayerGui"))
	watch(workspace)
end

return Icons
