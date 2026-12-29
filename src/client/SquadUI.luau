--!strict
-- Squad window: your team on the pitch (drag, or tap Move, to change it), the bench, selling, Scouting (odds + pity shown), Transfer Market, Academy timer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Lineup = require(ReplicatedStorage.Shared.Lineup)
local Look = require(ReplicatedStorage.Shared.Look)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local UI = require(script.Parent.UI)
local Effects = require(script.Parent.Effects)
local Icons = require(script.Parent.Icons)
local Widgets = require(script.Parent.Widgets)

local player = Players.LocalPlayer
local SquadR = Net.event("Squad")

local SquadUI = {}

local FONT = Enum.Font.FredokaOne
local W, H = 680, 470

local window: Frame
local pages: { [string]: Frame } = {}
local tabButtons: { [string]: TextButton } = {}
local squadHeader: TextLabel
local formationButton: TextButton
local pitch: Frame
local bench: ScrollingFrame
local benchLabel: TextLabel
local detail: Frame
local squadEmpty: TextLabel
local academyLabel: TextLabel
local tokenLabel: TextLabel
local pityLabel: TextLabel
local scoutButton: TextButton
local revealCard: Frame
local marketGrid: Frame
local marketTimer: TextLabel
local hudTokens: TextLabel

local state: any = nil

