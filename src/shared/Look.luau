--!strict
-- What a footballer looks like, from the name: the same name always gets the same skin and hair, both on the
-- pitch (Rigs) and on the cards (SquadUI).

local Look = {}

Look.Skins = {
	Color3.fromRGB(255, 220, 180), Color3.fromRGB(230, 180, 140), Color3.fromRGB(190, 130, 90),
	Color3.fromRGB(140, 90, 60), Color3.fromRGB(95, 60, 40),
}
Look.HairColors = {
	Color3.fromRGB(35, 25, 20), Color3.fromRGB(70, 42, 25), Color3.fromRGB(120, 75, 35),
	Color3.fromRGB(225, 180, 90), Color3.fromRGB(165, 65, 30), Color3.fromRGB(20, 20, 25),
}
Look.HairStyles = 7 -- short, quiff, afro, mohawk, ponytail, long, bald (same order as Rigs)

local function hash(text: string): number
	local h = 7
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 1000003
	end
	return h
end

function Look.hair(name: string): (number, Color3)
	local h = hash(name)
	return h % Look.HairStyles + 1, Look.HairColors[h // 7 % #Look.HairColors + 1]
end

function Look.skin(name: string): Color3
	return Look.Skins[hash(name) // 43 % #Look.Skins + 1]
end

return Look
