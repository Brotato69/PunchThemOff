--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Feed = require(script.Parent.Feed)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local MatchMachine = require(script.Parent.MatchMachine)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local NAMES: { [number]: string } = { [1] = "Anna", [2] = "Ben", [3] = "Cleo" }

local function nameOf(userId: number): string
	return NAMES[userId] or `Player {userId}`
end

local function removal(userId: number, reason: MatchMachine.RemovalReason, by: number?): MatchMachine.Removal
	return { userId = userId, reason = reason, by = by, at = 1 }
end

describe("Feed", function()
	it("reports only the players who went out since the last update", function()
		local before = { removal(2, "Eliminated", 1) }
		local after = { removal(2, "Eliminated", 1), removal(3, "Eliminated", nil), removal(1, "Left") }
		local events = Feed.newEvents(before, after, nameOf)
		expect(#events).toBe(2)
		expect(events[1].kind).toBe("Fell")
		expect(events[1].victim).toBe("Cleo")
		expect(events[2].kind).toBe("Left")
		expect(events[2].victimId).toBe(1)
	end)

	it("reports nothing when a new match starts with an empty list", function()
		local before = { removal(2, "Eliminated", 1), removal(3, "Eliminated", 1) }
		expect(#Feed.newEvents(before, {}, nameOf)).toBe(0)
	end)

	it("says who knocked whom off", function()
		local event = Feed.newEvents({}, { removal(2, "Eliminated", 1) }, nameOf)[1]
		expect(event.kind).toBe("KnockedOff")
		expect(event.puncher).toBe("Anna")
		expect(Feed.line(event)).toBe("Anna knocked Ben off!")
		expect(Feed.messageFor(event, 2)).toBe("Anna knocked you off!")
		expect(Feed.messageFor(event, 1)).toBeNil()
	end)

	it("says who fell off by themselves", function()
		local event = Feed.newEvents({}, { removal(3, "Eliminated", nil) }, nameOf)[1]
		expect(Feed.line(event)).toBe("Cleo fell off!")
		expect(Feed.messageFor(event, 3)).toBe("You fell off!")
	end)

	it("says who left, and has no big line for them", function()
		local event = Feed.newEvents({}, { removal(2, "Left") }, nameOf)[1]
		expect(event.puncher).toBe("")
		expect(Feed.line(event)).toBe("Ben left the match")
		expect(Feed.messageFor(event, 2)).toBeNil()
	end)

	it("cuts long names short", function()
		expect(Feed.shortName("Anna", 16)).toBe("Anna")
		expect(Feed.shortName("ABCDEFGHIJKLMNOP", 16)).toBe("ABCDEFGHIJKLMNOP")
		expect(Feed.shortName("ABCDEFGHIJKLMNOPQ", 16)).toBe("ABCDEFGHIJKLMNO...")
		local long =
			{ kind = "KnockedOff" :: Feed.Kind, victimId = 2, victim = "AVeryLongDisplayName", puncher = "Anna" }
		expect(Feed.line(long)).toBe("Anna knocked AVeryLongDispla... off!")
	end)

	it("cuts names in other alphabets by letters, not bytes", function()
		local name = string.rep("é", 20)
		local short = Feed.shortName(name, 16)
		local length = utf8.len(short)
		expect(length).toBe(18)
		expect(string.sub(short, -3)).toBe("...")
	end)
end)
