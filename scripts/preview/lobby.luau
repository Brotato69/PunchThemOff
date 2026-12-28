--!strict

-- Puts a copy of the lobby into the place that is open in Studio, to look at while editing. The game builds the real
-- one when it starts, and takes this copy away first (main.server.luau).
--
-- Run this code in Studio's command bar (View, Command Bar) while not playing, or let the agent run it, after every
-- change to the look of the lobby. It takes a few seconds and replaces the copy that is there. Ctrl+Z undoes it; save
-- the place to keep it. (The copy of the arena comes with the project, see scripts/preview.sh. This one cannot: Rojo
-- does not bring shapes that are cut out of parts into an open place.)
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local NAME = "LobbyPreview"
-- The holes with a pop in them, and which of those is the golden one.
local POPS = { 3, 7, 12, 17, 22 }
local GOLDEN = 17
local GOLD = Color3.fromRGB(255, 200, 30)

assert(RunService:IsEdit(), "Stop playing first: this copy is for editing")

-- (Studio keeps using a module as it was when it first ran. A fresh copy of the folder runs as it is now.)
local folder = ServerScriptService.Server.Lobby:Clone()
local LobbyArt = require(folder.LobbyArt) :: any
local Signboard = require(folder.Signboard) :: any
local Config = require(ReplicatedStorage.Shared.Config) :: any
local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules) :: any

local recording = ChangeHistoryService:TryBeginRecording(NAME, "Lobby preview")

local model = Instance.new("Model")
model.Name = NAME
LobbyArt.build(model, Config.lobby)
for _, sign in { Signboard.punchAPop(), Signboard.weeklyWins() } do
	sign.show({}, "")
	-- (A sign keeps working until it is stopped, and stopping it takes it away. So the preview gets a copy.)
	sign.model:Clone().Parent = model
	sign.stop()
end
local holes = ParkRules.holes(Config.park)
for _, index in POPS do
	local pop = LobbyArt.pop(ParkRules.spot(Config.lobby, holes[index]))
	for _, part in pop:GetChildren() do
		if index == GOLDEN and part.Name == ParkRules.SKIN then
			part.Color = GOLD
		end
	end
	pop.Parent = model
end
-- Clicking in the view goes through it, like through the arena's copy.
for _, part in model:GetDescendants() do
	if part:IsA("BasePart") then
		part.Locked = true
	end
end

local old = Workspace:FindFirstChild(NAME)
if old ~= nil then
	old:Destroy()
end
model.Parent = Workspace
folder:Destroy()

if recording ~= nil then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
print(`{NAME}: {#model:GetDescendants()} pieces`)
