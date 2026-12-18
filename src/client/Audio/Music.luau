--!strict

-- The background music: one track (Config.music) that plays over and over on this player's screen. It waits for the
-- player's saved switches, so music they switched off never starts, then fades in. Switching it off fades it out and
-- pauses it; switching it back on fades it in again from where it was.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Charm = require(ReplicatedStorage.Packages.Charm)
local Config = require(ReplicatedStorage.Shared.Config)

local Music = {}

-- Starts the music. `musicOn` is the player's switch, `ready` whether their saved switches have arrived.
function Music.start(musicOn: () -> boolean, ready: () -> boolean)
	local settings = Config.music
	if settings.id <= 0 then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "PunchThemOffMusic"
	local player = Instance.new("AudioPlayer")
	player.Name = "Track"
	player.Asset = `rbxassetid://{settings.id}`
	player.Looping = true
	player.Volume = 0
	player.Parent = folder
	local speakers = Instance.new("AudioDeviceOutput")
	speakers.Name = "Speakers"
	speakers.Parent = folder
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = speakers
	wire.Parent = player
	folder.Parent = SoundService

	local fade: Tween? = nil
	-- Counts the changes, so a fade-out that finishes after the music was switched on again does not pause it.
	local change = 0

	local function follow()
		change += 1
		local mine = change
		if fade ~= nil then
			fade:Cancel()
		end
		local on = ready() and musicOn()
		local info = TweenInfo.new(settings.fadeSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local tween = TweenService:Create(player, info, { Volume = if on then settings.volume else 0 })
		fade = tween
		if on then
			player:Play()
		else
			tween.Completed:Once(function(state: Enum.PlaybackState)
				if state == Enum.PlaybackState.Completed and change == mine then
					player:Stop()
				end
			end)
		end
		tween:Play()
	end

	Charm.subscribe(musicOn, follow)
	Charm.subscribe(ready, follow)
	if ready() then
		follow()
	end
end

return Music
