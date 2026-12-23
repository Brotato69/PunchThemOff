--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bodies = require(script.Parent.Bodies)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)

local afterEach = JestGlobals.afterEach
local beforeEach = JestGlobals.beforeEach
local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("Bodies.living", function()
	local body: Model
	local humanoid: Humanoid
	local root: BasePart

	beforeEach(function()
		body = Instance.new("Model")
		humanoid = Instance.new("Humanoid")
		humanoid.Parent = body
		root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Parent = body
		body.Parent = ReplicatedStorage
	end)

	afterEach(function()
		body:Destroy()
	end)

	it("gives the Humanoid and the root part of a body that is alive", function()
		local foundHumanoid, foundRoot = Bodies.living(body)
		expect(foundHumanoid).toBe(humanoid)
		expect(foundRoot).toBe(root)
	end)

	it("gives nothing for no body, a dead one, one without a root part, or one that was taken away", function()
		local function expectNothing(of: Model?)
			local foundHumanoid, foundRoot = Bodies.living(of)
			expect(foundHumanoid).toBeNil()
			expect(foundRoot).toBeNil()
		end
		expectNothing(nil)

		root.Parent = nil
		expectNothing(body)
		root.Parent = body

		body.Parent = nil
		expectNothing(body)
		body.Parent = ReplicatedStorage

		humanoid.Health = 0
		expectNothing(body)
	end)
end)
