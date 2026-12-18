--!strict

-- Starts the game on each player's computer. Roblox's normal camera, walking and jumping are used.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local Safely = require(ReplicatedStorage.Shared.Safely)
local TileWarnings = require(script.Parent.Arena.TileWarnings)
local StandUpGuard = require(script.Parent.Character.StandUpGuard)
local DamageLabels = require(script.Parent.Fx.DamageLabels)
local ParkView = require(script.Parent.Lobby.ParkView)
local MyRole = require(script.Parent.MyRole)
local PunchClient = require(script.Parent.Punch.PunchClient)
local Spectator = require(script.Parent.Spectate.Spectator)
local Sync = require(script.Parent.Sync)
local Hud = require(script.Parent.UI.Hud)
local ParkHud = require(script.Parent.UI.ParkHud)

local store = MatchStore.new()
local personal = Sync.start(store)
local role = MyRole.start(store)

-- Each piece starts on its own: if one fails, the log says which, and the rest still works.
local function start(name: string, work: () -> ())
	Safely.attempt("Client", name, function(): boolean
		work()
		return true
	end)
end

start("The punch", PunchClient.start)
start("Standing up", StandUpGuard.start)
start("Damage labels", function()
	DamageLabels.start(store)
end)
start("Punch Park", ParkView.start)
start("Falling tile warnings", TileWarnings.start)
local spectator = Safely.attempt("Client", "Spectating", function()
	return Spectator.start(store, role)
end)
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
if spectator ~= nil then
	start("The HUD", function()
		Hud.mount(playerGui, store, personal, spectator, role)
	end)
end
start("Punch Park's bar", function()
	ParkHud.mount(playerGui)
end)
