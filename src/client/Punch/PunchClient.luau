--!strict

-- The punch on this player's screen. Pressing punch draws the glove shooting out at once (no waiting for the server),
-- locks the player in place until it is back, and tells the server, which decides what it hits. A punch that hit
-- nobody keeps the player locked a moment longer (Config.glove.missRecovery), as the server does. When the server says
-- the glove clashed with another, it springs back at once, and the player stays locked until it is back and they have
-- landed from the hop (the server moves them), whichever is later; a clash is no miss. When the server did not let the
-- punch through, or stopped it, the glove springs back too and the player can walk again at once. How long each of these
-- lasts, and which punch a message is about, is OwnPunch's.
--
-- The moment the glove touches somebody on this player's screen, the screen shows the hit (OwnHits); it does not wait
-- for the server to say so. That is all it does: the body flies, the damage goes up and the player is free sooner once
-- the server has said that it was a hit. Until then the glove stops against the body (see GloveView). When the server
-- says that the punch ended in a clash instead, or was stopped, the hit is taken off the screen again.
--
-- Other players' (and test fighters') punches are drawn when the server says they happened. What a landed punch or a
-- clash looks like is HitEffects' and ClashEffects'. It gives back the gloves, for whoever wants to know how they are
-- drawn (the knockout replay).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)
local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Config = require(ReplicatedStorage.Shared.Config)
local KnockRules = require(ReplicatedStorage.Shared.Game.KnockRules)
local Net = require(ReplicatedStorage.Shared.Net)
local OwnHits = require(ReplicatedStorage.Shared.Game.OwnHits)
local OwnPunch = require(ReplicatedStorage.Shared.Game.OwnPunch)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local GloveView = require(script.Parent.GloveView)
local OwnTargets = require(script.Parent.OwnTargets)
local PunchInput = require(script.Parent.PunchInput)

local PunchClient = {}

-- What shows this player's own hits at the touch: whom they can hit, which hits were shown, and what shows one.
export type Touches = {
	targets: () -> { OwnTargets.Target },
	ownHits: OwnHits.OwnHits,
	show: (attacker: number, victim: Model, point: Vector3, damageAfter: number) -> () -> (),
}

export type Options = {
	-- Told about every glove that shoots out on this screen (this player's and everyone else's), for the sounds.
	onGlove: ((character: Model) -> ())?,
	-- Told when the server stopped this player's own punch, for the sounds.
	onStopped: ((character: Model) -> ())?,
	-- Nil: every hit shows when the server says so.
	touches: Touches?,
}

type Saved = {
	humanoid: Humanoid,
	walkSpeed: number,
	jumpHeight: number,
	jumpPower: number,
	autoRotate: boolean,
}

local function aliveHumanoid(character: Model?): Humanoid?
	local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return humanoid
end

