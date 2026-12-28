--!strict
-- Club reset ("rebirth"): start the club again and earn more forever.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local W = require(script.Parent.Widgets)

local player = Players.LocalPlayer
local RebirthR = Net.event("Rebirth")

local RebirthUI = {}

function RebirthUI.init()
	local _, win = W.window("Rebirth", "🔁 CLUB RESET", 520, 350, 350)
	local gold, soft = Color3.fromRGB(255, 220, 80), Color3.fromRGB(200, 205, 225)
	local nowText = W.text(win, "", UDim2.new(1, -40, 0, 34), UDim2.fromOffset(20, 60), gold)
	W.text(win, "YOU START AGAIN: buildings, stadium levels, coins and what is in the Club Safe.", UDim2.new(1, -40, 0, 44), UDim2.fromOffset(20, 104), Color3.fromRGB(255, 160, 150))
	W.text(win, "YOU KEEP: footballers, tokens, trophies, powers, boots, kits, season and anything bought with Robux.", UDim2.new(1, -40, 0, 44), UDim2.fromOffset(20, 156), Color3.fromRGB(150, 240, 160))
	local need = W.text(win, "", UDim2.new(1, -40, 0, 26), UDim2.fromOffset(20, 212), soft)
	local go = W.button(win, "", UDim2.fromOffset(300, 54), UDim2.new(0.5, -150, 1, -76), W.GREEN)

	local function num(a: string): number
		local v = player:GetAttribute(a)
		return if type(v) == "number" then v else 0
	end
	local armedAt = -10
	local function render()
		local n = num("Rebirths")
		local full = n >= Config.Rebirth.max
		local can = player:GetAttribute("CanRebirth") == true and not full
		nowText.Text = if full
			then `Club income x{Config.rebirthMult(n)}: the maximum! 👑`
			else `Club income: x{Config.rebirthMult(n)}  ➜  x{Config.rebirthMult(n + 1)} forever`
		need.Text = if full then `{n} resets done` elseif can then `Reset {n + 1} of {Config.Rebirth.max}: ready!` else "Build Stadium Finish to unlock the reset"
		go.Text = if full then "MAX" elseif not can then "🔒 Not yet" elseif os.clock() - armedAt < 4 then "SURE? TAP AGAIN" else "RESET MY CLUB"
		go.BackgroundColor3 = if not can then W.GREY elseif os.clock() - armedAt < 4 then W.RED else W.GREEN
		go.AutoButtonColor = can
	end
	go.Activated:Connect(function()
		if player:GetAttribute("CanRebirth") ~= true or num("Rebirths") >= Config.Rebirth.max then
			return
		end
		if os.clock() - armedAt < 4 then
			armedAt = -10
			win.Visible = false
			RebirthR:FireServer()
		else
			armedAt = os.clock()
			task.delay(4.1, render)
		end
		render()
	end)
	for _, a in { "Rebirths", "CanRebirth" } do
		player:GetAttributeChangedSignal(a):Connect(render)
	end
	render()

	-- on the right, under Quests: the left column is full
	local hud = player.PlayerGui:WaitForChild("HUD")
	local open = W.button(hud, "🔁 Reset", UDim2.fromOffset(110, 36), UDim2.new(1, -120, 0, 92), Color3.fromRGB(200, 90, 60))
	W.stroke(open, 2)
	open:SetAttribute("HudMenu", true)
	open.Activated:Connect(function()
		win.Visible = not win.Visible
		render()
	end)
end

return RebirthUI
