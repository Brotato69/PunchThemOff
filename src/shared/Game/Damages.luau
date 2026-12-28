--!strict

-- Damage percentages, kept per body id. A body is a player's character or a model that is not a player (a dummy). The
-- list itself lives in the match state that every screen sees; these are the rules for reading and changing it, kept
-- apart so they can be tested without the state library.
local Damages = {}

export type List = { [string]: number }

-- Models with this tag can be punched even though no player owns them (the dummies).
Damages.PUNCHABLE_TAG = "Punchable"

-- The attribute that gives a body that is not a player (a dummy) its id.
Damages.BODY_ID_ATTRIBUTE = "BodyId"

-- A body with this attribute has no number over its head until it takes damage (the dummies in the lobby).
Damages.HIDES_ZERO_ATTRIBUTE = "HidesZero"

-- The id a body's damage is kept under: a player's UserId written as text, or the body's own id attribute. (Text keys,
-- because Roblox remotes lose number keys that have gaps.)
function Damages.bodyId(body: Model, userId: number?): string?
	if userId ~= nil then
		return tostring(userId)
	end
	local id = body:GetAttribute(Damages.BODY_ID_ATTRIBUTE)
	return if type(id) == "string" then id else nil
end

-- A copy of `damages` with this body's damage set (0 takes it off the list).
function Damages.with(damages: List, id: string, damage: number): List
	local copy = table.clone(damages)
	if damage > 0 then
		copy[id] = damage
	else
		copy[id] = nil
	end
	return copy
end

return Damages
