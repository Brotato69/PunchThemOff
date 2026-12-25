--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Draft = require(script.Parent.Draft)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

type Data = { coins: number, receipts: { string }, pass: { xp: number, premium: boolean }, title: string? }

local function fresh(): Data
	return { coins = 10, receipts = { "first" }, pass = { xp = 5, premium = false }, title = "Rookie" }
end

describe("Draft.change", function()
	it("puts a change that worked in the data itself, and gives back what the change gave", function()
		local data = fresh()
		local result = Draft.change(data, function(draft: Data): string
			draft.coins += 90
			table.insert(draft.receipts, "second")
			draft.pass.xp = 7
			draft.title = nil
			return "done"
		end)
		expect(result).toBe("done")
		expect(data).toEqual({ coins = 100, receipts = { "first", "second" }, pass = { xp = 7, premium = false } })
	end)

	it("changes nothing at all when the change fails halfway, and passes the failure on", function()
		local data = fresh()
		expect(function()
			Draft.change(data, function(draft: Data): nil
				draft.coins += 90
				table.insert(draft.receipts, "second")
				draft.pass.premium = true
				error("something broke")
			end)
		end).toThrow("something broke")
		expect(data).toEqual(fresh())
	end)
end)
