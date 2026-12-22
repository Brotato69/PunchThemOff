--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local SoundSpots = require(script.Parent.SoundSpots)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

describe("SoundSpots", function()
	it("has a sensible sound for every moment", function()
		local all = SoundSpots.all()
		expect(#all).toBe(10)
		for _, spot in all do
			expect(spot.id >= 0).toBe(true)
			expect(spot.volume >= 0 and spot.volume <= 1).toBe(true)
			expect(spot.speed > 0).toBe(true)
			expect(spot.maxAtOnce >= 1).toBe(true)
			expect(spot.farStuds == 0 or spot.farStuds > spot.nearStuds).toBe(true)
			expect(spot.source ~= "").toBe(true)
		end
	end)

	it("plays the fight sounds in the world and the match calls for this player alone", function()
		for _, spot in
			{
				SoundSpots.of("Whoosh"),
				SoundSpots.of("Boing"),
				SoundSpots.of("Hit"),
				SoundSpots.of("Clank"),
				SoundSpots.of("Splash"),
				SoundSpots.of("TileWarning"),
				SoundSpots.of("TileDrop"),
			}
		do
			expect(SoundSpots.inWorld(spot)).toBe(true)
		end
		for _, spot in { SoundSpots.of("Tick"), SoundSpots.of("Go"), SoundSpots.of("Win") } do
			expect(SoundSpots.inWorld(spot)).toBe(false)
		end
	end)

	it("gives the Roblox address of a sound, and none for a silent one", function()
		local spot = table.clone(SoundSpots.of("Hit"))
		expect(SoundSpots.assetUrl(spot)).toBe(`rbxassetid://{spot.id}`)
		spot.id = 0
		expect(SoundSpots.assetUrl(spot)).toBeNil()
	end)

	it("varies the pitch a little around the sound's own speed", function()
		local spot = SoundSpots.of("Whoosh")
		expect(SoundSpots.speed(spot, 0.5)).toBeCloseTo(spot.speed, 5)
		expect(SoundSpots.speed(spot, 0)).toBeCloseTo(spot.speed * (1 - spot.pitchJitter), 5)
		expect(SoundSpots.speed(spot, 1)).toBeCloseTo(spot.speed * (1 + spot.pitchJitter), 5)
		expect(SoundSpots.speed(spot, 7)).toBeCloseTo(spot.speed * (1 + spot.pitchJitter), 5)
	end)

	it("stops starting a sound once too many of it play at once", function()
		local spot = SoundSpots.of("Go")
		expect(SoundSpots.mayStart(spot, 0)).toBe(true)
		expect(SoundSpots.mayStart(spot, 1)).toBe(false)
	end)

	it("is loud near a sound in the world and silent far away", function()
		local spot = SoundSpots.of("Splash")
		local curve = SoundSpots.falloff(spot)
		expect(curve[0]).toBe(1)
		expect(curve[spot.nearStuds]).toBe(1)
		expect(curve[spot.farStuds]).toBe(0)
		local distances: { number } = {}
		for distance in curve do
			table.insert(distances, distance)
		end
		table.sort(distances)
		for index = 2, #distances do
			expect(curve[distances[index]] <= curve[distances[index - 1]]).toBe(true)
		end
	end)
end)
