--!strict

-- Keeps an eye on fighters whose body is gone or dead without them having gone out. Somebody without a body can never
-- touch the water, so nothing would put them out, and the fight would go on for ever for everyone in it. That should not
-- happen by itself; but a player's own computer moves their body, so a cheater could try to get it broken. After a
-- moment without a living body a fighter is out like any other (Elimination does that).
--
-- Plain bookkeeping on the time it is given, so it can be tested.
local MissingBodies = {}

export type MissingBodies = {
	-- Whether this fighter has a living body at `now`. Returns since when they have had none, once that is `seconds` ago
	-- or longer; nil until then, and nil when they have one.
	check: (userId: number, hasBody: boolean, now: number) -> number?,
}

-- `seconds`: how long a fighter may be without a living body.
function MissingBodies.new(seconds: number): MissingBodies
	local missingSince: { [number]: number } = {}

	return {
		check = function(userId: number, hasBody: boolean, now: number): number?
			if hasBody then
				missingSince[userId] = nil
				return nil
			end
			local since = missingSince[userId] or now
			missingSince[userId] = since
			return if now - since >= seconds then since else nil
		end,
	}
end

return MissingBodies
