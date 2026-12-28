--!strict

-- Tests that the lobby's artwork is only something to look at: the floor stays the real one, nothing drawn on it can be
-- bumped into or punched, and it leaves room to play.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules)
local Lobby = require(script.Parent.Lobby)
local LobbyArt = require(script.Parent.LobbyArt)
local Signboard = require(script.Parent.Signboard)

local afterAll = JestGlobals.afterAll
local beforeAll = JestGlobals.beforeAll
local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- Making the shapes takes Roblox a few seconds.
local PATIENCE = 60000

local function partsOf(root: Instance): { BasePart }
	local parts: { BasePart } = {}
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	return parts
end

-- The names of the parts that players could bump into, touch, punch or click.
local function harmful(parts: { BasePart }): { string }
	local names: { string } = {}
	for _, part in parts do
		if part.CanCollide or part.CanTouch or part.CanQuery then
			table.insert(names, part.Name)
		end
	end
	return names
end

local function countNamed(root: Instance, name: string): number
	local count = 0
	for _, child in root:GetChildren() do
		if child.Name == name then
			count += 1
		end
	end
	return count
end

describe("LobbyArt", function()
	local container: Folder
	local floor: BasePart
	local art: Instance
	local drawn = false

	beforeAll(function()
		container = Instance.new("Folder")
		local lobby = Lobby.build(Config.lobby, container, true)
		floor = lobby.model:FindFirstChild("Floor") :: BasePart
		drawn = LobbyArt.build(container, Config.lobby)
		art = container:FindFirstChild(LobbyArt.FOLDER_NAME) :: Instance
	end, PATIENCE)

	afterAll(function()
		container:Destroy()
	end)

	it("keeps the island's own floor: 64 by 44 studs, and solid", function()
		expect(floor.Size.X).toBe(64)
		expect(floor.Size.Z).toBe(44)
		expect(floor.CanCollide).toBe(true)
		expect(floor.Position.Y + floor.Size.Y / 2).toBeCloseTo(Config.lobby.center.Y)
	end)

	it("draws every piece of the island", function()
		expect(drawn).toBe(true)
		expect(countNamed(art, "Palm")).toBe(4)
		expect(countNamed(art, "Flag")).toBe(4)
		expect(countNamed(art, "FieldLine")).toBe(4)
		expect(countNamed(art, "HoleRim")).toBe(#ParkRules.holes(Config.park))
		for _, name in { "PopField", "Rock", "Ledge", "Foam", "Tuft", "Bunting", "SpawnRing", "SpawnGlove" } do
			expect(countNamed(art, name)).toBeGreaterThan(0)
		end
	end)

	it("is nothing anyone can bump into, touch or punch, and never falls", function()
		local parts = partsOf(art)
		expect(#parts).toBeGreaterThan(100)
		expect(harmful(parts)).toEqual({})
		for _, part in parts do
			expect(part.Anchored).toBe(true)
		end
	end)

	it("leaves the island free to play on: only leaves above everyone's head hang over it", function()
		-- This far in from the edge, nothing may stand up from the floor.
		local edge = 5
		local paint, head = 0.5, 5
		local half = Config.lobby.size / 2 - Vector2.one * edge
		local inTheWay: { string } = {}
		for _, part in partsOf(art) do
			local offset = part.ExtentsCFrame.Position - Config.lobby.center
			local rotation = part.ExtentsCFrame.Rotation
			local size = part.Size / 2
			local reach = Vector3.new(
				math.abs(rotation.RightVector.X) * size.X
					+ math.abs(rotation.UpVector.X) * size.Y
					+ math.abs(rotation.LookVector.X) * size.Z,
				math.abs(rotation.RightVector.Y) * size.X
					+ math.abs(rotation.UpVector.Y) * size.Y
					+ math.abs(rotation.LookVector.Y) * size.Z,
				math.abs(rotation.RightVector.Z) * size.X
					+ math.abs(rotation.UpVector.Z) * size.Y
					+ math.abs(rotation.LookVector.Z) * size.Z
			)
			local overFloor = math.abs(offset.X) - reach.X < half.X and math.abs(offset.Z) - reach.Z < half.Y
			if overFloor and offset.Y + reach.Y > paint and offset.Y - reach.Y < head then
				table.insert(inTheWay, `{part.Name} at {part.Position}, {offset.Y - reach.Y} up`)
			end
		end
		expect(inTheWay).toEqual({})
	end)

	it("makes pops that fit their hole, stand on their foot and cannot be bumped into", function()
		local foot = Vector3.new(3, 20, -7)
		local pop = LobbyArt.pop(foot)
		expect((pop:GetPivot().Position - foot).Magnitude).toBeCloseTo(0)
		expect(harmful(partsOf(pop))).toEqual({})
		local skin = 0
		for _, part in partsOf(pop) do
			if part.Name == ParkRules.SKIN then
				skin += 1
				-- (An outer hole's rim is 5 studs wide, the next hole is 6.4 further on.)
				expect(math.max(part.Size.X, part.Size.Z)).toBeLessThanOrEqual(4.3)
			end
		end
		expect(skin).toBe(2)
		-- Down in its hole, no part of it shows above the floor.
		local _, size = pop:GetBoundingBox()
		expect(size.Y).toBeLessThan(ParkRules.DEPTH + 1.5)
		pop:Destroy()
	end)

	it("dresses a dummy without changing the body that punches hit", function()
		for _, golden in { false, true } do
			local body = Instance.new("Model")
			local sizes: { [string]: Vector3 } = {}
			for _, name in { "Head", "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg" } do
				local part = Instance.new("Part")
				part.Name = name
				part.Size = Vector3.new(1, 1.2, 1)
				part.Parent = body
				sizes[name] = part.Size
			end
			LobbyArt.dressDummy(body, golden)
			local clothes = 0
			for _, part in partsOf(body) do
				local size: Vector3? = sizes[part.Name]
				if size ~= nil then
					expect(part.Size).toBe(size)
					expect(part.CanCollide).toBe(true)
				else
					clothes += 1
					expect(harmful({ part })).toEqual({})
					expect(part.Massless).toBe(true)
					expect(part.Anchored).toBe(false)
					expect(part:FindFirstChildOfClass("WeldConstraint")).never.toBeNil()
				end
			end
			expect(clothes).toBeGreaterThan(4)
			expect(body:FindFirstChildWhichIsA("PointLight", true) ~= nil).toBe(golden)
			body:Destroy()
		end
	end, PATIENCE)

	it("counts the punches on the sign next to a training dummy", function()
		local sign = LobbyArt.counterSign(CFrame.identity, 3)
		local words = sign.model:FindFirstChild("Hits", true) :: TextLabel
		expect(words.Text).toBe("0 / 3 HITS")
		sign.show(2)
		expect(words.Text).toBe("2 / 3 HITS")
		expect(harmful(partsOf(sign.model))).toEqual({})
		sign.model:Destroy()
	end)

	it("shows real names and scores on a sign, or says that nobody is on it yet", function()
		local sign = Signboard.build({
			name = "Test",
			floor = Vector3.zero,
			facing = Vector3.zAxis,
			size = Vector2.new(12, 8),
			title = "TEST",
			note = "Small print",
		})
		local function texts(name: string): { string }
			local found: { string } = {}
			for _, label in sign.model:GetDescendants() do
				if label:IsA("TextLabel") and label.Name == name then
					table.insert(found, label.Text)
				end
			end
			return found
		end
		sign.show({}, "Nobody yet")
		expect(texts("Empty")).toEqual({ "Nobody yet" })
		expect(texts("Name")).toEqual({ "", "", "" })
		sign.show({ { userId = 0, name = "Ann", value = 12 }, { userId = 0, name = "Bo", value = 7 } }, "Nobody yet")
		expect(texts("Empty")).toEqual({ "" })
		expect(texts("Place")).toEqual({ "#1", "#2", "" })
		expect(texts("Name")).toEqual({ "Ann", "Bo", "" })
		expect(texts("Value")).toEqual({ "12", "7", "" })
		expect(harmful(partsOf(sign.model))).toEqual({})
		sign.stop()
	end)
end)
