--!strict
-- Robux shop window (M5): game passes and developer products from Config.Robux.
-- Items whose ID is still 0 (not created yet) show "Coming soon" and can't be bought.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local W = require(script.Parent.Widgets)
local Audio = require(script.Parent.Audio)
local Effects = require(script.Parent.Effects)

local player = Players.LocalPlayer
local RobuxR = Net.event("RobuxShop")

local RobuxUI = {}

local list: ScrollingFrame
local state: any = nil

local function row(parent: Instance, order: number, it: any, buttonText: string, buttonColor: Color3, enabled: boolean?, onClick: (() -> ())?, extra: string?)
	local side = if it.kind == "prank" then 394 else 300
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, -12, 0, 88)
	f.BackgroundColor3 = W.PANEL
	f.LayoutOrder = order
	f.Parent = parent
	W.corner(f, 12)
	W.text(f, it.icon, UDim2.fromOffset(52, 52), UDim2.fromOffset(8, 16))
	W.text(f, it.name, UDim2.new(1, -side, 0, 26), UDim2.fromOffset(68, 8), Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
	local desc = it.desc
	if extra and extra ~= "" then
		desc ..= "\n" .. extra
	end
	W.text(f, desc, UDim2.new(1, -side, 0, 46), UDim2.fromOffset(68, 36), Color3.fromRGB(200, 205, 225), Enum.TextXAlignment.Left)
	local b = W.button(f, buttonText, UDim2.fromOffset(180, 38), UDim2.new(1, -192, 0.5, -19), buttonColor)
	if not enabled then
		b.AutoButtonColor = false
	elseif onClick then
		b.Activated:Connect(onClick)
	end
	return f
end

local render: () -> ()
render = function()
	W.clear(list)
	if not state then
		return
	end
	local i = 0
	i += 1
	W.text(list, "⭐ GAME PASSES · one-time, yours forever", UDim2.new(1, -12, 0, 26), UDim2.fromOffset(4, 2), Color3.fromRGB(255, 220, 80), Enum.TextXAlignment.Left).LayoutOrder = i
	for _, it in state.passes do
		i += 1
		if it.owned then
			row(list, i, it, "✅ OWNED", Color3.fromRGB(60, 140, 90), false)
		elseif not it.ready then
			row(list, i, it, "Coming soon", W.GREY, false)
		else
			row(list, i, it, `Buy  R$ {it.robux}`, W.GREEN, true, function()
				RobuxR:FireServer({ action = "buyPass", id = it.id })
			end)
		end
	end
	i += 1
	W.text(list, "🛒 ROBUX PACKS & BOOSTS · for your club only, never for match results", UDim2.new(1, -12, 0, 26), UDim2.fromOffset(4, 8), Color3.fromRGB(255, 220, 80), Enum.TextXAlignment.Left).LayoutOrder = i
	local pranks = {}
	for _, it in state.products do
		if it.kind == "prank" then
			table.insert(pranks, it)
			continue
		end
		i += 1
		local extra = ""
		if it.amount then
			extra = `Right now: {Format.cash(it.amount)}`
			if it.kind == "starter" then
				extra ..= " + 30 min of 2x Cash"
			end
		end
		if it.claimed then
			row(list, i, it, "✅ CLAIMED", Color3.fromRGB(60, 140, 90), false, nil, extra)
		elseif not it.ready then
			row(list, i, it, "Coming soon", W.GREY, false, nil, extra)
		else
			row(list, i, it, `Buy  R$ {it.robux}`, W.GREEN, true, function()
				RobuxR:FireServer({ action = "buyProduct", id = it.id })
			end, extra)
		end
	end
	i += 1
	local head = Instance.new("Frame")
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, -12, 0, 34)
	head.LayoutOrder = i
	head.Parent = list
	W.text(head, "😂 SOUNDS & PRANKS · the whole server hears them", UDim2.new(1, -210, 0, 26), UDim2.fromOffset(4, 4), Color3.fromRGB(255, 220, 80), Enum.TextXAlignment.Left)
	local mute = W.button(head, if Effects.pranks then "🔊 Sounds: ON" else "🔇 Sounds: OFF", UDim2.fromOffset(180, 32), UDim2.new(1, -192, 0, 1), if Effects.pranks then W.GREEN else W.GREY)
	mute.Activated:Connect(function()
		Effects.pranks = not Effects.pranks
		render()
	end)
	for _, it in pranks do
		i += 1
		local r = row(list, i, it, if it.ready then `Buy  R$ {it.robux}` else "Coming soon", if it.ready then W.GREEN else W.GREY, it.ready, function()
			RobuxR:FireServer({ action = "buyProduct", id = it.id })
		end)
		if Audio.has(it.id) then
			-- hear it first, only on your own screen
			local try = W.button(r, "▶ Listen", UDim2.fromOffset(86, 30), UDim2.new(1, -286, 0.5, -15), W.BLUE)
			try.Activated:Connect(function()
				Audio.sfx(it.id, 0.6)
			end)
		end
	end
	local layout = list:FindFirstChildOfClass("UIListLayout")
	if layout then
		list.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 12)
	end
end

function RobuxUI.init()
	local _, win = W.window("RobuxShop", "🛒 ROBUX SHOP", 660, 560, 390)
	list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -24, 1, -112)
	list.Position = UDim2.fromOffset(12, 56)
	list.BackgroundTransparency = 1
	list.ScrollBarThickness = 8
	list.Parent = win
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	W.text(win, "Paid in Robux on Roblox's own purchase window. Honest prices, no fake discounts. Scout Tokens are never sold, and nothing here makes you stronger in a match.", UDim2.new(1, -24, 0, 42), UDim2.new(0, 12, 1, -48), Color3.fromRGB(170, 175, 195))

	local open = W.hudButton("🛒 Robux", 6, Color3.fromRGB(60, 170, 90))
	open.Activated:Connect(function()
		win.Visible = not win.Visible
		if win.Visible then
			RobuxR:FireServer({ action = "state" })
			render()
		end
	end)
	Net.event("RobuxState").OnClientEvent:Connect(function(st)
		if type(st) == "table" and type(st.passes) == "table" and type(st.products) == "table" then
			state = st
			if win.Visible then
				render()
			end
		end
	end)
	-- refresh the window when passes, boosts or the starter pack change
	for _, a in { "Pass_Cash2x", "Pass_AutoCollect", "StarterPack", "Cash", "IncomePerSecond" } do
		player:GetAttributeChangedSignal(a):Connect(function()
			if win.Visible then
				RobuxR:FireServer({ action = "state" })
			end
		end)
	end
end

return RobuxUI
