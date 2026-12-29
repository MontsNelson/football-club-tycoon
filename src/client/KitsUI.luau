--!strict
-- Kits window: design up to 3 club kits (colours, pattern, number, name, badge) and pick the one to wear.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(ReplicatedStorage.Shared.Kit)
local Net = require(ReplicatedStorage.Shared.Net)
local W = require(script.Parent.Widgets)

local player = Players.LocalPlayer
local KitsR = Net.event("Kits")

local KitsUI = {}

local W_, H_ = 660, 500
local win: Frame
local kits: { Kit.KitData } = {}
local active = 1
local slot = 1
local editing: Kit.KitData? = nil
local crest: any = nil

local tabsHolder: Frame
local frontHolder: Frame
local backHolder: Frame
local shortsBox: Frame
local socksBoxes: { Frame } = {}
local swatches: { [string]: { TextButton } } = {}
local patternLabel: TextLabel
local numberLabel: TextLabel
local nameBox: TextBox
local crestButton: TextButton
local wearingLabel: TextLabel

local COLOR_ROWS = { { "Shirt", "Shirt" }, { "Trim", "Pattern colour" }, { "Shorts", "Shorts" }, { "Socks", "Socks" } }

local function refresh()
	local k = editing
	if not k then
		return
	end
	frontHolder:ClearAllChildren()
	backHolder:ClearAllChildren()
	local shown = table.clone(k)
	shown.Player = nameBox.Text
	Kit.draw(frontHolder, shown, "front", crest)
	Kit.draw(backHolder, shown, "back", crest)
	for _, h in { frontHolder, backHolder } do
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 10)
		c.Parent = h:FindFirstChild("KitShirt")
	end
	local _, _, shorts, socks = Kit.colors(k)
	shortsBox.BackgroundColor3 = shorts
	for _, s in socksBoxes do
		s.BackgroundColor3 = socks
	end
	for key, list in swatches do
		for i, b in list do
			local st = b:FindFirstChildOfClass("UIStroke") :: UIStroke
			local on = (k :: any)[key] == i
			st.Thickness = if on then 3 else 1
			st.Color = if on then Color3.fromRGB(255, 230, 80) else Color3.fromRGB(20, 20, 30)
		end
	end
	patternLabel.Text = Kit.Patterns[k.Pattern] or "Plain"
	numberLabel.Text = if k.Number > 0 then tostring(k.Number) else "-"
	crestButton.Text = if k.Crest then "Badge on chest: ON" else "Badge on chest: OFF"
	crestButton.BackgroundColor3 = if k.Crest then W.GREEN else W.GREY
	wearingLabel.Text = if slot == active then "✔ You wear this kit in matches" else ""
end

