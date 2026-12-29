--!strict
-- Music and sound effects (2D) using Roblox's AudioPlayer objects.
-- Club playlist on your plot, an energetic playlist plus stadium crowd in matches,
-- and kick / whistle / goal cheer effects. All tracks are free Creator Store audio (see Config.Audio).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)

local A = Config.Audio
local player = Players.LocalPlayer

local Audio = {}

local speakers: AudioDeviceOutput
local music: AudioPlayer
local crowd: AudioPlayer
local sfxPlayers: { [string]: AudioPlayer } = {}
local playlist: { { id: string, name: string } } = A.ClubTracks
local index = 1
local inMatch = false
local trackStartedAt = 0
local gen = 0

local function play2d(parent: Instance, name: string, id: string, looped: boolean, volume: number): AudioPlayer
	local ap = Instance.new("AudioPlayer")
	ap.Name = name
	ap.Asset = `rbxassetid://{id}`
	ap.Looping = looped
	ap.Volume = volume
	local wire = Instance.new("Wire")
	wire.Name = "Wire"
	wire.SourceInstance = ap
	wire.TargetInstance = speakers
	wire.Parent = ap
	ap.Parent = parent
	return ap
end

local function startTrack()
	if #playlist == 0 then
		return
	end
	local t = playlist[index]
	music.Asset = `rbxassetid://{t.id}`
	music.TimePosition = 0
	music:Play()
	trackStartedAt = os.clock()
end

local function nextTrack()
	if #playlist == 0 then
		return
	end
	index = index % #playlist + 1
	startTrack()
end

local function fade(target: AudioPlayer, volume: number, time: number)
	TweenService:Create(target, TweenInfo.new(time), { Volume = volume }):Play()
end

-- Play a one-shot sound: "Kick", "Whistle" or "Cheer".
function Audio.sfx(kind: string, volume: number?)
	local ap = sfxPlayers[kind]
	if not ap then
		return
	end
	ap.Volume = volume or A.SfxVolume
	ap.TimePosition = 0
	ap:Play()
end

function Audio.has(kind: string): boolean
	return sfxPlayers[kind] ~= nil
end

local function applyMode(match: boolean)
	if match == inMatch then
		return
	end
	inMatch = match
	gen += 1
	local my = gen
	task.spawn(function()
		-- fade the current song out, switch playlist, fade the new song in
		fade(music, 0, 0.25)
		task.wait(0.3)
		if my ~= gen then
			return
		end
		playlist = if match then A.MatchTracks else A.ClubTracks
		index = 1
		startTrack()
		fade(music, A.MusicVolume, 0.5)
		if match then
			crowd.Volume = 0
			crowd:Play()
			fade(crowd, A.CrowdVolume, 0.8)
		else
			fade(crowd, 0, 0.6)
			task.delay(0.7, function()
				if not inMatch then
					crowd:Stop()
				end
			end)
		end
		Audio.sfx("Whistle")
	end)
end

function Audio.init()
	local folder = Instance.new("Folder")
	folder.Name = "FPAudio"
	folder.Parent = SoundService
	speakers = Instance.new("AudioDeviceOutput")
	speakers.Name = "Speakers"
	speakers.Parent = folder

	music = play2d(folder, "Music", A.ClubTracks[1].id, false, 0)
	music.Ended:Connect(nextTrack)

	crowd = play2d(folder, "Crowd", A.CrowdLoopId, true, 0)

	for kind, id in A.Sfx do
		if id == "" then
			continue -- not uploaded yet
		end
		sfxPlayers[kind] = play2d(folder, "Sfx" .. kind, id, false, A.SfxVolume)
	end

	playlist = A.ClubTracks
	index = 1
	-- let the game finish loading, then start the club music and fade it in
	task.spawn(function()
		task.wait(1.5)
		startTrack()
		fade(music, A.MusicVolume, 2.5)
	end)

	-- watchdog: if a song failed to load (or is not allowed), skip to the next one
	task.spawn(function()
		while true do
			task.wait(2)
			if os.clock() - trackStartedAt > 4 and not music.IsPlaying then
				nextTrack()
			end
		end
	end)

	player:GetAttributeChangedSignal("InMatch"):Connect(function()
		applyMode(player:GetAttribute("InMatch") == true)
	end)
	if player:GetAttribute("InMatch") == true then
		applyMode(true)
	end
end

return Audio
