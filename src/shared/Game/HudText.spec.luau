--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HudText = require(script.Parent.HudText)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Phase = require(script.Parent.Phase)
local Role = require(script.Parent.Role)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local function facts(changes: { [string]: any }): HudText.Facts
	local base: HudText.Facts = {
		phase = Phase.Waiting,
		role = Role.Lobby,
		secondsLeft = 0,
		waitingCount = 1,
		minPlayers = 2,
		winnerName = "",
		draw = false,
		afk = false,
		go = false,
		outMessage = "",
	}
	for key, value in changes do
		(base :: any)[key] = value
	end
	return base
end

describe("HudText", function()
	it("shows how many players are ready while waiting", function()
		local shown = HudText.describe(facts({}))
		expect(shown.title).toBe("Waiting for players")
		expect(shown.subtitle).toBe("1/2 players ready")
		expect(shown.center).toBe("")
	end)

	it("does not show more ready than needed in the moment before the countdown starts", function()
		expect(HudText.describe(facts({ waitingCount = 3 })).subtitle).toBe("3 players ready")
	end)

	it("counts down in the lobby", function()
		local shown = HudText.describe(facts({ phase = Phase.LobbyCountdown, secondsLeft = 12, waitingCount = 3 }))
		expect(shown.title).toBe("Match starts in 12")
		expect(shown.subtitle).toBe("3 players ready")
	end)

	it("tells an AFK player they sit out", function()
		expect(HudText.describe(facts({ afk = true })).subtitle).toBe("You are AFK. Tap AFK: Play to join")
		local watching = HudText.describe(facts({ phase = Phase.Fight, role = Role.Sidelined, afk = true }))
		expect(watching.subtitle).toBe("You are AFK. Tap AFK: Play to join")
		local countdown = HudText.describe(facts({ phase = Phase.LobbyCountdown, secondsLeft = 5, afk = true }))
		expect(countdown.subtitle).toBe("You are AFK and sit this match out")
	end)

	it("counts 3-2-1 in the middle for fighters, then shows GO!", function()
		local intro = HudText.describe(facts({ phase = Phase.Intro, role = Role.Fighting, secondsLeft = 3 }))
		expect(intro.title).toBe("")
		expect(intro.center).toBe("3")
		local go = HudText.describe(facts({ phase = Phase.Fight, role = Role.Fighting, go = true }))
		expect(go.center).toBe("GO!")
		local fighting = HudText.describe(facts({ phase = Phase.Fight, role = Role.Fighting }))
		expect(fighting.title).toBe("")
		expect(fighting.center).toBe("")
	end)

	it("tells a knocked-out player they can watch or go back to the lobby", function()
		local shown = HudText.describe(facts({ phase = Phase.Fight, role = Role.Out }))
		expect(shown.title).toBe("You are out!")
		local knocked =
			HudText.describe(facts({ phase = Phase.Fight, role = Role.Out, outMessage = "Anna knocked you off!" }))
		expect(knocked.title).toBe("Anna knocked you off!")
		expect(knocked.subtitle).toBe(shown.subtitle)
		expect(shown.subtitle).toBe("Watch the fight, or go back to the lobby")
	end)

	it("tells a player in the lobby during a match that they join the next one", function()
		local shown = HudText.describe(facts({ phase = Phase.Fight, role = Role.Sidelined }))
		expect(shown.title).toBe("Match in progress")
		expect(shown.subtitle).toBe("You join the next match")
		expect(shown.center).toBe("")
	end)

	it("shows the winner to everyone", function()
		local roles: { Role.Role } = { Role.Fighting, Role.Out, Role.Sidelined }
		for _, role in roles do
			local shown = HudText.describe(facts({ phase = Phase.Winner, role = role, winnerName = "Robin" }))
			expect(shown.center).toBe("Robin wins!")
			expect(shown.title).toBe("")
		end
		expect(HudText.describe(facts({ phase = Phase.Winner, role = Role.Out })).center).toBe("Nobody wins")
	end)

	it("shows a draw to everyone", function()
		local roles: { Role.Role } = { Role.Fighting, Role.Out, Role.Sidelined }
		for _, role in roles do
			local shown = HudText.describe(facts({ phase = Phase.Winner, role = role, draw = true }))
			expect(shown.center).toBe("Draw!")
			expect(shown.title).toBe("")
		end
	end)

	it("says how a match ended in the same words over the knockout replay", function()
		expect(HudText.result("Robin", false)).toBe("Robin wins!")
		expect(HudText.result("", false)).toBe("Nobody wins")
		expect(HudText.result("", true)).toBe("Draw!")
	end)

	it("counts the players still in the match", function()
		expect(HudText.alive(1)).toBe("1 player left")
		expect(HudText.alive(5)).toBe("5 players left")
	end)

	it("writes coin numbers with a comma between every three digits", function()
		local written: { string } = {}
		for _, count in { 0, 7, 999, 1000, 12450, 123456, 1234567, 12.9 } do
			table.insert(written, HudText.number(count))
		end
		expect(written).toEqual({ "0", "7", "999", "1,000", "12,450", "123,456", "1,234,567", "12" })
	end)
end)
