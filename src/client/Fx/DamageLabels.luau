--!strict

-- Shows every fighter's damage percentage over their head, in the comic headline letters: it turns from white to
-- yellow, orange and red as the punches add up (see DamageTag), and pops bigger for a moment each time it goes up.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local DamageTag = require(ReplicatedStorage.Shared.Game.DamageTag)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideCharm = require(ReplicatedStorage.Packages.VideCharm)
local Style = require(script.Parent.Parent.UI.Style)

local create = Vide.create

local DamageLabels = {}

-- When the damage goes up, the number starts this much bigger and shrinks back in this many seconds.
local POP_SCALE = 1.6
local POP_SECONDS = 0.35

-- One label over `head`, showing the damage kept under `id`.
local function label(store: MatchStore.MatchStore, id: string, head: BasePart): BillboardGui
	local damages = VideCharm.useAtom(store.damages)
	local damage = Vide.derive(function(): number
		return math.floor(damages()[id] or 0)
	end)
	local pop = create("UIScale")({ Scale = 1 }) :: UIScale
	local shown = Vide.untrack(damage)
	Vide.effect(function()
		local now = damage()
		if now > shown then
			pop.Scale = POP_SCALE
			TweenService
				:Create(pop, TweenInfo.new(POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
				:Play()
		end
		shown = now
	end)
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
				return `{damage()}%`
			end,
			TextColor3 = function(): Color3
				return DamageTag.color(damage(), Config.damage.perPunch)
			end,
			TextScaled = true,
			FontFace = Style.COMIC,
			pop,
			create("UIStroke")({ Color = Style.OUTLINE, Thickness = 3, LineJoinMode = Enum.LineJoinMode.Round }),
		}),
	}) :: BillboardGui
end

function DamageLabels.start(store: MatchStore.MatchStore)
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
				return label(store, id, head)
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
