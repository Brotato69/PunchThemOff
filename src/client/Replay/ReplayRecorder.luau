--!strict

-- The recorder of the knockout replay. While this player fights, their screen remembers the last moments of every
-- fighter near them: where each part of a body was drawn, and how its glove was. When they are punched, it goes on with
-- the two players it is about until the one who was hit is in the water, and notes how the platform looked. It only looks:
-- nothing leaves this player's device, and nothing is copied before the server says that the punch knocked them off.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Config = require(ReplicatedStorage.Shared.Config)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local ReplayFilm = require(ReplicatedStorage.Shared.Game.ReplayFilm)
local ReplayPose = require(ReplicatedStorage.Shared.Game.ReplayPose)
local ReplayRules = require(ReplicatedStorage.Shared.Game.ReplayRules)
local GloveView = require(script.Parent.Parent.Punch.GloveView)

local ReplayRecorder = {}

export type ReplayRecorder = {
	-- Remembers this moment. Call it on every frame, once the bodies and the gloves are where they are drawn. Not
	-- `fighting`: it only goes on with the last hit.
	record: (now: number, fighting: boolean) -> (),
	-- This player was hit just now: the glove went this way and touched them at `point`, when the middle of their body was
	-- at `place`.
	hit: (by: number, point: Vector3, place: Vector3, way: Vector3, damageAfter: number, now: number) -> (),
	-- The last hit, as far as it was recorded.
	last: () -> ReplayFilm.Hit?,
	-- Forgets everything.
	clear: () -> (),
}

local function newTrack(body: Model, root: BasePart): ReplayFilm.Track
	local parts: { BasePart } = {}
	local solid: { number } = {}
	for _, item in body:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(parts, item)
			if item.Parent == body and item ~= root then
				table.insert(solid, #parts)
			end
		end
	end
	local number = table.find(parts, root) or 1
	return {
		body = body,
		parts = parts,
		root = number,
		solid = solid,
		links = ReplayPose.links(body, parts, number),
		times = {},
		looks = {},
	}
end

-- `drawnGlove` says how a character's glove is drawn right now (see GloveView).
function ReplayRecorder.new(
	store: MatchStore.MatchStore,
	drawnGlove: (character: Model) -> GloveView.Drawn?
): ReplayRecorder
	local settings = Config.knockoutReplay
	local player = Players.LocalPlayer
	local waterTop = Config.arena.center.Y - Config.arena.heightAboveWater
	local tracks: { [Model]: ReplayFilm.Track } = {}
	local last: ReplayFilm.Hit? = nil
	local lastAt = -math.huge

	local function isKept(track: ReplayFilm.Track): boolean
		return last ~= nil and (track == last.victim or track == last.puncher)
	end

	-- Adds how a body is drawn now. `history`: how much of the past to keep, in seconds.
	local function look(track: ReplayFilm.Track, now: number, history: number)
		local times, looks = track.times, track.looks
		-- (What is forgotten makes room for what is new.)
		local spare: ReplayFilm.Look? = nil
		while #times > 1 and times[2] < now - history do
			table.remove(times, 1)
			spare = table.remove(looks, 1)
		end
		local seen: ReplayFilm.Look = spare or { places = table.create(#track.parts), glove = nil }
		for index, part in track.parts do
			seen.places[index] = part.CFrame
		end
		seen.glove = drawnGlove(track.body)
		table.insert(times, now)
		table.insert(looks, seen)
	end

	local function watchHit(hit: ReplayFilm.Hit, now: number)
		local landedAt = hit.landedAt
		if landedAt ~= nil and now - landedAt > settings.plungeSeconds then
			return
		elseif landedAt == nil and now - hit.at > settings.maxHitAge + settings.landingWait then
			-- It was no knockout: they are back on their feet.
			last = nil
			return
		end
		for _, track in { hit.victim, hit.puncher } do
			if track.body.Parent ~= nil then
				look(track, now, math.huge)
			end
		end
		local root = hit.victim.parts[hit.victim.root]
		if landedAt == nil and root.Parent ~= nil and ReplayRules.bottom(root.CFrame, root.Size) <= waterTop then
			hit.landedAt = now
			hit.landing = Vector3.new(root.Position.X, waterTop, root.Position.Z)
		end
	end

	local function record(now: number, fighting: boolean)
		-- (A little early is fine: frames never come exactly on time.)
		if now - lastAt < 0.9 / settings.sampleHz then
			return
		end
		lastAt = now
		if last ~= nil then
			watchHit(last, now)
		end
		local _, me = Bodies.living(player.Character)
		if fighting and me ~= nil then
			for id in store.alive() do
				local body = Bodies.find(tonumber(id) or 0)
				local _, root = Bodies.living(body)
				if body == nil or root == nil or (root.Position - me.Position).Magnitude > settings.recordStuds then
					continue
				end
				local track = tracks[body] or newTrack(body, root)
				tracks[body] = track
				-- (A body with too many parts is not recorded.)
				if #track.parts <= settings.maxPartsPerBody and not isKept(track) then
					look(track, now, settings.historySeconds)
				end
			end
		end
		-- Whoever is gone, or was not near for a while, is forgotten.
		for body, track in tracks do
			local seen = track.times[#track.times] or now
			if body.Parent == nil or (now - seen > settings.historySeconds and not isKept(track)) then
				tracks[body] = nil
			end
		end
	end

	-- The platform, part by part, without copying anything yet.
	local function platform(): { ReplayFilm.Piece }
		local pieces: { ReplayFilm.Piece } = {}
		local arena = Workspace:FindFirstChild("Arena")
		for _, part in if arena ~= nil then arena:GetDescendants() else {} do
			if part:IsA("BasePart") and #pieces < settings.maxArenaParts then
				table.insert(pieces, {
					part = part,
					cframe = part.CFrame,
					color = part.Color,
					transparency = part.Transparency,
				})
			end
		end
		return pieces
	end

	return {
		record = record,
		hit = function(by: number, point: Vector3, place: Vector3, way: Vector3, damageAfter: number, now: number)
			-- (Never an older hit than the last one, also when this one was not seen well enough.)
			last = nil
			local mine = player.Character
			local theirs = Bodies.find(by)
			local victim: ReplayFilm.Track? = if mine ~= nil then tracks[mine] else nil
			local puncher: ReplayFilm.Track? = if theirs ~= nil then tracks[theirs] else nil
			if victim == nil or puncher == nil or victim == puncher or #victim.times == 0 or #puncher.times == 0 then
				return
			end
			last = {
				at = now,
				by = by,
				point = point,
				place = place,
				way = way,
				damage = damageAfter,
				victim = victim,
				puncher = puncher,
				platform = platform(),
				landedAt = nil,
				landing = nil,
			}
		end,
		last = function(): ReplayFilm.Hit?
			return last
		end,
		clear = function()
			last = nil
			table.clear(tracks)
		end,
	}
end

return ReplayRecorder
