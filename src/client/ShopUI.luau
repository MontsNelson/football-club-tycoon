--!strict
-- Window for the NPC shops on your plot (Gym, Burger Stand, Fan Shop).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local W = require(script.Parent.Widgets)

local player = Players.LocalPlayer
local ShopR = Net.event("Shop")

local ShopUI = {}

function ShopUI.init()
	local _, win = W.window("NpcShop", "SHOP", 560, 400, 386)
	local title = win:FindFirstChildOfClass("TextLabel") :: TextLabel
	local greeting = W.text(win, "", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 52), Color3.fromRGB(200, 205, 225))
	local list = Instance.new("Frame")
	list.Size = UDim2.new(1, -24, 1, -92)
	list.Position = UDim2.fromOffset(12, 80)
	list.BackgroundTransparency = 1
	list.Parent = win
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local current: any = nil
	local function render()
		W.clear(list)
		if not current then
			return
		end
		title.Text = current.title
		greeting.Text = current.greeting
		for i, it in current.items do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 92)
			row.BackgroundColor3 = W.PANEL
			row.LayoutOrder = i
			row.Parent = list
			W.corner(row, 12)
			W.text(row, it.icon, UDim2.fromOffset(56, 56), UDim2.fromOffset(8, 18))
			W.text(row, it.name, UDim2.new(1, -250, 0, 28), UDim2.fromOffset(72, 10), Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
			local extra = if it.kind == "boost" and it.left > 0 then `  ✅ {it.left} match(es) left` else ""
			W.text(row, it.desc .. extra, UDim2.new(1, -250, 0, 40), UDim2.fromOffset(72, 40), Color3.fromRGB(200, 205, 225), Enum.TextXAlignment.Left)
			local size, pos = UDim2.fromOffset(160, 34), UDim2.new(1, -172, 0.5, -17)
			if it.kind == "wear" and it.owned then
				local b = W.button(row, if it.worn then "Take off" else "Wear", size, pos, if it.worn then W.GREY else W.BLUE)
				b.Activated:Connect(function()
					ShopR:FireServer({ action = "wear", shop = current.shop, id = it.id })
				end)
			else
				local cash = player:GetAttribute("Cash")
				local ok = type(cash) == "number" and cash >= it.price
				local b = W.button(row, `Buy {Format.cash(it.price)}`, size, pos, if ok then W.GREEN else W.GREY)
				b.Activated:Connect(function()
					ShopR:FireServer({ action = "buy", shop = current.shop, id = it.id })
				end)
			end
		end
	end

	Net.event("ShopOpen").OnClientEvent:Connect(function(st)
		if type(st) ~= "table" or type(st.items) ~= "table" then
			return
		end
		current = st
		render()
		win.Visible = true
	end)
	player:GetAttributeChangedSignal("Cash"):Connect(function()
		if win.Visible then
			render()
		end
	end)
	-- close when you walk away
	task.spawn(function()
		while true do
			task.wait(0.5)
			if win.Visible then
				local near = true
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and current and typeof(current.pos) == "Vector3" then
					near = (current.pos - root.Position).Magnitude < 18
				end
				if not near then
					win.Visible = false
				end
			end
		end
	end)
end

return ShopUI
