--!strict

-- What happens to a body that a punch hits, decided and carried out by the server:
--
-- 1. Its damage percentage goes up, and it is thrown along the punch (further the more damage it had) and goes limp.
--    The server takes over its movement while it is limp, so a cheater's computer cannot ignore the throw.
-- 2. It flies, lands and lies still for a moment. In the first second (Config.knockdown.comboSeconds) it can be hit
--    again: every hit adds damage and throws it again, so a quick follow-up makes a combo. After that it cannot be hit
--    until it is up, so nobody is kept on the floor for good.
-- 3. It gets up quickly, gets its movement back, and cannot be hit for a short while
--    (Config.damage.protectionAfterStandingUp), so nobody is chain-hit off the edge without a chance to react.
--
-- Bombastic's knockback stands bodies up once a round is over; punches come much faster, hence this quicker cycle.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local KnockRules = require(ReplicatedStorage.Shared.Game.KnockRules)
local Log = require(ReplicatedStorage.Shared.Log)
local Ragdoll = require(ReplicatedStorage.Shared.Character.Ragdoll)
local Safely = require(ReplicatedStorage.Shared.Safely)
local CharacterControl = require(script.Parent.CharacterControl)

local Knockdowns = {}

export type Knockdowns = {
	-- A punch going in `direction` hit `body`: adds its damage, throws it and leaves it down until it gets up.
	-- Returns the damage the body has now, or nil if it was not hit (when it is protected or has no living body).
	hit: (body: Model, direction: Vector3) -> number?,
	-- Whether the body is down (thrown, lying, or getting up). It cannot punch or move then.
	isDown: (body: Model) -> boolean,
	-- Whether a punch can hit this body right now: not once a knockdown's combo time is over, and not while it is
	-- protected after getting up.
	canBeHit: (body: Model) -> boolean,
	-- Sets the damage kept under this body id back to 0% (a new character, or the dummy came back).
	resetDamage: (id: string) -> (),
}

type Down = {
	-- The first hit of this knockdown, and the latest.
	since: number,
	lastHitAt: number,
	stillSince: number?,
}

local function partsOf(body: Model): (Humanoid?, BasePart?)
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local root = body:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil, nil
	end
	return humanoid, root
end

local function idOf(body: Model): string?
	local player = Players:GetPlayerFromCharacter(body)
	return Damages.bodyId(body, if player ~= nil then player.UserId else nil)
end

-- `onKnocked` is told every time a body is hit (to stop a punch it was throwing, for example), and `beforeKnock` just
-- before it is thrown (to end a hop back from a glove clash, which would otherwise hold it on its path).
function Knockdowns.new(
	state: MatchStore.MatchStore,
	control: CharacterControl.Control,
	onKnocked: ((body: Model) -> ())?,
	beforeKnock: ((body: Model) -> ())?
): Knockdowns
	-- Bodies that are down, and until when bodies that got up are protected. Weak, so removed bodies are forgotten.
	local downs: { [Model]: Down } = setmetatable({}, { __mode = "k" }) :: any
	local protectedUntil: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

	local function getUp(body: Model)
		downs[body] = nil
		control.release(body, "Limp")
		if body.Parent == nil then
			return
		end
		body:SetAttribute(KnockRules.DOWN_ATTRIBUTE, nil)
		local until_ = os.clock() + Config.damage.protectionAfterStandingUp
		protectedUntil[body] = until_
		body:SetAttribute(KnockRules.PROTECTED_ATTRIBUTE, true)
		task.delay(Config.damage.protectionAfterStandingUp, function()
			if protectedUntil[body] == until_ then
				protectedUntil[body] = nil
				body:SetAttribute(KnockRules.PROTECTED_ATTRIBUTE, nil)
			end
		end)
	end

	-- Looks at a body that is down until it is back up (or gone, or dead). One of these runs per body that is down.
	local function watch(body: Model, down: Down)
		local settings = Config.knockdown
		while true do
			task.wait(settings.checkSeconds)
			local _, root = partsOf(body)
			if body.Parent == nil or root == nil then
				-- Gone or dead (in the water): nothing to get up.
				downs[body] = nil
				control.release(body, "Limp")
				return
			end
			local now = os.clock()
			local overFloor = Ragdoll.isOverFloor(body, Config.ragdoll)
			down.stillSince =
				KnockRules.stillSince(down.stillSince, now, root.AssemblyLinearVelocity.Magnitude, overFloor, settings)
			if KnockRules.readyToStand(now, down.lastHitAt, down.stillSince, overFloor, settings) then
				-- Getting up takes a moment. If it is hit again meanwhile, it stays down and this carries on watching.
				if Ragdoll.standUp(body, Config.ragdoll) then
					getUp(body)
					return
				end
			end
		end
	end

	local self: Knockdowns

	self = {
		hit = function(body: Model, direction: Vector3): number?
			local _, root = partsOf(body)
			local id = idOf(body)
			if root == nil or id == nil or not self.canBeHit(body) then
				return nil
			end

			if beforeKnock ~= nil then
				beforeKnock(body)
			end
			local after = (state.damages()[id] or 0) + Config.damage.perPunch
			-- The throw counts this punch's damage too, so the punch that reaches 100% is the one that throws far.
			local impulse = KnockRules.impulse(direction, after, Config.knockback)

			-- The body goes limp first. That splits it into pieces and settles who controls them. Only then can the
			-- server take over, and the throw is given again, because the player's computer could have overwritten the
			-- first one just before. (As in Bombastic's Knockback.)
			if not Ragdoll.knock(body, impulse, Config.ragdoll) then
				return nil
			end
			-- Only a body that really went down takes the damage. If knocking it down fails, the punch did nothing.
			state.setDamages(Damages.with(state.damages(), id, after))
			control.hold(body, "Limp")
			Ragdoll.push(body, impulse)
			body:SetAttribute(KnockRules.DOWN_ATTRIBUTE, true)
			Log.debug("Knockdowns", `{body.Name} was hit: {after}%`)

			local down = downs[body]
			if down == nil then
				local now = os.clock()
				local created: Down = { since = now, lastHitAt = now, stillSince = nil }
				downs[body] = created
				task.spawn(function()
					local ok = Safely.run("Knockdowns", function()
						watch(body, created)
					end)
					if not ok then
						-- Something went wrong while watching: get the body up anyway, rather than leave it lying forever.
						Safely.run("Knockdowns", function()
							Ragdoll.standUp(body, Config.ragdoll)
						end)
						getUp(body)
					end
				end)
			else
				down.lastHitAt = os.clock()
				down.stillSince = nil
			end

			if onKnocked ~= nil then
				onKnocked(body)
			end
			return after
		end,
		isDown = function(body: Model): boolean
			return downs[body] ~= nil
		end,
		canBeHit = function(body: Model): boolean
			local now = os.clock()
			local down = downs[body]
			if down ~= nil then
				return KnockRules.inCombo(now, down.since, Config.knockdown)
			end
			local until_ = protectedUntil[body]
			return until_ == nil or now >= until_
		end,
		resetDamage = function(id: string)
			local damages = state.damages()
			if damages[id] ~= nil then
				state.setDamages(Damages.with(damages, id, 0))
			end
		end,
	}
	return self
end

return Knockdowns
