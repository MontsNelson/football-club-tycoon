-- Pulls the inserted Toolbox models out of a saved test place into assets/toolbox/<area>/<Name>.rbxm, with every script removed.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local game = roblox.deserializePlace(fs.readFile(process.args[1]))
local kids = game:GetService("Workspace"):GetChildren()
local map = {
	[4]="money/MoneyStackGreen",[5]="money/MoneyStack",[6]="money/GoldPile",[7]="money/GoldPileLowPoly",
	[8]="safe/VaultSmall",[9]="safe/BankVault",
	[10]="tickets/Turnstile2",[11]="tickets/Turnstile1",[12]="tickets/TicketBoothBig",[13]="tickets/TicketBooth",
	[14]="food/PopcornBox",[15]="food/PopcornCart",[20]="food/HotDog",[21]="food/HotDogStand",[22]="food/Fries",
	[23]="food/FriesHand",[24]="food/BurgerHand",[25]="food/BurgerStand",
	[16]="drinks/SodaCupRed",[17]="drinks/SodaCupStriped",[18]="drinks/VendingBloxy",[19]="drinks/VendingSoda",[89]="drinks/EnergyCan",
	[27]="merch/Scarf",[28]="merch/ClothingRack",[29]="merch/ClothingShelf",[70]="merch/Mannequins",
	[30]="fans/FoamFinger",
	[31]="park/Fountain",[32]="park/FountainLowPoly",[33]="park/FountainPark",[34]="park/Tree",[35]="park/TreePack",
	[36]="park/StreetLamp",[37]="park/Bench",[64]="park/Bushes",
	[38]="pitch/Goal1",[39]="pitch/Goal2",[40]="pitch/CornerFlag",[88]="pitch/SoccerBall",
	[43]="lights/Floodlight1",[44]="lights/Floodlight2",
	[45]="stands/Bleachers",[46]="stands/BleachersCovered",[47]="stands/StadiumSeats",[48]="stands/SeatRow",
	[49]="locker/LockerSingle",[50]="locker/Bench",[51]="locker/Locker",
	[52]="gym/GymFull",[53]="gym/Equipment1",[54]="gym/Equipment2",
	[55]="medical/HospitalBed",[56]="medical/HeartMonitor",[57]="medical/FirstAidKit",
	[58]="cars/CarsPack1",[59]="cars/CarsPack2",[60]="cars/MuscleCar",[61]="cars/CarsPack3",[62]="cars/Bus",[63]="cars/BusesPack",
	[65]="statue/SoccerStatue",
	[72]="trophies/ChallengeCup",[74]="trophies/ChampCup",
	[75]="press/PressRoom",[76]="press/PressDesk",[77]="press/Podium",[78]="press/TvCamera",[79]="press/Microphone",
	[80]="screens/Scoreboard",[81]="screens/FootballScoreboard",
	[82]="vip/Sofa",[83]="vip/SofaLuxury",
	[84]="boots/Boot",[85]="boots/GoldenBoot",[86]="boots/Cleat",
}
local n, stripped = 0, 0
for i, path in map do
	local src = kids[i]
	assert(src, "missing child " .. i)
	local c = src:Clone()
	for _, d in c:GetDescendants() do
		if d:IsA("LuaSourceContainer") then d:Destroy(); stripped += 1 end
	end
	local dir = "assets/toolbox/" .. path:match("^(.-)/")
	fs.writeDir(dir)
	fs.writeFile("assets/toolbox/" .. path .. ".rbxm", roblox.serializeModel({ c }))
	n += 1
end
print("models", n, "scripts removed", stripped)
