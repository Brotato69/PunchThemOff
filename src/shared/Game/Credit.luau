--!strict

-- Who gets the credit for a knock-off: the last player who hit the one who fell, as long as that hit was recent enough
-- to have caused the fall (as Bombastic's damage tag does for bombs).
local Credit = {}

export type Hit = {
	-- The player who landed the hit, and when.
	by: number,
	at: number,
}

-- The player who gets the credit when `victim` falls at `now`, or nil when nobody does.
function Credit.forFall(lastHit: Hit?, victim: number, now: number, creditSeconds: number): number?
	if lastHit == nil or lastHit.by == victim or now - lastHit.at > creditSeconds then
		return nil
	end
	return lastHit.by
end

return Credit