---------------------------------------------------------------- small UI helpers
local function corner(parent: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = parent
end

local function stroke(parent: Instance, thickness: number?, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2
	s.Color = color or Color3.fromRGB(20, 20, 30)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function text(parent: Instance, t: string, size: UDim2, pos: UDim2, color: Color3?, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = FONT
	l.Text = t
	l.TextScaled = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.Parent = parent
	return l
end

local function button(parent: Instance, t: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.Font = FONT
	b.Text = t
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Parent = parent
	corner(b, 10)
	return b
end

local function clear(parent: Instance)
	for _, c in parent:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function timeLeft(at: number): string
	local s = math.max(0, math.floor(at - workspace:GetServerTimeNow()))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Head and shoulders in the club's colour, with the same skin and hair as on the pitch.
local function portrait(parent: Instance, def: Config.FootballerDef, size: UDim2, pos: UDim2): boolean
	local info = Config.RarityInfo[def.rarity]
	local box = Instance.new("Frame")
	box.BackgroundTransparency = 1
	box.Size = size
	box.Position = pos
	box.Parent = parent
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.Parent = box
	local full, zero = UDim2.fromScale(1, 1), UDim2.new()
	local style, color = Look.hair(def.name)
	if not Icons.image(box, "bust", full, zero, info.color) then
		box:Destroy()
		return false
	end
	Icons.image(box, "face", full, zero, Look.skin(def.name))
	if style <= 6 then
		Icons.image(box, "hair" .. style, full, zero, color)
	end
	return true
end

-- One number for the card: what matters most for the position counts most.
local function rating(def: Config.FootballerDef): number
	local v = if def.pos == "FWD" then def.shot * 0.6 + def.pace * 0.4
		elseif def.pos == "MID" then def.pace * 0.4 + def.shot * 0.3 + def.defense * 0.3
		elseif def.pos == "DEF" then def.defense * 0.75 + def.pace * 0.25
		else def.defense
	return math.floor(v + 0.5)
end

-- A footballer card used by the market and the scout reveal.
local function card(parent: Instance, def: Config.FootballerDef, size: UDim2): Frame
	local info = Config.RarityInfo[def.rarity]
	local f = Instance.new("Frame")
	f.Size = size
	f.BackgroundColor3 = Color3.fromRGB(45, 50, 72)
	f.Parent = parent
	corner(f, 12)
	stroke(f, 3, info.color)
	local band = Instance.new("Frame")
	band.Size = UDim2.new(1, 0, 0, 22)
	band.BackgroundColor3 = info.color
	band.Parent = f
	corner(band, 10)
	text(band, string.upper(def.rarity) .. " · " .. def.pos, UDim2.new(1, -10, 1, -4), UDim2.fromOffset(5, 2), Color3.fromRGB(25, 25, 35))
	text(f, def.name, UDim2.new(1, -10, 0, 26), UDim2.fromOffset(5, 26))
	text(f, `PAC {def.pace}  SHO {def.shot}  DEF {def.defense}`, UDim2.new(1, -10, 0, 16), UDim2.fromOffset(5, 54), Color3.fromRGB(200, 205, 225))
	text(f, `+{info.bonus}% income  +{Format.cash(info.flat)}/s`, UDim2.new(1, -10, 0, 16), UDim2.fromOffset(5, 72), Color3.fromRGB(140, 255, 150))
	return f
end

---------------------------------------------------------------- pages
local chosen: number? = nil -- uid of the footballer shown in the box on the right
local moving = false -- Move was pressed: the next tap says where to
local drag: { f: any, input: InputObject, at: Vector3, ghost: ScreenGui?, card: GuiObject, onBench: boolean }? = nil
local redraw = false -- a refresh arrived while a card was being dragged
local spotFrames: { [number]: GuiObject } = {}
local benchCards: { [GuiObject]: any } = {}
local renderSquad: () -> ()

local function place(uid: number, spot: number)
	moving = false
	SquadR:FireServer({ action = "place", uid = uid, spot = spot })
end

-- Two footballers change places. On the bench there are no places, so one of them has to be in the team.
local function swap(a: any, b: any)
	if a.uid == b.uid then
		return
	elseif b.spot then
		place(a.uid, b.spot)
	elseif a.spot then
		place(b.uid, a.spot)
	end
end

local function find(uid: number?): any
	if state and uid then
		for _, f in state.squad do
			if f.uid == uid then
				return f
			end
		end
	end
	return nil
end

-- Small card: rating, position, face and name on the colour of the rarity.
local function miniCard(parent: Instance, f: any, def: Config.FootballerDef, spotPos: string?): TextButton
	local info = Config.RarityInfo[def.rarity]
	local b = button(parent, "", UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1))
	b.AutoButtonColor = false
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(info.color, info.color:Lerp(Color3.fromRGB(25, 28, 42), 0.65))
	g.Parent = b
	stroke(b, if chosen == f.uid then 3 else 1.5, if chosen == f.uid then Color3.fromRGB(255, 235, 90) else Color3.fromRGB(20, 20, 30))
	local face = portrait(b, def, UDim2.fromScale(0.7, 0.7), UDim2.fromScale(0.34, 0.06))
	local r = text(b, tostring(rating(def)), UDim2.fromScale(if face then 0.36 else 0.8, if face then 0.28 else 0.44), UDim2.fromScale(if face then 0.05 else 0.1, 0.05))
	r.TextStrokeTransparency = 0.3
	-- orange = not playing in the position that suits them
	local off = spotPos ~= nil and spotPos ~= def.pos
	local p = text(b, def.pos, UDim2.fromScale(if face then 0.36 else 0.8, 0.2), UDim2.fromScale(if face then 0.05 else 0.1, if face then 0.34 else 0.5), if off then Color3.fromRGB(255, 170, 60) else Color3.new(1, 1, 1))
	p.TextStrokeTransparency = 0.3
	local band = Instance.new("Frame")
	band.BorderSizePixel = 0
	band.BackgroundColor3 = Color3.fromRGB(22, 25, 38)
	band.Size = UDim2.fromScale(1, 0.27)
	band.Position = UDim2.fromScale(0, 0.73)
	band.Parent = b
	corner(band, 8)
	text(band, string.match(def.name, "%S+$") or def.name, UDim2.new(1, -6, 1, -2), UDim2.fromOffset(3, 1))

	b.Activated:Connect(function()
		local me = find(chosen)
		if moving and me and me.uid ~= f.uid then
			swap(me, f)
			moving = false
		else
			moving = false
			chosen = f.uid
		end
		renderSquad()
	end)
	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			drag = { f = f, input = input, at = input.Position, card = b, onBench = f.spot == nil }
		end
	end)
	return b
end

local function renderDetail()
	clear(detail)
	local f = find(chosen)
	local def = f and Config.FootballerById[f.id]
	if not f or not def then
		text(detail, "Drag a card to change your team, or tap one to see it.", UDim2.new(1, -20, 0, 50), UDim2.new(0, 10, 0.5, -25), Color3.fromRGB(190, 196, 215))
		return
	end
	local info = Config.RarityInfo[def.rarity]
	text(detail, def.name, UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 6), info.color, Enum.TextXAlignment.Left)
	text(detail, `{def.rarity} · {def.pos} · PAC {def.pace}  SHO {def.shot}  DEF {def.defense}`, UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 32), Color3.fromRGB(205, 210, 228), Enum.TextXAlignment.Left)
	text(detail, `+{info.bonus}% income  +{Format.cash(info.flat)}/s`, UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 50), Color3.fromRGB(140, 255, 150), Enum.TextXAlignment.Left)
	local move = button(detail, if moving then "Tap where..." else "Move", UDim2.new(0.5, -12, 0, 32), UDim2.new(0, 8, 1, -40), if moving then Color3.fromRGB(200, 150, 40) else Color3.fromRGB(90, 110, 200))
	move.Activated:Connect(function()
		moving = not moving
		renderDetail()
	end)
	local label = `Sell {Format.cash(f.sell)}`
	local sell = button(detail, label, UDim2.new(0.5, -12, 0, 32), UDim2.new(0.5, 4, 1, -40), Color3.fromRGB(200, 90, 80))
	local armed = false
	sell.Activated:Connect(function()
		if not armed then
			armed = true
			sell.Text = "Sure? Tap again"
			task.delay(2.5, function()
				if sell.Parent then
					armed = false
					sell.Text = label
				end
			end)
		else
			chosen = nil
			SquadR:FireServer({ action = "sell", uid = f.uid })
		end
	end)
