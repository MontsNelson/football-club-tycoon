--!strict
-- Boots window: buy, upgrade and wear football boots (all with in-game Cash).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Icons = require(script.Parent.Icons)
local W = require(script.Parent.Widgets)

local player = Players.LocalPlayer
local BootsR = Net.event("Boots")

local BootsUI = {}

local list: ScrollingFrame
local state: any = { owned = { Classic = 1 }, on = "Classic" }

local function num(name: string): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local function render()
	W.clear(list)
	local defs = {}
	for _, d in Config.Boots do
		table.insert(defs, d)
	end
	table.sort(defs, function(a, b)
		return a.order < b.order
	end)
	for i, def in defs do
		local level = state.owned[def.id]
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -12, 0, 82)
		row.BackgroundColor3 = W.PANEL
		row.LayoutOrder = i
		row.Parent = list
		W.corner(row, 12)
		if state.on == def.id then
			W.stroke(row, 3, Color3.fromRGB(255, 200, 60))
		end
		-- boot preview: coloured shoe with a stripe
		local photo = Icons.image(row, "boot_base", UDim2.fromOffset(68, 68), UDim2.fromOffset(4, 6), def.color)
		Icons.image(row, "boot_accent", UDim2.fromOffset(68, 68), UDim2.fromOffset(4, 6), def.accent)
		local shoe = Instance.new("Frame")
		shoe.Visible = photo == nil
		shoe.Size = UDim2.fromOffset(54, 26)
		shoe.Position = UDim2.fromOffset(10, 30)
		shoe.BackgroundColor3 = def.color
		shoe.Parent = row
		W.corner(shoe, 10)
		local stripe = Instance.new("Frame")
		stripe.Size = UDim2.new(0.5, 0, 0, 6)
		stripe.Position = UDim2.fromScale(0.25, 0.35)
		stripe.BackgroundColor3 = def.accent
		stripe.BorderSizePixel = 0
		stripe.Parent = shoe
		W.text(row, def.icon, UDim2.fromOffset(24, 22), UDim2.fromOffset(4, 4))
		local speed, shot = Config.bootStats(def.id, level or 1)
		W.text(row, def.name .. (if level then `  · Lv {level}/{Config.BootMaxLevel}` else ""), UDim2.new(1, -260, 0, 26), UDim2.fromOffset(76, 6), Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
		W.text(row, `{def.desc}\n+{speed}% speed   +{shot}% shot power`, UDim2.new(1, -260, 0, 44), UDim2.fromOffset(76, 32), Color3.fromRGB(200, 205, 225), Enum.TextXAlignment.Left)
		local bx = UDim2.new(1, -172, 0, 8)
		local bsize = UDim2.fromOffset(160, 28)
		if not level then
			local okT = num("Trophies") >= def.trophies
			local okC = num("Cash") >= def.price
			local b = W.button(row, `Buy {Format.cash(def.price)}`, bsize, bx, if okT and okC then W.GREEN else W.GREY)
			if def.trophies > 0 then
				W.text(row, `needs {def.trophies} 🏆`, UDim2.fromOffset(160, 24), UDim2.new(1, -172, 0, 44), if okT then Color3.fromRGB(140, 255, 150) else Color3.fromRGB(255, 150, 140))
			end
			b.Activated:Connect(function()
				BootsR:FireServer({ action = "buy", id = def.id })
			end)
		else
			if state.on == def.id then
				W.button(row, "WEARING", bsize, bx, Color3.fromRGB(200, 150, 40)).AutoButtonColor = false
			else
				local e = W.button(row, "Wear", bsize, bx, W.BLUE)
				e.Activated:Connect(function()
					BootsR:FireServer({ action = "wear", id = def.id })
				end)
			end
			if level < Config.BootMaxLevel then
				local cost = Config.bootUpgradeCost(def.id, level)
				local u = W.button(row, `Upgrade {Format.cash(cost)}`, bsize, UDim2.new(1, -172, 0, 44), if num("Cash") >= cost then W.GREEN else W.GREY)
				u.Activated:Connect(function()
					BootsR:FireServer({ action = "upgrade", id = def.id })
				end)
			else
				W.text(row, "MAX LEVEL ⭐", UDim2.fromOffset(160, 24), UDim2.new(1, -172, 0, 46), Color3.fromRGB(255, 220, 80))
			end
		end
	end
	local layout = list:FindFirstChildOfClass("UIListLayout")
	if layout then
		list.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 10)
	end
end

function BootsUI.init()
	local _, win = W.window("Boots", "👟 FOOTBALL BOOTS", 620, 480, 380)
	list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -24, 1, -96)
	list.Position = UDim2.fromOffset(12, 58)
	list.BackgroundTransparency = 1
	list.ScrollBarThickness = 8
	list.Parent = win
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	W.text(win, "Boots make you faster and shoot harder in every match. Special boots add effects to strong shots!", UDim2.new(1, -24, 0, 22), UDim2.new(0, 12, 1, -32), Color3.fromRGB(170, 175, 195))

	local open = W.hudButton("👟 Boots", 4, Color3.fromRGB(60, 150, 200))
	open.Activated:Connect(function()
		win.Visible = not win.Visible
		if win.Visible then
			BootsR:FireServer({ action = "state" })
			render()
		end
	end)
	Net.event("BootsState").OnClientEvent:Connect(function(st)
		if type(st) == "table" and type(st.owned) == "table" then
			state = st
			if win.Visible then
				render()
			end
		end
	end)
	player:GetAttributeChangedSignal("Cash"):Connect(function()
		if win.Visible then
			render()
		end
	end)
end

return BootsUI
