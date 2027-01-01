--!strict

-- Starts the game on each player's computer. Roblox's normal camera, walking and jumping are used.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Charm = require(ReplicatedStorage.Packages.Charm)
local Config = require(ReplicatedStorage.Shared.Config)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local OwnHits = require(ReplicatedStorage.Shared.Game.OwnHits)
local Role = require(ReplicatedStorage.Shared.Game.Role)
local Safely = require(ReplicatedStorage.Shared.Safely)
local TileWarnings = require(script.Parent.Arena.TileWarnings)
local MatchSounds = require(script.Parent.Audio.MatchSounds)
local Music = require(script.Parent.Audio.Music)
local PunchSounds = require(script.Parent.Audio.PunchSounds)
local Sfx = require(script.Parent.Audio.Sfx)
local ClashPose = require(script.Parent.Character.ClashPose)
local OwnCharacter = require(script.Parent.Character.OwnCharacter)
local CameraShake = require(script.Parent.Fx.CameraShake)
local ClashEffects = require(script.Parent.Fx.ClashEffects)
local DamageLabels = require(script.Parent.Fx.DamageLabels)
local HitEffects = require(script.Parent.Fx.HitEffects)
local HitPops = require(script.Parent.Fx.HitPops)
local Splashes = require(script.Parent.Fx.Splashes)
local PopView = require(script.Parent.Lobby.PopView)
local SeeThrough = require(script.Parent.Lobby.SeeThrough)
local TutorialView = require(script.Parent.Lobby.TutorialView)
local MyRole = require(script.Parent.MyRole)
local OwnTargets = require(script.Parent.Punch.OwnTargets)
local PunchClient = require(script.Parent.Punch.PunchClient)
local Settings = require(script.Parent.Settings)
local Spectator = require(script.Parent.Spectate.Spectator)
local Sync = require(script.Parent.Sync)
local Hud = require(script.Parent.UI.Hud)
local ParkHud = require(script.Parent.UI.ParkHud)

local store = MatchStore.new()
local personal = Sync.start(store)
local role = MyRole.start(store)
local settings = Settings.start(personal)
-- What the camera and the HUD show the player as. One who was knocked off first sees that again (the knockout replay),
-- and only then watches the others.
local replaying, setReplaying = Charm.signal(false)
local shownRole = Charm.computed(function(): string
	return if replaying() and role() == Role.Out then Role.Fighting else role()
end) :: () -> Role.Role

-- Each piece starts on its own: if one fails, the log says which, and the rest still works.
local function start(name: string, work: () -> ())
	Safely.attempt("Client", name, function(): boolean
		work()
		return true
	end)
end

-- The game has no health, but a body that hits the water dies: Roblox's own health bar would show up empty then.
start("No health bar", function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)
-- The sounds first, so everything after can play them.
start("Sound effects", function()
	Sfx.start(settings.soundEffects)
end)
start("Music", function()
	Music.start(settings.music, settings.ready)
end)
start("Match sounds", function()
	MatchSounds.start(store, role)
end)
-- One screen shake for hits and glove clashes, so a small one never cuts a bigger one short. If it cannot start, hits and
-- clashes still show, without it.
local camera = Safely.attempt("Client", "Screen shake", function()
	return CameraShake.start(settings.screenShake)
end)
-- Which hits of this player's own punches were shown already (they show at the touch, before the server's answer).
local ownHits = OwnHits.new(Config.glove)
local hitEffects = Safely.attempt("Client", "Hit effects", function()
	return HitEffects.start(camera, ownHits)
end)
local gloves = Safely.attempt("Client", "The punch", function()
	return PunchClient.start({
		onGlove = PunchSounds.play,
		onStopped = PunchSounds.stop,
		touches = if hitEffects ~= nil
			then { targets = OwnTargets.new(store, role), ownHits = ownHits, show = hitEffects.show }
			else nil,
	})
end)
start("Bodies that fly off", HitPops.start)
start("Glove clashes", function()
	ClashEffects.start(camera)
end)
start("The clash pose", ClashPose.start)
start("Splashes", Splashes.start)
start("The own character", OwnCharacter.start)
start("Damage labels", function()
	DamageLabels.start(store)
end)
start("Falling tile warnings", TileWarnings.start)
start("Punch-a-Pop's pops", PopView.start)
start("See-through props", SeeThrough.start)
start("The tutorial's camera", TutorialView.start)
local spectator = Safely.attempt("Client", "Spectating", function()
	return Spectator.start(store, shownRole)
end)
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
if spectator ~= nil then
	start("The HUD", function()
		Hud.mount(playerGui, store, personal, spectator, shownRole, settings)
	end)
end
start("Punch-a-Pop's bar", function()
	ParkHud.mount(playerGui, role)
end)
-- (Loaded here, so nothing else waits for it or stops with it.)
if gloves ~= nil then
	start("The knockout replay", function()
		local KnockoutReplay = require(script.Parent.Replay.KnockoutReplay)
		KnockoutReplay.start(store, settings, gloves, setReplaying)
	end)
end
