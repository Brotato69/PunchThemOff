--!strict

-- The player's three switches (screen shake, music and sound effects) on this screen. They start as the player saved
-- them: until the saved data arrives everything is on but `ready` is false (the music waits for it, so music a player
-- switched off never starts). Flipping a switch takes effect at once here and is sent to the server, which saves it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local Sync = require(script.Parent.Sync)

export type Settings = {
	screenShake: () -> boolean,
	music: () -> boolean,
	soundEffects: () -> boolean,
	-- Whether the saved switches have arrived.
	ready: () -> boolean,
	-- Turns a switch on or off.
	set: (setting: PlayerProfile.Setting, on: boolean) -> (),
}

local Settings = {}

function Settings.start(personal: Sync.Personal): Settings
	local screenShake, setScreenShake = Charm.signal(true)
	local music, setMusic = Charm.signal(true)
	local soundEffects, setSoundEffects = Charm.signal(true)
	local ready, setReady = Charm.signal(false)

	-- The saved switches are taken over once. After that this screen leads: what the server sends back is only what
	-- it was told from here, and taking it over could undo a switch flipped a moment ago.
	local function adopt(view: PlayerProfile.View?)
		if view == nil or ready() then
			return
		end
		Charm.batch(function()
			setScreenShake(view.screenShake)
			setMusic(view.music)
			setSoundEffects(view.soundEffects)
			setReady(true)
		end)
	end
	local stopAdopting: () -> () = function() end
	stopAdopting = Charm.subscribe(personal.profile, function(view: PlayerProfile.View?)
		adopt(view)
		if ready() then
			stopAdopting()
		end
	end)
	adopt(personal.profile())

	return {
		screenShake = screenShake,
		music = music,
		soundEffects = soundEffects,
		ready = ready,
		set = function(setting: PlayerProfile.Setting, on: boolean)
			if setting == "ScreenShake" then
				setScreenShake(on)
			elseif setting == "Music" then
				setMusic(on)
			else
				setSoundEffects(on)
			end
			Net.setSetting:fire(setting, on)
		end,
	}
end

return Settings