function PunchClient.start(options: Options?): GloveView.GloveView
	local onGlove = if options ~= nil then options.onGlove else nil
	local onStopped = if options ~= nil then options.onStopped else nil
	local touches = if options ~= nil then options.touches else nil
	local player = Players.LocalPlayer
	local own = OwnPunch.new(Config.glove)
	-- The number of the punch this player threw last, and what takes back the hits it was shown to make that the server
	-- has not said yes to.
	local thrown = 0
	local unsure: { [Model]: () -> () } = {}
	local gloves: GloveView.GloveView

	-- This player's glove went from here to there on its way out: shows a hit on everyone it touched for the first time.
	local function touch(from: Vector3, to: Vector3)
		if touches == nil then
			return
		end
		local late = Config.glove.drawnLateSeconds + player:GetNetworkPing()
		for _, target in touches.targets() do
			-- Two gloves that are both on their way out may clash instead: that is for the server to say.
			if gloves.isOut(target.body) then
				continue
			end
			local velocity = target.root.AssemblyLinearVelocity
			local point = touches.ownHits.moved(
				thrown,
				target.body,
				from,
				to,
				AdaptiveHitboxes.capture(target.body, target.humanoid),
				Vector3.new(velocity.X, 0, velocity.Z) * late
			)
			local character = player.Character
			if point ~= nil and character ~= nil then
				gloves.stopAt(character, target.root, point)
				local after = target.damage + Config.damage.perPunch
				unsure[target.body] = touches.show(player.UserId, target.body, point, after)
			end
		end
	end
	gloves = GloveView.start(touch)

	-- This player's punch ended without the hits the server had not said yes to yet.
	local function takeBack()
		for _, undo in unsure do
			undo()
		end
		table.clear(unsure)
	end
	-- The player's movement before the punch locked it, to give back afterwards. Nil while no punch locks it.
	local saved: Saved? = nil

	local function lock(humanoid: Humanoid)
		if saved == nil or saved.humanoid ~= humanoid then
			saved = {
				humanoid = humanoid,
				walkSpeed = humanoid.WalkSpeed,
				jumpHeight = humanoid.JumpHeight,
				jumpPower = humanoid.JumpPower,
				autoRotate = humanoid.AutoRotate,
			}
		end
		humanoid.WalkSpeed = 0
		humanoid.JumpHeight = 0
		humanoid.JumpPower = 0
		humanoid.AutoRotate = false
	end

	-- Gives back what the punch took away. Walking and jumping are also the server's: it takes them away for the 3-2-1
	-- (Phase.LOCKED_ATTRIBUTE) and gives them back itself at "GO!", so a punch that ends in between leaves them alone.
	local function unlock()
		local was = saved
		saved = nil
		local character = if was ~= nil then was.humanoid.Parent else nil
		if was == nil or character == nil then
			return
		end
		local humanoid = was.humanoid
		local lockedByServer = character:GetAttribute(Phase.LOCKED_ATTRIBUTE) == true
		if humanoid.WalkSpeed == 0 and not lockedByServer then
			humanoid.WalkSpeed = was.walkSpeed
		end
		if humanoid.JumpHeight == 0 and not lockedByServer then
			humanoid.JumpHeight = was.jumpHeight
		end
		if humanoid.JumpPower == 0 then
			humanoid.JumpPower = was.jumpPower
		end
		if not humanoid.AutoRotate then
			humanoid.AutoRotate = was.autoRotate
		end
	end

	PunchInput.start(function()
		local character = player.Character
		local humanoid = aliveHumanoid(character)
		if character == nil or humanoid == nil then
			return
		end
		-- Knocked down, or locked for the 3-2-1: no punching (the server would refuse it anyway).
		if
			character:GetAttribute(KnockRules.DOWN_ATTRIBUTE) == true
			or character:GetAttribute(Phase.LOCKED_ATTRIBUTE) == true
		then
			return
		end
		local press = own.press(os.clock())
		if press == nil then
			return
		end
		thrown = press
		table.clear(unsure)
		gloves.punch(character)
		if onGlove ~= nil then
			onGlove(character)
		end
		lock(humanoid)
		Net.punch:fire(press)
	end)

	-- As soon as the punch no longer keeps the player in place, whatever ended it, they can move again.
	RunService.Heartbeat:Connect(function()
		if saved ~= nil and not own.isLocked(os.clock()) then
			unlock()
		end
	end)

	-- A new body starts free, and nothing about a punch of the old one touches it any more.
	player.CharacterAdded:Connect(function()
		saved = nil
		own.reset()
	end)

	Net.punched:connect(function(userId: number)
		local character = Bodies.find(userId)
		if character ~= nil and userId ~= player.UserId then
			gloves.punch(character)
			if onGlove ~= nil then
				onGlove(character)
			end
		end
	end)

	Net.punchStopped:connect(function(press: number)
		local character = player.Character
		if own.stopped(press, os.clock()) and character ~= nil then
			takeBack()
			gloves.springBack(character)
			if onStopped ~= nil then
				onStopped(character)
			end
		end
	end)

	Net.clash:connect(function(attackers: { number }, _point: Vector3, presses: { number })
		for index, id in attackers do
			-- This player's glove springs back only if it is still the punch that clashed.
			if id == player.UserId then
				if not own.clashed(presses[index], os.clock()) then
					continue
				end
				takeBack()
			end
			local character = Bodies.find(id)
			if character ~= nil then
				gloves.springBack(character)
			end
		end
	end)

	Net.hit:connect(function(attacker: number, victim: Model, point: Vector3, _damage: number, press: number)
		if attacker == player.UserId then
			own.landed(press)
			if press == thrown then
				unsure[victim] = nil
			end
		end
		-- (A pop of Punch-a-Pop is no such body: it goes down, out of the glove's way.)
		local character = Bodies.find(attacker)
		local _, root = Bodies.living(victim)
		if character ~= nil and root ~= nil then
			gloves.stopAt(character, root, point)
		end
	end)
	return gloves
end

return PunchClient
