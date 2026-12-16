--!strict

-- Shows every fighter's damage percentage over their head. A plain placeholder: the styled damage tag (borrowed from
-- Bombastic) comes with the rest of the HUD in stage 6.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local FightState = require(ReplicatedStorage.Shared.Game.FightState)
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideCharm = require(ReplicatedStorage.Packages.VideCharm)

local create = Vide.create

local DamageLabels = {}

local TEXT_COLOR = Color3.new(1, 1, 1)
local OUTLINE_COLOR = Color3.fromRGB(30, 36, 70)

-- One label over `head`, showing the damage kept under `id`.
local function label(fight: FightState.FightState, id: string, head: BasePart): BillboardGui
	local damages = VideCharm.useAtom(fight.damages)
	return create("BillboardGui")({
		Name = "DamageLabel",
		Adornee = head,
		AlwaysOnTop = false,
		Size = UDim2.fromScale(4, 1.4),
		StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0),
		LightInfluence = 0,
		MaxDistance = 150,
		ResetOnSpawn = false,
		create("TextLabel")({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = function(): string
				return `{math.floor(damages()[id] or 0)}%`
			end,
			TextColor3 = TEXT_COLOR,
			TextScaled = true,
			FontFace = Font.fromEnum(Enum.Font.FredokaOne),
			create("UIStroke")({ Color = OUTLINE_COLOR, Thickness = 2 }),
		}),
	}) :: BillboardGui
end

function DamageLabels.start(fight: FightState.FightState)
	-- A billboard only shows when it sits right in the PlayerGui (not inside a screen), pointed at its head.
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Per body: the function that takes its label away.
	local shown: { [Model]: () -> () } = {}

	local function hide(body: Model)
		local unmount = shown[body]
		if unmount ~= nil then
			shown[body] = nil
			unmount()
		end
	end

	local function show(body: Model, id: string)
		hide(body)
		task.spawn(function()
			local found: Instance? = body:WaitForChild("Head", 10)
			if found == nil or not found:IsA("BasePart") or body.Parent == nil then
				return
			end
			local head: BasePart = found
			shown[body] = Vide.mount(function()
				return label(fight, id, head)
			end, playerGui)
			body.AncestryChanged:Connect(function()
				if not body:IsDescendantOf(game) then
					hide(body)
				end
			end)
		end)
	end

	local function watchPlayer(player: Player)
		local id = tostring(player.UserId)
		player.CharacterAdded:Connect(function(character: Model)
			show(character, id)
		end)
		if player.Character ~= nil then
			show(player.Character, id)
		end
	end

	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end

	-- Bodies that are not players (the practice dummy) carry their id themselves.
	local function watchBody(instance: Instance)
		if not instance:IsA("Model") then
			return
		end
		local id = Damages.bodyId(instance, nil)
		if id ~= nil then
			show(instance, id)
		end
	end
	CollectionService:GetInstanceAddedSignal(Damages.PUNCHABLE_TAG):Connect(watchBody)
	for _, tagged in CollectionService:GetTagged(Damages.PUNCHABLE_TAG) do
		watchBody(tagged)
	end
end

return DamageLabels
