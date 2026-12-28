--!strict

-- Shows every fighter's damage percentage over their head, in the comic headline letters: it turns from white to
-- yellow, orange and red as the punches add up (see DamageTag), and pops bigger for a moment each time it goes up.
-- Above it stands the title the player wears, in its rarity's colour, so everyone sees it in a match. The dummies in the
-- lobby only show their number once they have been hit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local DamageTag = require(ReplicatedStorage.Shared.Game.DamageTag)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local LobbyActivityRules = require(ReplicatedStorage.Shared.Game.LobbyActivityRules)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules)
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideCharm = require(ReplicatedStorage.Packages.VideCharm)
local Style = require(script.Parent.Parent.UI.Style)

local create = Vide.create

local DamageLabels = {}

-- When the damage goes up, the number starts this much bigger and shrinks back in this many seconds.
local POP_SCALE = 1.6
local POP_SECONDS = 0.35
-- The label's size in studs: the damage, and the title line above it.
local DAMAGE_SIZE = Vector2.new(4, 1.4)
local TITLE_SIZE = Vector2.new(6, 0.75)
-- How high the middle of the damage stands above the head's middle, in studs.
local DAMAGE_HEIGHT = 2.6

-- The title a player wears (nil for none, or a body that is not a player's), following every change.
local function titleOf(owner: Player?): () -> Catalogue.Item?
	local worn = Vide.source(Cosmetics.wornBy(owner, "Title"))
	if owner ~= nil then
		local changed = owner:GetAttributeChangedSignal(Cosmetics.attribute("Title")):Connect(function()
			worn(Cosmetics.wornBy(owner, "Title"))
		end)
		Vide.cleanup(function()
			changed:Disconnect()
		end)
	end
	return Vide.derive(function(): Catalogue.Item?
		local item = Catalogue.item(worn())
		return if item ~= nil and item.title ~= nil then item else nil
	end)
end

-- One label over `head`, showing the damage kept under `id` (not 0% if it `hidesZero`), and the title of the player
-- `owner` (if it is a player's).
local function label(
	store: MatchStore.MatchStore,
	id: string,
	head: BasePart,
	owner: Player?,
	hidesZero: boolean
): BillboardGui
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
	local title = titleOf(owner)
	local width = math.max(DAMAGE_SIZE.X, TITLE_SIZE.X)
	local height = DAMAGE_SIZE.Y + TITLE_SIZE.Y
	return create("BillboardGui")({
		Name = "DamageLabel",
		Adornee = head,
		AlwaysOnTop = false,
		Size = UDim2.fromScale(width, height),
		-- Placed so the damage stays where it always was, with the title line on top.
		StudsOffsetWorldSpace = Vector3.new(0, DAMAGE_HEIGHT - DAMAGE_SIZE.Y / 2 + height / 2, 0),
		LightInfluence = 0,
		MaxDistance = 150,
		ResetOnSpawn = false,
		create("TextLabel")({
			Name = "Title",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromScale(TITLE_SIZE.X / width, TITLE_SIZE.Y / height),
			BackgroundTransparency = 1,
			Visible = function(): boolean
				return title() ~= nil
			end,
			Text = function(): string
				local item = title()
				return if item ~= nil and item.title ~= nil then item.title.text else ""
			end,
			TextColor3 = function(): Color3
				local item = title()
				return if item ~= nil then Catalogue.rarityColor(item.rarity) else Style.WHITE
			end,
			TextScaled = true,
			FontFace = Style.FONT,
			create("UIStroke")({ Color = Style.OUTLINE, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Round }),
		}),
		create("TextLabel")({
			Name = "Damage",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromScale(DAMAGE_SIZE.X / width, DAMAGE_SIZE.Y / height),
			BackgroundTransparency = 1,
			Visible = function(): boolean
				return damage() > 0 or not hidesZero
			end,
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

-- While this player plays Punch-a-Pop or punches their training dummy, their own number would only hang in front of what
-- they punch.
local function ownLabelIsInTheWay(): boolean
	local player = Players.LocalPlayer
	return player:GetAttribute(ParkRules.PLAYING_ATTRIBUTE) ~= nil
		or player:GetAttribute(LobbyActivityRules.TUTORIAL_ATTRIBUTE) ~= nil
end

function DamageLabels.start(store: MatchStore.MatchStore)
	-- A billboard only shows when it sits right in the PlayerGui (not inside a screen), pointed at its head.
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Per body: the head its label hangs over, and the function that takes the label away.
	local shown: { [Model]: { head: BasePart, remove: () -> () } } = {}

	local function hide(body: Model)
		local current = shown[body]
		if current ~= nil then
			shown[body] = nil
			current.remove()
		end
	end

	local function show(body: Model, head: BasePart)
		local owner = Players:GetPlayerFromCharacter(body)
		-- (Bodies that are not players, like the training dummy, carry their id themselves.)
		local id = Damages.bodyId(body, if owner ~= nil then owner.UserId else nil)
		if id == nil then
			return
		end
		local remove = Vide.mount(function()
			local made = label(store, id, head, owner, body:GetAttribute(Damages.HIDES_ZERO_ATTRIBUTE) == true)
			-- Vide only stops updating what it mounted when that is taken away; the label itself has to go too, or
			-- every label ever shown stays on the screen's list.
			Vide.cleanup(made)
			return made
		end, playerGui)
		shown[body] = { head = head, remove = remove }
	end

	-- Every body in the world with a head has its label, and the label goes with the body (see Bodies.all).
	RunService.Heartbeat:Connect(function()
		local here: { [Model]: boolean } = {}
		for _, body in Bodies.all() do
			if body == Players.LocalPlayer.Character and ownLabelIsInTheWay() then
				continue
			end
			local head = body:FindFirstChild("Head")
			if head ~= nil and head:IsA("BasePart") then
				here[body] = true
				local current = shown[body]
				if current == nil or current.head ~= head then
					hide(body)
					show(body, head)
				end
			end
		end
		for body in shown do
			if not here[body] then
				hide(body)
			end
		end
	end)
end

return DamageLabels
