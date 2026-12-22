--!strict

-- The punch on this player's screen. Pressing punch draws the glove shooting out at once (no waiting for the server),
-- locks the player in place until it is back, and tells the server, which decides what it hits. A punch that hit
-- nobody keeps the player locked a moment longer (Config.glove.missRecovery), as the server does. When the server says
-- the glove clashed with another, it springs back at once, and the player stays locked until it is back and they have
-- landed from the hop (the server moves them), whichever is later; a clash is no miss. Other players' (and test
-- fighters') punches are drawn when the server says they happened. What a landed punch or a clash looks like is
-- HitEffects' and ClashEffects'.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Config = require(ReplicatedStorage.Shared.Config)
local KnockRules = require(ReplicatedStorage.Shared.Game.KnockRules)
local Net = require(ReplicatedStorage.Shared.Net)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local GloveView = require(script.Parent.GloveView)
local PunchInput = require(script.Parent.PunchInput)

local PunchClient = {}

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

-- Starts the punch. `onGlove` is told about every glove that shoots out on this screen (this player's and everyone
-- else's), for the sounds.
function PunchClient.start(onGlove: ((character: Model) -> ())?)
	local player = Players.LocalPlayer
	local gloves = GloveView.start()
	local duration = PunchRules.duration(Config.glove)
	local busyUntil = 0
	-- The player's movement before the punch locked it, to give back afterwards.
	local saved: Saved? = nil
	-- Counts punches, so an old punch ending does not unlock a newer one.
	local punchNumber = 0
	-- Whether the server said the current punch hit something, which punch is kept locked longer for missing, and which
	-- punch clashed (it stays locked until the glove is back and the hop has landed).
	local landed = false
	local missLocked: number? = nil
	local clashed: number? = nil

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

	-- Gives back what the punch took away. Anything the server changed meanwhile (it locks fighters for the 3-2-1 and
	-- frees them at "GO!") is left as the server set it, so a punch never undoes the server's lock or release.
	local function unlock()
		local was = saved
		saved = nil
		if was == nil or was.humanoid.Parent == nil then
			return
		end
		local humanoid = was.humanoid
		if humanoid.WalkSpeed == 0 then
			humanoid.WalkSpeed = was.walkSpeed
		end
		if humanoid.JumpHeight == 0 then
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
		local now = os.clock()
		if character == nil or humanoid == nil or now < busyUntil then
			return
		end
		-- Knocked down, or locked for the 3-2-1: no punching (the server would refuse it anyway).
		if
			character:GetAttribute(KnockRules.DOWN_ATTRIBUTE) == true
			or character:GetAttribute(Phase.LOCKED_ATTRIBUTE) == true
		then
			return
		end
		busyUntil = now + duration
		punchNumber += 1
		local mine = punchNumber
		landed = false
		missLocked = nil
		clashed = nil
		gloves.punch(character)
		if onGlove ~= nil then
			onGlove(character)
		end
		lock(humanoid)
		Net.punch:fire()
		task.delay(duration, function()
			-- A punch that clashed ends when its clash says.
			if punchNumber ~= mine or clashed == mine then
				return
			end
			if landed then
				unlock()
				return
			end
			-- No hit (as far as this screen knows yet): locked a moment longer. If word of a hit still comes in meanwhile
			-- (on a slow connection), the lock ends at once.
			missLocked = mine
			busyUntil = os.clock() + Config.glove.missRecovery
			task.delay(Config.glove.missRecovery, function()
				if punchNumber == mine and missLocked == mine then
					missLocked = nil
					unlock()
				end
			end)
		end)
	end)

	-- A new character starts unlocked.
	player.CharacterAdded:Connect(function()
		saved = nil
		busyUntil = 0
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

	Net.clash:connect(function(attackers: { number })
		for _, id in attackers do
			local character = Bodies.find(id)
			if character ~= nil then
				gloves.clash(character)
			end
		end
		if table.find(attackers, player.UserId) == nil then
			return
		end
		-- This player's glove was in it: no miss, and they stay put until the glove is back and they have landed.
		local mine = punchNumber
		landed = true
		missLocked = nil
		clashed = mine
		local wait = math.max(Config.glove.retractTime, Config.glove.clashHopSeconds)
		busyUntil = os.clock() + wait
		task.delay(wait, function()
			if punchNumber == mine and clashed == mine then
				clashed = nil
				unlock()
			end
		end)
	end)

	Net.hit:connect(function(attacker: number)
		if attacker == player.UserId then
			landed = true
			if missLocked == punchNumber then
				missLocked = nil
				busyUntil = os.clock()
				unlock()
			end
		end
	end)
end

return PunchClient