end

renderSquad = function()
	if not state then
		return
	end
	if drag and drag.ghost then
		redraw = true
		return
	end
	redraw = false
	local bonus, flat = 0, 0
	for _, f in state.squad do
		local def = Config.FootballerById[f.id]
		if def then
			bonus += Config.RarityInfo[def.rarity].bonus
			flat += Config.RarityInfo[def.rarity].flat
		end
	end
	squadHeader.Text = `Squad {#state.squad}/{state.slots}  ·  +{bonus}% income  +{Format.cash(flat)}/s`
	local form = Lineup.Formations[state.formation or 1] or Lineup.Formations[1]
	formationButton.Text = form.name
	squadEmpty.Visible = #state.squad == 0

	-- the team on its spots
	for _, sf in spotFrames do
		sf:Destroy()
	end
	spotFrames = {}
	benchCards = {}
	local rowY = { GK = 0.87, DEF = 0.635, MID = 0.385, FWD = 0.135 }
	for si, spot in form.spots do
		local slot = Instance.new("TextButton")
		slot.Text = ""
		slot.AutoButtonColor = false
		slot.AnchorPoint = Vector2.new(0.5, 0.5)
		slot.Size = UDim2.new(0, 60, 0.235, 0)
		slot.Position = UDim2.fromScale(0.5 + (spot[1] :: number) / 17 * 0.4, rowY[spot[3] :: string])
		slot.BackgroundColor3 = Color3.fromRGB(15, 60, 30)
		slot.BackgroundTransparency = 0.5
		slot.Parent = pitch
		corner(slot, 10)
		spotFrames[si] = slot
		local here: any = nil
		for _, f in state.squad do
			if f.spot == si then
				here = f
			end
		end
		local def = here and Config.FootballerById[here.id]
		if def then
			slot.BackgroundTransparency = 1
			miniCard(slot, here, def, spot[3] :: string)
		else
			text(slot, spot[3] :: string, UDim2.fromScale(0.8, 0.4), UDim2.fromScale(0.1, 0.3), Color3.fromRGB(170, 225, 180))
			slot.Activated:Connect(function()
				if moving and chosen then
					place(chosen, si)
				end
			end)
		end
	end

	-- everyone else, best first
	clear(bench)
	local rest = {}
	for _, f in state.squad do
		if not f.spot and Config.FootballerById[f.id] then
			table.insert(rest, f)
		end
	end
	table.sort(rest, function(a, b)
		return rating(Config.FootballerById[a.id]) > rating(Config.FootballerById[b.id])
	end)
	benchLabel.Text = `BENCH · {#rest}`
	for i, f in rest do
		local c = miniCard(bench, f, Config.FootballerById[f.id], nil)
		c.LayoutOrder = i
		benchCards[c] = f
	end
	bench.CanvasSize = UDim2.fromOffset(0, math.ceil(#rest / 4) * 80 + 6)
	renderDetail()
end

-- Dragging: a copy of the card follows the finger or mouse; letting go over a spot or a card swaps them.
local function inside(g: GuiObject, p: Vector3): boolean
	local a, z = g.AbsolutePosition, g.AbsoluteSize
	return p.X >= a.X and p.X <= a.X + z.X and p.Y >= a.Y and p.Y <= a.Y + z.Y
end
local function dragInput()
	UserInputService.InputChanged:Connect(function(input)
		local d = drag
		if not d then
			return
		end
		local touch = d.input.UserInputType == Enum.UserInputType.Touch
		if (touch and input ~= d.input) or (not touch and input.UserInputType ~= Enum.UserInputType.MouseMovement) then
			return
		end
		local delta = input.Position - d.at
		if not d.ghost then
			if delta.Magnitude < 10 or not d.card.Parent then
				return
			end
			if touch and d.onBench and math.abs(delta.Y) > math.abs(delta.X) then
				drag = nil -- scrolling the bench, not dragging
				return
			end
			local g = Instance.new("ScreenGui")
			g.Name = "SquadDrag"
			g.DisplayOrder = 20
			g.ResetOnSpawn = false
			local copy = d.card:Clone() :: GuiObject
			copy.Size = UDim2.fromOffset(d.card.AbsoluteSize.X * 1.12, d.card.AbsoluteSize.Y * 1.12)
			copy.AnchorPoint = Vector2.new(0.5, 0.5)
			copy.Name = "Card"
			copy.Active = false
			copy.Parent = g
			g.Parent = player:WaitForChild("PlayerGui")
			d.ghost = g
			bench.ScrollingEnabled = false
			chosen = d.f.uid
			moving = false
		end
		local card = (d.ghost :: ScreenGui):FindFirstChild("Card") :: GuiObject?
		if card then
			card.Position = UDim2.fromOffset(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local d = drag
		if not d or (input ~= d.input and input.UserInputType ~= Enum.UserInputType.MouseButton1) then
			return
		end
		drag = nil
		bench.ScrollingEnabled = true
		if not d.ghost then
			return -- a tap
		end
		d.ghost:Destroy()
		if window.Visible then
			for si, sf in spotFrames do
				if inside(sf, input.Position) then
					if d.f.spot ~= si then
						place(d.f.uid, si)
					end
					renderSquad()
					return
				end
			end
			if inside(bench, input.Position) then
				for c, f in benchCards do
					if inside(c, input.Position) then
						swap(d.f, f)
						break
					end
				end
			end
		end
		renderSquad()
	end)
end

local function renderScout()
	if not state then
		return
	end
	tokenLabel.Text = `You have {state.tokens} 🎟️ Scout Tokens`
	local left = Config.PityEvery - state.pity
	pityLabel.Text = if left <= 1 then "⭐ Next scout: EPIC or better guaranteed!" else `Epic or better guaranteed within {left} scouts`
	scoutButton.Text = `SCOUT  ({Config.ScoutCost} 🎟️)`
	scoutButton.BackgroundColor3 = if state.tokens >= Config.ScoutCost then Color3.fromRGB(70, 200, 100) else Color3.fromRGB(110, 115, 135)
end

local function renderMarket()
	if not state then
		return
	end
	clear(marketGrid)
	for i, l in state.market do
		local def = Config.FootballerById[l.id]
		if def then
			local c = card(marketGrid, def, UDim2.fromOffset(132, 150))
			c.LayoutOrder = i
			text(c, Format.cash(l.price), UDim2.new(1, -10, 0, 20), UDim2.fromOffset(5, 92), Color3.fromRGB(255, 220, 90))
			portrait(c, def, UDim2.fromOffset(44, 44), UDim2.new(0.5, -22, 0, 112))
			if l.bought then
				button(c, "SIGNED ✔", UDim2.new(1, -16, 0, 28), UDim2.new(0, 8, 1, -34), Color3.fromRGB(90, 95, 115)).AutoButtonColor = false
			else
				local cash = player:GetAttribute("Cash")
				local can = type(cash) == "number" and cash >= l.price
				local b = button(c, "SIGN", UDim2.new(1, -16, 0, 28), UDim2.new(0, 8, 1, -34), if can then Color3.fromRGB(70, 200, 100) else Color3.fromRGB(200, 90, 80))
				b.Activated:Connect(function()
					SquadR:FireServer({ action = "buy", id = l.id })
				end)
			end
		end
	end
end

local function renderAll()
	renderSquad()
	renderScout()
	renderMarket()
end

local function showReveal(reveal: any)
	local def = Config.FootballerById[reveal.id]
	if not def then
		return
	end
	clear(revealCard)
	local c = card(revealCard, def, UDim2.fromScale(1, 1))
	portrait(c, def, UDim2.fromOffset(74, 74), UDim2.new(0.5, -37, 0, 92))
	c.Size = UDim2.fromScale(0.1, 0.1)
	c.AnchorPoint = Vector2.new(0.5, 0.5)
	c.Position = UDim2.fromScale(0.5, 0.5)
	TweenService:Create(c, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1, 1) }):Play()
	local info = Config.RarityInfo[def.rarity]
	if def.rarity == "Epic" or def.rarity == "Legendary" then
		UI.bigText(string.upper(def.rarity) .. "!", info.color, 1.6)
		Effects.celebrate()
	end
	if reveal.guaranteed then
		UI.toast("⭐ Guaranteed Epic+ scout!", "info")
	end
end

local function showPage(name: string)
	for n, p in pages do
		p.Visible = n == name
		tabButtons[n].BackgroundColor3 = if n == name then Color3.fromRGB(90, 110, 200) else Color3.fromRGB(60, 65, 90)
	end
end

---------------------------------------------------------------- build
function SquadUI.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Squad"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.Parent = player:WaitForChild("PlayerGui")

	window = Instance.new("Frame")
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(W, H)
	window.BackgroundColor3 = Color3.fromRGB(32, 36, 54)
	window.Visible = false
	window.Parent = gui
	corner(window, 18)
	stroke(window, 3)
	Widgets.fit(gui, window, W, H, 400)

	local closeB = button(window, "X", UDim2.fromOffset(40, 40), UDim2.new(1, -50, 0, 10), Color3.fromRGB(200, 80, 80))
	closeB.Activated:Connect(function()
		window.Visible = false
	end)

	for i, name in { "SQUAD", "SCOUT", "MARKET" } do
		local b = button(window, name, UDim2.fromOffset(140, 40), UDim2.fromOffset(14 + (i - 1) * 150, 10), Color3.fromRGB(60, 65, 90))
		tabButtons[name] = b
		local page = Instance.new("Frame")
		page.BackgroundTransparency = 1
		page.Size = UDim2.new(1, -28, 1, -66)
		page.Position = UDim2.fromOffset(14, 58)
		page.Visible = false
		page.Parent = window
		pages[name] = page
		b.Activated:Connect(function()
			showPage(name)
			SquadR:FireServer({ action = "state" })
		end)
	end

	-- SQUAD page
	local sp = pages.SQUAD
	squadHeader = text(sp, "Squad", UDim2.new(1, -254, 0, 28), UDim2.fromOffset(0, 0), Color3.fromRGB(255, 220, 80), Enum.TextXAlignment.Left)
	formationButton = button(sp, "4-4-2", UDim2.fromOffset(110, 28), UDim2.new(1, -110, 0, 0), Color3.fromRGB(60, 140, 90))
	formationButton.Activated:Connect(function()
		local cur = if state then state.formation or 1 else 1
		SquadR:FireServer({ action = "formation", index = cur % #Lineup.Formations + 1 })
	end)
	local auto = button(sp, "Best team", UDim2.fromOffset(120, 28), UDim2.new(1, -236, 0, 0), Color3.fromRGB(90, 110, 200))
	auto.Activated:Connect(function()
		SquadR:FireServer({ action = "auto" })
	end)

	pitch = Instance.new("Frame")
	pitch.Size = UDim2.new(0, 380, 1, -64)
	pitch.Position = UDim2.fromOffset(0, 34)
	pitch.BackgroundColor3 = Color3.fromRGB(46, 140, 70)
	pitch.ClipsDescendants = true
	pitch.Parent = sp
	corner(pitch, 12)
	for i = 0, 3 do -- mown stripes
		local st = Instance.new("Frame")
		st.BorderSizePixel = 0
		st.BackgroundColor3 = Color3.fromRGB(54, 154, 79)
		st.Size = UDim2.fromScale(1, 0.125)
		st.Position = UDim2.fromScale(0, i * 0.25)
		st.Parent = pitch
	end
	local function line(size: UDim2, pos: UDim2, round: boolean?)
		local l = Instance.new("Frame")
		l.BackgroundTransparency = 1
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Size = size
		l.Position = pos
		l.Parent = pitch
		local st = Instance.new("UIStroke")
		st.Color = Color3.new(1, 1, 1)
		st.Transparency = 0.55
		st.Thickness = 2
		st.Parent = l
		if round then
			corner(l, 100)
		end
	end
	line(UDim2.new(1, -14, 1, -14), UDim2.fromScale(0.5, 0.5))
	line(UDim2.new(1, -14, 0, 0), UDim2.fromScale(0.5, 0.26))
	line(UDim2.fromOffset(84, 84), UDim2.fromScale(0.5, 0.26), true)
	line(UDim2.new(0.52, 0, 0.24, 0), UDim2.new(0.5, 0, 0.88, -7))

	detail = Instance.new("Frame")
	detail.Size = UDim2.new(1, -390, 0, 114)
	detail.Position = UDim2.fromOffset(390, 34)
	detail.BackgroundColor3 = Color3.fromRGB(45, 50, 72)
	detail.Parent = sp
	corner(detail, 12)
	benchLabel = text(sp, "BENCH", UDim2.new(1, -390, 0, 20), UDim2.fromOffset(390, 152), Color3.fromRGB(255, 220, 80), Enum.TextXAlignment.Left)
	bench = Instance.new("ScrollingFrame")
	bench.Size = UDim2.new(1, -390, 1, -206)
	bench.Position = UDim2.fromOffset(390, 176)
	bench.BackgroundTransparency = 1
	bench.BorderSizePixel = 0
	bench.ScrollBarThickness = 6
	bench.CanvasSize = UDim2.new()
	bench.Parent = sp
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(57, 74)
	g.CellPadding = UDim2.fromOffset(6, 6)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = bench
	local bp = Instance.new("UIPadding")
	bp.PaddingLeft = UDim.new(0, 3)
	bp.PaddingTop = UDim.new(0, 3)
	bp.Parent = bench
	dragInput()
	squadEmpty = text(sp, "No footballers yet! Scout one with your 🎟️ tokens or sign one in the Market.", UDim2.fromOffset(300, 60), UDim2.new(0, 40, 0.5, -30), Color3.fromRGB(255, 255, 255))
	squadEmpty.ZIndex = 5
	squadEmpty.Visible = false
	academyLabel = text(sp, "", UDim2.new(1, 0, 0, 26), UDim2.new(0, 0, 1, -28), Color3.fromRGB(180, 220, 255))

	-- SCOUT page
	local sc = pages.SCOUT
	tokenLabel = text(sc, "", UDim2.new(0.5, -10, 0, 30), UDim2.fromOffset(0, 0), Color3.fromRGB(255, 220, 80))
	scoutButton = button(sc, "SCOUT", UDim2.new(0.5, -10, 0, 60), UDim2.fromOffset(0, 40), Color3.fromRGB(70, 200, 100))
	stroke(scoutButton, 2)
	scoutButton.Activated:Connect(function()
		SquadR:FireServer({ action = "scout" })
	end)
	pityLabel = text(sc, "", UDim2.new(0.5, -10, 0, 22), UDim2.fromOffset(0, 108), Color3.fromRGB(255, 200, 120))
	text(sc, "ODDS", UDim2.new(0.5, -10, 0, 24), UDim2.fromOffset(0, 140), Color3.fromRGB(220, 225, 240))
	for i, r in Config.Rarities do
		local info = Config.RarityInfo[r]
		local row = text(sc, `{r}  —  {info.odds}%`, UDim2.new(0.5, -10, 0, 24), UDim2.fromOffset(0, 140 + i * 28), info.color)
		row.TextXAlignment = Enum.TextXAlignment.Center
	end
	text(sc, "Tokens are earned by playing matches (win 3, draw 2, loss 1).", UDim2.new(1, 0, 0, 20), UDim2.new(0, 0, 1, -22), Color3.fromRGB(170, 175, 195))
	revealCard = Instance.new("Frame")
	revealCard.BackgroundTransparency = 1
	revealCard.Size = UDim2.fromOffset(220, 170)
	revealCard.Position = UDim2.new(0.5, 30, 0, 40)
	revealCard.Parent = sc

	-- MARKET page
	local mk = pages.MARKET
	marketTimer = text(mk, "", UDim2.new(1, 0, 0, 26), UDim2.fromOffset(0, 0), Color3.fromRGB(255, 220, 80))
	marketGrid = Instance.new("Frame")
	marketGrid.BackgroundTransparency = 1
	marketGrid.Size = UDim2.new(1, 0, 1, -60)
	marketGrid.Position = UDim2.fromOffset(0, 36)
	marketGrid.Parent = mk
	local mg = Instance.new("UIGridLayout")
	mg.CellSize = UDim2.fromOffset(136, 190)
	mg.CellPadding = UDim2.fromOffset(6, 6)
	mg.SortOrder = Enum.SortOrder.LayoutOrder
	mg.HorizontalAlignment = Enum.HorizontalAlignment.Center
	mg.Parent = marketGrid
	text(mk, "Buy exactly the player you see — no luck involved. New players every 10 minutes.", UDim2.new(1, 0, 0, 20), UDim2.new(0, 0, 1, -22), Color3.fromRGB(170, 175, 195))

	-- HUD: squad button + token counter
	local hud = player.PlayerGui:WaitForChild("HUD")
	local open = button(hud, "⚽ Squad", UDim2.fromOffset(96, 36), UDim2.new(0, 10, 0.45, 44), Color3.fromRGB(70, 170, 90))
	stroke(open, 2)
	open:SetAttribute("HudMenu", true)
	open.Activated:Connect(function()
		if window.Visible then
			window.Visible = false
			return
		end
		window.Visible = true
		showPage("SQUAD")
		SquadR:FireServer({ action = "state" })
	end)
	hudTokens = text(hud, "🎟️ 0", UDim2.fromOffset(96, 28), UDim2.new(0, 10, 0.45, 86), Color3.fromRGB(255, 220, 90))
	hudTokens.Name = "Tokens"
	hudTokens.BackgroundTransparency = 0.25
	hudTokens:SetAttribute("HudMenu", true)
	hudTokens.BackgroundColor3 = Color3.fromRGB(30, 32, 48)
	corner(hudTokens, 8)
	stroke(hudTokens, 1.5)
	-- token count comes straight from the synced attribute (updates after matches too)
	local function onTokens()
		local t = player:GetAttribute("Tokens")
		hudTokens.Text = `🎟️ {if type(t) == "number" then t else 0}`
		if window.Visible then
			SquadR:FireServer({ action = "state" })
		end
	end
	player:GetAttributeChangedSignal("Tokens"):Connect(onTokens)
	onTokens()

	Net.event("SquadState").OnClientEvent:Connect(function(st)
		if type(st) ~= "table" then
			return
		end
		state = st
		renderAll()
		if type(st.reveal) == "table" then
			if st.reveal.welcome then
				-- welcome pack: open the squad window on the reveal once the club creator is closed
				task.spawn(function()
					local pg = player:WaitForChild("PlayerGui")
					for _ = 1, 600 do
						local cc = pg:FindFirstChild("ClubCreator")
						local busy = false
						if cc then
							for _, ch in cc:GetChildren() do
								if ch:IsA("GuiObject") and ch.Visible then
									busy = true
								end
							end
						end
						if not busy then
							break
						end
						task.wait(0.5)
					end
					window.Visible = true
					showPage("SCOUT")
					showReveal(st.reveal)
				end)
			else
				showReveal(st.reveal)
			end
		end
	end)

	-- timers
	task.spawn(function()
		while true do
			task.wait(1)
			if state then
				marketTimer.Text = `🔁 New players in {timeLeft(state.marketEndsAt)}`
				if not state.academyBuilt then
					academyLabel.Text = "🎓 Build the Youth Academy to train a free player every 10 minutes"
				elseif state.academyAt == 0 then
					academyLabel.Text = "🎓 Academy is starting..."
				elseif #state.squad >= state.slots and workspace:GetServerTimeNow() >= state.academyAt then
					academyLabel.Text = "🎓 Academy player ready — free a squad slot to welcome them!"
				else
					academyLabel.Text = `🎓 Next Academy player in {timeLeft(state.academyAt)}`
				end
				if workspace:GetServerTimeNow() >= state.marketEndsAt + 1 then
					state.marketEndsAt += 99999 -- ask once
					SquadR:FireServer({ action = "state" })
				end
			end
		end
	end)
	SquadR:FireServer({ action = "state" })
end

return SquadUI
