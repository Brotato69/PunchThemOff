--!strict

-- Plays the sound effects (the list is in SoundSpots) on this player's screen, with Roblox's audio objects: an
-- AudioPlayer per sound, wired either straight to the speakers (a sound for this player alone, like the 3-2-1) or to
-- an AudioEmitter at a place in the world (a punch, a splash), which a listener on the camera hears louder the nearer
-- it is. The emitters and that listener share a group of their own, so Roblox's default listener cannot play them a
-- second time. Everything passes one volume knob, which the player's Sound effects switch turns down to nothing, so a
-- sound that is already playing goes quiet at once too.
--
-- Speed matters: a sound has to load before it can play, so every sound is loaded when the game starts, and each play
-- takes a ready-made copy ("voice") from a small stock. A voice that is done goes back into the stock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Charm = require(ReplicatedStorage.Packages.Charm)
local SoundSpots = require(ReplicatedStorage.Shared.Game.SoundSpots)

-- The group our emitters and our listener share.
local GROUP = "PunchThemOffSfx"
-- A voice that never reports being done (a sound that could not load) is taken back after this long anyway.
local GIVE_UP_SECONDS = 10

-- Stops a sound early (the warning of a tile that has dropped). Does nothing once the sound is over.
export type Stop = () -> ()

type Voice = {
	player: AudioPlayer,
	-- Where a sound in the world is heard from. Nil for a sound for this player alone.
	place: Attachment?,
	-- Goes up with every play, so a late "done" from an earlier play cannot free a voice that is busy again.
	play: number,
}

type Chain = {
	folder: Folder,
	-- Every sound passes this knob on its way to the speakers.
	knob: AudioFader,
	soundEffectsOn: () -> boolean,
}

local Sfx = {}

local chain: Chain? = nil
local stock: { [SoundSpots.Spot]: { Voice } } = {}
local busy: { [SoundSpots.Spot]: number } = {}

local function wire(source: Instance, target: Instance)
	local made = Instance.new("Wire")
	made.SourceInstance = source
	made.TargetInstance = target
	made.Parent = source
end

local function newVoice(current: Chain, spot: SoundSpots.Spot, url: string): Voice
	local player = Instance.new("AudioPlayer")
	player.Name = "Voice"
	player.Asset = url
	player.Volume = spot.volume
	if not SoundSpots.inWorld(spot) then
		player.Parent = current.folder
		wire(player, current.knob)
		return { player = player, place = nil, play = 0 }
	end
	local place = Instance.new("Attachment")
	place.Name = "SoundSpot"
	local emitter = Instance.new("AudioEmitter")
	emitter.AudioInteractionGroup = GROUP
	emitter:SetDistanceAttenuation(SoundSpots.falloff(spot))
	emitter.Parent = place
	player.Parent = place
	wire(player, emitter)
	place.Parent = Workspace.Terrain
	return { player = player, place = place, play = 0 }
end

local function takeVoice(current: Chain, spot: SoundSpots.Spot, url: string): Voice
	local spare = stock[spot]
	if spare == nil then
		spare = {}
		stock[spot] = spare
	end
	while #spare > 0 do
		local candidate = table.remove(spare) :: Voice
		-- A voice that was removed from the game is thrown away.
		if candidate.player.Parent ~= nil then
			return candidate
		end
	end
	return newVoice(current, spot, url)
end

local function launch(name: SoundSpots.SpotName, position: Vector3?, loudness: number?): Stop
	local current = chain
	local spot = SoundSpots.of(name)
	local url = SoundSpots.assetUrl(spot)
	if current == nil or url == nil or not current.soundEffectsOn() then
		return function() end
	end
	if not SoundSpots.mayStart(spot, busy[spot] or 0) then
		return function() end
	end
	-- A sound in the world needs a place.
	local inWorld = SoundSpots.inWorld(spot)
	if inWorld and position == nil then
		return function() end
	end

	local voice = takeVoice(current, spot, url)
	busy[spot] = (busy[spot] or 0) + 1
	voice.play += 1
	local thisPlay = voice.play
	local ended: RBXScriptConnection? = nil
	local function finish()
		-- The end of the sound, the give-up timer and an early stop can all call this; only the first one counts.
		if voice.play ~= thisPlay then
			return
		end
		voice.play += 1
		-- A sound that was stopped early never says it is done, so what waits for that goes now.
		if ended ~= nil then
			ended:Disconnect()
		end
		busy[spot] = math.max(0, (busy[spot] or 1) - 1)
		table.insert(stock[spot], voice)
	end

	local place = voice.place
	if place and position then
		place.WorldPosition = position
	end
	voice.player.Volume = spot.volume * math.max(loudness or 1, 0)
	voice.player.PlaybackSpeed = SoundSpots.speed(spot, math.random())
	voice.player.TimePosition = 0
	ended = voice.player.Ended:Once(finish)
	task.delay(GIVE_UP_SECONDS, finish)
	voice.player:Play()

	return function()
		if voice.play == thisPlay then
			voice.player:Stop()
			finish()
		end
	end
end

-- Plays a sound for this player alone, at the same volume wherever they are. `loudness` scales its volume (1 = as
-- listed).
function Sfx.play(name: SoundSpots.SpotName, loudness: number?): Stop
	return launch(name, nil, loudness)
end

-- Plays a sound in the world, at a place: louder the nearer this player's camera is to it.
function Sfx.playAt(name: SoundSpots.SpotName, position: Vector3, loudness: number?): Stop
	return launch(name, position, loudness)
end

-- Sets up the speakers and the listener, and loads every sound so the first punch is not late. `soundEffectsOn` is
-- the player's switch.
function Sfx.start(soundEffectsOn: () -> boolean)
	if chain ~= nil then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "PunchThemOffSfx"
	local knob = Instance.new("AudioFader")
	knob.Name = "SoundEffectsKnob"
	knob.Parent = folder
	local speakers = Instance.new("AudioDeviceOutput")
	speakers.Name = "Speakers"
	speakers.Parent = folder
	wire(knob, speakers)
	folder.Parent = SoundService

	-- The listener rides on the camera (and moves to a new camera if the game swaps it).
	local listener = Instance.new("AudioListener")
	listener.Name = "PunchThemOffListener"
	listener.AudioInteractionGroup = GROUP
	wire(listener, knob)
	local function follow()
		local camera = Workspace.CurrentCamera
		if camera ~= nil then
			listener.Parent = camera
		end
	end
	follow()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(follow)

	local function setKnob()
		knob.Volume = if soundEffectsOn() then 1 else 0
	end
	setKnob()
	Charm.subscribe(soundEffectsOn, setKnob)

	local current: Chain = { folder = folder, knob = knob, soundEffectsOn = soundEffectsOn }
	chain = current
	-- One voice of every sound now, which loads it; it then waits in the stock.
	for _, spot in SoundSpots.all() do
		local url = SoundSpots.assetUrl(spot)
		if url ~= nil then
			stock[spot] = { newVoice(current, spot, url) }
		end
	end
end

return Sfx
