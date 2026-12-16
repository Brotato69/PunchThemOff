--!strict

-- Starts the game on each player's computer. Roblox's normal camera, walking and jumping are used.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FightState = require(ReplicatedStorage.Shared.Game.FightState)
local DamageLabels = require(script.Parent.Fx.DamageLabels)
local PunchClient = require(script.Parent.Punch.PunchClient)
local StandUpGuard = require(script.Parent.Character.StandUpGuard)
local Sync = require(script.Parent.Sync)

local fight = FightState.new()

PunchClient.start()
StandUpGuard.start()
DamageLabels.start(fight)
Sync.start(fight)
