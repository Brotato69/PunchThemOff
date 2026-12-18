--!strict

-- The lines about players going out of the match (adapted from Bombastic's Feed): the knock-off feed on everyone's
-- screen, and the big line the player who was knocked off sees. Pure rules, so every sentence can be tested.
local MatchMachine = require(script.Parent.MatchMachine)

-- KnockedOff: a punch sent them into the water (or they reset just after a hit), and someone gets the credit. Fell:
-- they went in by themselves, or a tile dropped under them. Left: they left the game.
export type Kind = "KnockedOff" | "Fell" | "Left"

export type Event = {
	kind: Kind,
	victimId: number,
	-- Names as other players see them. `puncher` is empty unless the kind is KnockedOff.
	victim: string,
	puncher: string,
}

-- Longer names are cut short, so a line always fits.
local MAX_NAME_LENGTH = 16

local Feed = {}

-- A name longer than `maxLength` characters is cut short: its first `maxLength - 1` characters and "...".
function Feed.shortName(name: string, maxLength: number): string
	local length = utf8.len(name)
	if length == nil then
		-- Not valid text: cut by bytes instead.
		return if #name > maxLength then string.sub(name, 1, maxLength - 1) .. "..." else name
	end
	if length <= maxLength then
		return name
	end
	local cutAt = utf8.offset(name, maxLength) or (maxLength + 1)
	return string.sub(name, 1, cutAt - 1) .. "..."
end

-- The events for everyone who went out of the match between two updates. `nameOf` gives a player's name.
function Feed.newEvents(
	previous: { MatchMachine.Removal },
	current: { MatchMachine.Removal },
	nameOf: (userId: number) -> string
): { Event }
	local events: { Event } = {}
	-- A new match starts with an empty list, which is shorter than the last one: nothing to report then.
	for index = #previous + 1, #current do
		local removal = current[index]
		local kind: Kind = "Fell"
		local puncher = ""
		if removal.reason == "Left" then
			kind = "Left"
		elseif removal.by ~= nil then
			kind = "KnockedOff"
			puncher = nameOf(removal.by)
		end
		table.insert(events, {
			kind = kind,
			victimId = removal.userId,
			victim = nameOf(removal.userId),
			puncher = puncher,
		})
	end
	return events
end

-- The line shown in the feed.
function Feed.line(event: Event): string
	local victim = Feed.shortName(event.victim, MAX_NAME_LENGTH)
	if event.kind == "KnockedOff" then
		return `{Feed.shortName(event.puncher, MAX_NAME_LENGTH)} knocked {victim} off!`
	elseif event.kind == "Fell" then
		return `{victim} fell off!`
	end
	return `{victim} left the match`
end

-- The big line for the player who went out, or nil if the event is not about them or they left.
function Feed.messageFor(event: Event, userId: number): string?
	if event.victimId ~= userId or event.kind == "Left" then
		return nil
	end
	if event.kind == "KnockedOff" then
		return `{Feed.shortName(event.puncher, MAX_NAME_LENGTH)} knocked you off!`
	end
	return "You fell off!"
end

return Feed
