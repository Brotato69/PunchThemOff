--!strict

-- The server side of punching. A player's screen only says "I pressed punch"; the server checks they may punch, sends
-- the glove out from where it sees them, and decides on its own what the glove hits.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local Net = require(ReplicatedStorage.Shared.Net)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local PositionHistory = require(script.Parent.PositionHistory)
local Punches = require(script.Parent.Punches)

local PunchService = {}

-- Models with this tag can be punched even though no player owns them (the training dummy, test fighters).
PunchService.punchableTag = Damages.PUNCHABLE_TAG

export type Options = {
	-- Whether this player may punch right now (for example, not while flying from a hit). Nil: always.
	canPunch: ((player: Player) -> boolean)?,
	-- Whether this body can be hit right now (for example, not while protected after getting up). Nil: always.
	canBeHit: ((body: Model) -> boolean)?,
	-- Told about every hit the server decides on; answers whether it counted (only then do the screens show it).
	onHit: ((attacker: Player, victim: Model, position: Vector3, direction: Vector3) -> boolean)?,
	-- Told every time a player's punch starts.
	onPunched: ((player: Player) -> ())?,
}

export type PunchService = {
	-- Stops the punch this player has out, if any (they were knocked down while throwing it).
	cancel: (userId: number) -> (),
	stop: () -> (),
}

local function aliveRoot(model: Model): BasePart?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil
	end
	return root
end

-- Every body that can be hit: the characters of all players, and the tagged dummies.
local function everyBody(): { Model }
	local bodies: { Model } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character ~= nil and character.Parent ~= nil then
			table.insert(bodies, character)
		end
	end
	for _, tagged in CollectionService:GetTagged(PunchService.punchableTag) do
		if tagged:IsA("Model") and tagged:IsDescendantOf(workspace) then
			table.insert(bodies, tagged)
		end
	end
	return bodies
end

-- Starts listening for punches.
function PunchService.start(options: Options?): PunchService
	local glove = Config.glove
	local canPunch = if options ~= nil then options.canPunch else nil
	local canBeHit = if options ~= nil then options.canBeHit else nil
	local onHit = if options ~= nil then options.onHit else nil
	local onPunched = if options ~= nil then options.onPunched else nil
	local punches = Punches.new(glove)
	-- Keep a little more than the forgiveness window, so the oldest sample needed is always there.
	local history = PositionHistory.new(glove.lagForgiveness + 0.2)

	local stopPunch = Net.punch:connect(function(player: Player)
		local character = player.Character
		local root = if character ~= nil then aliveRoot(character) else nil
		if character == nil or root == nil then
			return
		end
		if canPunch ~= nil and not canPunch(player) then
			return
		end
		local direction = PunchRules.flatDirection(root.CFrame.LookVector)
		local held = PunchRules.heldPosition(root.Position, direction, glove)
		if punches.start(player.UserId, character, os.clock(), held, direction) then
			Net.punched:fireAllExcept(player, player.UserId)
			if onPunched ~= nil then
				onPunched(player)
			end
		end
	end)

	local heartbeat = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local bodies: { Punches.Body } = {}
		for _, model in everyBody() do
			local root = aliveRoot(model)
			if root ~= nil then
				history.record(model, now, root.Position)
				if canBeHit == nil or canBeHit(model) then
					table.insert(
						bodies,
						{ model = model, positions = history.since(model, now - glove.lagForgiveness) }
					)
				end
			end
		end
		history.prune(now)

		for _, hit in punches.step(now, bodies) do
			local attacker = Players:GetPlayerByUserId(hit.attacker)
			if attacker == nil then
				continue
			end
			local counted = if onHit ~= nil then onHit(attacker, hit.victim, hit.position, hit.direction) else true
			if counted then
				Net.hit:fireAll(hit.attacker, hit.victim, hit.position)
			end
		end
	end)

	local leaving = Players.PlayerRemoving:Connect(function(player: Player)
		punches.forget(player.UserId)
	end)

	return {
		cancel = punches.cancel,
		stop = function()
			stopPunch()
			heartbeat:Disconnect()
			leaving:Disconnect()
		end,
	}
end

return PunchService
