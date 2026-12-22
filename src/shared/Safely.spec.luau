--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Safely = require(script.Parent.Safely)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("Safely.run", function()
	it("runs the work and says it went fine", function()
		local ran = 0
		local ok = Safely.run("Test", function()
			ran += 1
		end)
		expect(ok).toBe(true)
		expect(ran).toBe(1)
	end)

	it("catches a failure, says so, and does not throw", function()
		local ok = Safely.run("Test", function()
			error("something broke")
		end)
		expect(ok).toBe(false)
	end)

	it("catches a failure that is not text", function()
		local ok = Safely.run("Test", function()
			error({ reason = "a table" })
		end)
		expect(ok).toBe(false)
	end)
end)

describe("Safely.attempt", function()
	it("gives back what the start gives back", function()
		expect(Safely.attempt("Test", "The thing", function()
			return 42
		end)).toBe(42)
	end)

	it("gives back nothing, and does not throw, when the start fails", function()
		local result = Safely.attempt("Test", "The thing", function(): number
			error("could not start")
		end)
		expect(result).toBe(nil)
	end)
end)

describe("Safely.each", function()
	it("runs the work for every entry, even after one fails", function()
		local seen: { string } = {}
		local failed = Safely.each("Test", { a = 1, b = 2, c = 3 }, function(key: string, value: number)
			table.insert(seen, key)
			if value == 2 then
				error("this one is broken")
			end
		end)
		table.sort(seen)
		expect(seen).toEqual({ "a", "b", "c" })
		expect(failed).toBe(1)
	end)
end)

describe("Safely.loop", function()
	-- A stand-in for `task.wait` that lets the loop go round `rounds` times, and then waits for ever.
	local function waitForRounds(rounds: number): ((seconds: number) -> number, () -> number)
		local waited = 0
		local function wait(_: number): number
			waited += 1
			if waited > rounds then
				coroutine.yield()
			end
			return 0
		end
		return wait, function(): number
			return waited
		end
	end

	it("keeps going after a round fails", function()
		local wait = waitForRounds(4)
		local ran = 0
		Safely.loop("Test", 1, function()
			ran += 1
			if ran == 2 then
				error("the second round breaks")
			end
		end, wait)
		-- Four rounds ran, including the one after the failure.
		expect(ran).toBe(4)
	end)

	it("keeps going when every round fails", function()
		local wait = waitForRounds(3)
		local ran = 0
		Safely.loop("Test", 1, function()
			ran += 1
			error("always broken")
		end, wait)
		expect(ran).toBe(3)
	end)

	it("waits the given time before every round", function()
		local seen: { number } = {}
		local rounds = 0
		Safely.loop("Test", 2.5, function() end, function(seconds: number): number
			table.insert(seen, seconds)
			rounds += 1
			if rounds > 2 then
				coroutine.yield()
			end
			return 0
		end)
		expect(seen).toEqual({ 2.5, 2.5, 2.5 })
	end)
end)
