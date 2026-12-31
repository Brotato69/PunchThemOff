--!strict

-- The hits of a player's own punches on their own screen. The moment their glove, as they see it, touches somebody, they
-- see and hear the hit (the owner's wish of 29 Dec 2026). They do not wait for the server, which decides whether it was a
-- hit and what it does: its answer comes a moment later, and only then does the body fly and the damage go up.
--
-- A screen draws everyone else where they were a moment ago, and the server may find that somebody who runs was just out
-- of the glove's way. So a hit is only shown at the touch when the glove reaches the body both where it is drawn and
-- where it is by then (`ahead`). Any other hit is shown when the server says so. And every hit is shown once.
--
-- Plain bookkeeping on the places it is given, so every rule can be tested. PunchClient feeds it from the real game.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)
local Config = require(ReplicatedStorage.Shared.Config)

export type OwnHits = {
	-- The glove of this player's punch with this number moved from `from` to `to`, on its way out. `body`: where the body
	-- parts of `victim` are drawn, and `ahead`: how far it has moved on from there by the time the server looks. Returns
	-- where the glove touched it, when that is to be shown as a hit now.
	moved: (
		press: number,
		victim: Model,
		from: Vector3,
		to: Vector3,
		body: AdaptiveHitboxes.Snapshot,
		ahead: Vector3
	) -> Vector3?,
	-- The server says that this punch hit this body. Returns whether that still has to be shown.
	confirmed: (press: number, victim: Model) -> boolean,
}

-- What the glove touched of one body: the drawn body (and where), the body as it moved on, and whether it was shown.
type Touch = { drawn: Vector3?, ahead: boolean, shown: boolean }

-- Word of a punch comes long before the player has thrown this many more.
local PUNCHES_KEPT = 5

local OwnHits = {}

function OwnHits.new(glove: Config.GloveSettings): OwnHits
	local radius = glove.hitRadius + glove.bodyContactTolerance
	-- What each of the last punches touched, by its number.
	local punches: { [number]: { [Model]: Touch } } = {}

	local function touchOf(press: number, victim: Model): Touch
		local touched = punches[press]
		if touched == nil then
			touched = {}
			punches[press] = touched
			for number in punches do
				if number <= press - PUNCHES_KEPT then
					punches[number] = nil
				end
			end
		end
		local touch = touched[victim]
		if touch == nil then
			touch = { drawn = nil, ahead = false, shown = false }
			touched[victim] = touch
		end
		return touch
	end

	return {
		moved = function(
			press: number,
			victim: Model,
			from: Vector3,
			to: Vector3,
			body: AdaptiveHitboxes.Snapshot,
			ahead: Vector3
		): Vector3?
			local touch = touchOf(press, victim)
			if touch.shown then
				return nil
			end
			if touch.drawn == nil then
				touch.drawn = AdaptiveHitboxes.firstContact(from, to, { body }, radius)
			end
			if not touch.ahead then
				-- (A body that moved on by this much and a glove that is this much further back come to the same.)
				touch.ahead = AdaptiveHitboxes.firstContact(from - ahead, to - ahead, { body }, radius) ~= nil
			end
			if touch.drawn ~= nil and touch.ahead then
				touch.shown = true
				return touch.drawn
			end
			return nil
		end,
		confirmed = function(press: number, victim: Model): boolean
			local touch = touchOf(press, victim)
			local first = not touch.shown
			touch.shown = true
			return first
		end,
	}
end

return OwnHits
