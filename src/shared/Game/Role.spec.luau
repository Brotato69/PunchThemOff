--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Phase = require(script.Parent.Phase)
local Role = require(script.Parent.Role)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("Role", function()
	it("puts everyone in the lobby when no match runs", function()
		expect(Role.of(Phase.Waiting, false, false, true)).toBe(Role.Lobby)
		expect(Role.of(Phase.LobbyCountdown, false, false, true)).toBe(Role.Lobby)
		expect(Role.of(Phase.Waiting, false, false, false)).toBe(Role.Lobby)
	end)

	it("tells fighters, knocked-out players and late joiners apart during a match", function()
		expect(Role.of(Phase.Fight, true, true, true)).toBe(Role.Fighting)
		expect(Role.of(Phase.Fight, false, true, false)).toBe(Role.Out)
		expect(Role.of(Phase.Intro, false, false, true)).toBe(Role.Sidelined)
	end)

	it("puts a knocked-out player who went back to the lobby with the late joiners", function()
		expect(Role.of(Phase.Fight, false, true, true)).toBe(Role.Sidelined)
		expect(Role.of(Phase.Winner, false, true, true)).toBe(Role.Sidelined)
	end)

	it("keeps a late joiner in the lobby while they wait for a new character", function()
		expect(Role.of(Phase.Fight, false, false, false)).toBe(Role.Sidelined)
	end)

	it("keeps the winner on the platform and the others watching while the winner's name shows", function()
		expect(Role.of(Phase.Winner, true, true, true)).toBe(Role.Fighting)
		expect(Role.of(Phase.Winner, false, true, false)).toBe(Role.Out)
		expect(Role.of(Phase.Winner, false, false, true)).toBe(Role.Sidelined)
	end)
end)