local function selectSlot(i: number)
	slot = i
	editing = if kits[i] then table.clone(kits[i]) else nil
	if editing then
		nameBox.Text = editing.Player
	end
	-- tabs
	W.clear(tabsHolder)
	for t, k in kits do
		local b = W.button(tabsHolder, "", UDim2.fromOffset(110, 34), UDim2.fromOffset((t - 1) * 118, 0), if t == slot then W.BLUE else W.GREY)
		-- a small picture of the kit next to its name
		local mini = Instance.new("Frame")
		mini.BackgroundTransparency = 1
		mini.Size = UDim2.fromOffset(24, 28)
		mini.Position = UDim2.fromOffset(6, 3)
		mini.Parent = b
		local plain = table.clone(k)
		plain.Crest, plain.Number = false, 0
		Kit.draw(mini, plain, "front", nil)
		W.text(b, k.Name, UDim2.new(1, -42, 1, -8), UDim2.fromOffset(36, 4))
		b.Activated:Connect(function()
			selectSlot(t)
		end)
	end
	if #kits < Kit.MaxKits then
		local add = W.button(tabsHolder, "+ New kit", UDim2.fromOffset(110, 34), UDim2.fromOffset(#kits * 118, 0), W.GREEN)
		add.Activated:Connect(function()
			KitsR:FireServer({ action = "add" })
		end)
	end
	refresh()
end

local function send(wear: boolean)
	local k = editing
	if not k then
		return
	end
	local out = table.clone(k)
	out.Player = nameBox.Text
	KitsR:FireServer({ action = "save", slot = slot, kit = out, wear = wear })
end

function KitsUI.init()
	local _, w = W.window("Kits", "👕 CLUB KITS", W_, H_, 478)
	win = w

	tabsHolder = Instance.new("Frame")
	tabsHolder.BackgroundTransparency = 1
	tabsHolder.Size = UDim2.fromOffset(360, 34)
	tabsHolder.Position = UDim2.fromOffset(20, 58)
	tabsHolder.Parent = win

	-- preview: shirt front and back, shorts, socks
	W.text(win, "Front", UDim2.fromOffset(120, 20), UDim2.fromOffset(20, 100), Color3.fromRGB(200, 205, 225))
	W.text(win, "Back", UDim2.fromOffset(120, 20), UDim2.fromOffset(150, 100), Color3.fromRGB(200, 205, 225))
	frontHolder = Instance.new("Frame")
	frontHolder.BackgroundTransparency = 1
	frontHolder.Size = UDim2.fromOffset(120, 140)
	frontHolder.Position = UDim2.fromOffset(20, 122)
	frontHolder.Parent = win
	backHolder = frontHolder:Clone()
	backHolder.Position = UDim2.fromOffset(150, 122)
	backHolder.Parent = win
	shortsBox = Instance.new("Frame")
	shortsBox.BorderSizePixel = 0
	shortsBox.Size = UDim2.fromOffset(100, 46)
	shortsBox.Position = UDim2.fromOffset(85, 270)
	shortsBox.Parent = win
	W.corner(shortsBox, 8)
	for i, x in { 92, 150 } do
		local s = Instance.new("Frame")
		s.BorderSizePixel = 0
		s.Size = UDim2.fromOffset(28, 50)
		s.Position = UDim2.fromOffset(x, 322)
		s.Parent = win
		W.corner(s, 6)
		socksBoxes[i] = s
	end

	-- number and name
	W.text(win, "Number", UDim2.fromOffset(110, 24), UDim2.fromOffset(20, 386), Color3.fromRGB(220, 225, 240), Enum.TextXAlignment.Left)
	local minus = W.button(win, "-", UDim2.fromOffset(34, 32), UDim2.fromOffset(110, 384), W.BLUE)
	numberLabel = W.text(win, "10", UDim2.fromOffset(50, 32), UDim2.fromOffset(148, 384))
	local plus = W.button(win, "+", UDim2.fromOffset(34, 32), UDim2.fromOffset(202, 384), W.BLUE)
	minus.Activated:Connect(function()
		if editing then
			editing.Number = (editing.Number - 1) % 100
			refresh()
		end
	end)
	plus.Activated:Connect(function()
		if editing then
			editing.Number = (editing.Number + 1) % 100
			refresh()
		end
	end)
	W.text(win, "Name", UDim2.fromOffset(80, 24), UDim2.fromOffset(20, 428), Color3.fromRGB(220, 225, 240), Enum.TextXAlignment.Left)
	nameBox = Instance.new("TextBox")
	nameBox.Size = UDim2.fromOffset(170, 34)
	nameBox.Position = UDim2.fromOffset(84, 424)
	nameBox.BackgroundColor3 = Color3.fromRGB(240, 242, 250)
	nameBox.Font = W.FONT
	nameBox.PlaceholderText = "Name on the back"
	nameBox.Text = ""
	nameBox.TextScaled = true
	nameBox.TextColor3 = Color3.fromRGB(30, 30, 40)
	nameBox.ClearTextOnFocus = false
	nameBox.Parent = win
	W.corner(nameBox, 8)
	nameBox:GetPropertyChangedSignal("Text"):Connect(function()
		if #nameBox.Text > Kit.NameMax then
			nameBox.Text = nameBox.Text:sub(1, Kit.NameMax)
		end
		refresh()
	end)

	-- colour rows
	local x0 = 290
	for r, row in COLOR_ROWS do
		local key, title = row[1], row[2]
		local y = 100 + (r - 1) * 58
		W.text(win, title, UDim2.fromOffset(200, 22), UDim2.fromOffset(x0, y), Color3.fromRGB(220, 225, 240), Enum.TextXAlignment.Left)
		swatches[key] = {}
		for i, col in Config.ClubColors do
			local b = Instance.new("TextButton")
			b.Size = UDim2.fromOffset(24, 24)
			b.Position = UDim2.fromOffset(x0 + (i - 1) * 29, y + 25)
			b.BackgroundColor3 = col
			b.Text = ""
			b.Parent = win
			W.corner(b, 12)
			W.stroke(b, 1)
			b.Activated:Connect(function()
				if editing then
					(editing :: any)[key] = i
					refresh()
				end
			end)
			swatches[key][i] = b
		end
	end

	-- pattern + badge
	W.text(win, "Pattern", UDim2.fromOffset(90, 30), UDim2.fromOffset(x0, 336), Color3.fromRGB(220, 225, 240), Enum.TextXAlignment.Left)
	local prev = W.button(win, "<", UDim2.fromOffset(34, 30), UDim2.fromOffset(x0 + 90, 336), W.BLUE)
	patternLabel = W.text(win, "Plain", UDim2.fromOffset(150, 30), UDim2.fromOffset(x0 + 128, 336))
	local nxt = W.button(win, ">", UDim2.fromOffset(34, 30), UDim2.fromOffset(x0 + 282, 336), W.BLUE)
	prev.Activated:Connect(function()
		if editing then
			editing.Pattern = (editing.Pattern - 2) % #Kit.Patterns + 1
			refresh()
		end
	end)
	nxt.Activated:Connect(function()
		if editing then
			editing.Pattern = editing.Pattern % #Kit.Patterns + 1
			refresh()
		end
	end)
	crestButton = W.button(win, "Badge on chest: ON", UDim2.fromOffset(326, 32), UDim2.fromOffset(x0, 376), W.GREEN)
	crestButton.Activated:Connect(function()
		if editing then
			editing.Crest = not editing.Crest
			refresh()
		end
	end)

	local save = W.button(win, "SAVE", UDim2.fromOffset(130, 44), UDim2.fromOffset(x0, 424), W.BLUE)
	save.Activated:Connect(function()
		send(false)
	end)
	local wear = W.button(win, "SAVE + WEAR ✔", UDim2.fromOffset(186, 44), UDim2.fromOffset(x0 + 140, 424), W.GREEN)
	wear.Activated:Connect(function()
		send(true)
	end)
	wearingLabel = W.text(win, "", UDim2.fromOffset(260, 20), UDim2.fromOffset(390, 66), Color3.fromRGB(140, 230, 150), Enum.TextXAlignment.Right)

	local open = W.hudButton("👕 Kits", 5, Color3.fromRGB(170, 80, 160))
	open.Activated:Connect(function()
		if player:GetAttribute("InMatch") then
			return
		end
		KitsR:FireServer({ action = "state" })
		win.Visible = true
	end)

	Net.event("KitsState").OnClientEvent:Connect(function(msg)
		if type(msg) ~= "table" or type(msg.kits) ~= "table" then
			return
		end
		local wasCount = #kits
		kits = msg.kits
		active = if type(msg.active) == "number" then msg.active else 1
		crest = msg.crest
		if #kits > wasCount and wasCount > 0 then
			slot = #kits -- a new kit was just added: show it
		end
		selectSlot(math.clamp(slot, 1, math.max(1, #kits)))
	end)
end

return KitsUI
