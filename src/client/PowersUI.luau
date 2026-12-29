--!strict
-- Powers window: buy (Cash), upgrade (Cash) and equip football powers.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Icons = require(script.Parent.Icons)
local W = require(script.Parent.Widgets)

local player = Players.LocalPlayer
local PowersR = Net.event("Powers")

local PowersUI = {}

local list: ScrollingFrame

local function levels(): { [string]: number }
	local raw = player:GetAttribute("PowerLevels")
	if type(raw) == "string" then
		local ok, t = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and type(t) == "table" then
			return t
		end
	end
	return { FireShot = 1 }
end

local function num(name: string): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local function render()
	W.clear(list)
	local lv = levels()
	local equipped = player:GetAttribute("Equipped")
	local defs = {}
	for _, d in Config.Powers do
		table.insert(defs, d)
	end
	table.sort(defs, function(a, b)
		return a.order < b.order
	end)
	for i, def in defs do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -12, 0, 78)
		row.BackgroundColor3 = W.PANEL
		row.LayoutOrder = i
		row.Parent = list
		W.corner(row, 12)
		local level = lv[def.id]
		if equipped == def.id then
			W.stroke(row, 3, Color3.fromRGB(255, 200, 60))
		end
		if not Icons.image(row, "p_" .. def.id, UDim2.fromOffset(66, 66), UDim2.fromOffset(2, 6)) then
			W.text(row, def.icon, UDim2.fromOffset(56, 56), UDim2.fromOffset(8, 11))
		end
		W.text(row, def.name .. (if level then `  · Lv {level}/{def.maxLevel}` else ""), UDim2.new(1, -250, 0, 26), UDim2.fromOffset(70, 8), Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
		local cd = Config.powerCooldown(def.id, level or 1)
		W.text(row, `{def.desc}  ({cd}s cooldown)`, UDim2.new(1, -250, 0, 36), UDim2.fromOffset(70, 36), Color3.fromRGB(200, 205, 225), Enum.TextXAlignment.Left)
		local bx = UDim2.new(1, -172, 0, 8)
		local bsize = UDim2.fromOffset(160, 28)
		if not level then
			local okTrophies = num("Trophies") >= def.unlockTrophies
			local okCash = num("Cash") >= def.unlockCash
			local b = W.button(row, `Buy {Format.cash(def.unlockCash)}`, bsize, bx, if okTrophies and okCash then W.GREEN else W.GREY)
			W.text(row, if def.unlockTrophies > 0 then `needs {def.unlockTrophies} 🏆` else "or at your club", UDim2.fromOffset(160, 24), UDim2.new(1, -172, 0, 42), if okTrophies then Color3.fromRGB(140, 255, 150) else Color3.fromRGB(255, 150, 140))
			b.Activated:Connect(function()
				PowersR:FireServer({ action = "unlock", id = def.id })
			end)
		else
			if equipped == def.id then
				W.button(row, "EQUIPPED", bsize, bx, Color3.fromRGB(200, 150, 40)).AutoButtonColor = false
			else
				local e = W.button(row, "Equip", bsize, bx, W.BLUE)
				e.Activated:Connect(function()
					PowersR:FireServer({ action = "equip", id = def.id })
				end)
			end
			if level < def.maxLevel then
				local cost = Config.powerUpgradeCost(def.id, level)
				local u = W.button(row, `Upgrade {Format.cash(cost)}`, bsize, UDim2.new(1, -172, 0, 42), if num("Cash") >= cost then W.GREEN else W.GREY)
				u.Activated:Connect(function()
					PowersR:FireServer({ action = "upgrade", id = def.id })
				end)
			else
				W.text(row, "MAX LEVEL ⭐", UDim2.fromOffset(160, 24), UDim2.new(1, -172, 0, 44), Color3.fromRGB(255, 220, 80))
			end
		end
	end
	local grid = list:FindFirstChildOfClass("UIListLayout")
	if grid then
		list.CanvasSize = UDim2.fromOffset(0, grid.AbsoluteContentSize.Y + 10)
	end
end

function PowersUI.init()
	local _, win = W.window("Powers", "⚡ FOOTBALL POWERS", 600, 460, 380)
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
	W.text(win, "Equip one power and press F (or the power button) in a match.", UDim2.new(1, -24, 0, 22), UDim2.new(0, 12, 1, -32), Color3.fromRGB(170, 175, 195))

	-- the power objects at the clubs turn slowly (only on this screen, only when close)
	local turned = 0
	RunService.Heartbeat:Connect(function(dt)
		turned += dt
		if turned < 1 / 30 then
			return
		end
		local step = CFrame.Angles(0, turned * 1.2, 0)
		turned = 0
		local eye = workspace.CurrentCamera.CFrame.Position
		for _, m in CollectionService:GetTagged("PowerObject") do
			local core = m:IsA("Model") and m.PrimaryPart
			if core and (core.Position - eye).Magnitude < 90 then
				(m :: Model):PivotTo((m :: Model):GetPivot() * step)
			end
		end
	end)

	local open = W.hudButton("⚡ Powers", 3, Color3.fromRGB(200, 120, 40))
	open.Activated:Connect(function()
		win.Visible = not win.Visible
		if win.Visible then
			render()
		end
	end)
	for _, attr in { "PowerLevels", "Equipped", "Trophies" } do
		player:GetAttributeChangedSignal(attr):Connect(function()
			if win.Visible then
				render()
			end
		end)
	end
end

return PowersUI
