--!strict

-- Draws a glove in front of every player's character and animates it when they punch, in the glove skin and spring
-- style the player wears (test fighters wear the free defaults). It is held in front of the avatar's own chest, whatever
-- its size, just where the server lets the punch start (AvatarGeometry). A player who changes either in the Locker gets
-- the new look straight away. A glove that hit somebody stops against their body and pushes it along (GloveStop). One that
-- clashed with another, or whose punch the server stopped, springs straight back from where it is drawn. Purely for
-- looks: where the glove is drawn decides nothing (the server decides hits and clashes). It only tells where this
-- player's own glove goes, so their screen can show at once what it touches (OwnHits).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AvatarGeometry = require(ReplicatedStorage.Shared.Game.AvatarGeometry)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local GloveStop = require(ReplicatedStorage.Shared.Game.GloveStop)
local KnockRules = require(ReplicatedStorage.Shared.Game.KnockRules)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local GloveRig = require(script.Parent.GloveRig)

local GloveView = {}

-- How a glove is drawn: held by a body whose middle is here, going this way, this many studs out, in this glove skin and
-- spring style.
export type Drawn = {
	middle: Vector3,
	way: Vector3,
	extension: number,
	gloveId: string,
	springId: string,
}

export type GloveView = {
	-- Shoots this character's glove out now.
	punch: (character: Model) -> (),
	-- This character's glove springs straight back now, from where it is drawn (it clashed with another, or the server
	-- stopped the punch).
	springBack: (character: Model) -> (),
	-- This character's glove hit the body with this root part, which it touched at `point`: it is drawn no further than
	-- that body lets it.
	stopAt: (character: Model, root: BasePart, point: Vector3) -> (),
	-- Whether this character's glove is on its way out right now.
	isOut: (character: Model) -> boolean,
	-- How this character's glove is drawn right now. Nil while it shows none.
	drawn: (character: Model) -> Drawn?,
	destroy: () -> (),
}

type Entry = {
	rig: GloveRig.GloveRig,
	-- The player whose character it is (nil for a test fighter), and the glove skin and spring style the rig shows.
	owner: Player?,
	gloveId: string,
	springId: string,
	punchedAt: number?,
	-- Where this player's own punch goes, fixed when they press. Nil for everyone else's: their punch reaches this screen
	-- a little before the last bit of their movement does, so their glove goes where their body faces, and it is right
	-- once the body has come to a stop. (The server aims a punch the same way: see PunchAim.)
	direction: Vector3?,
	-- When the glove started to spring back early, and how far out it was drawn then. Nil while it did not.
	backAt: number?,
	backFrom: number,
	-- Whether this player's own glove is still on its way out, and up to where its middle got (nil: nowhere yet).
	goingOut: boolean,
	spot: Vector3?,
	-- How far out the glove was drawn last, the middle of the body that holds it (nil: no glove shows), where it is held and
	-- which way it goes, and the bodies its punch has hit.
	drawn: number,
	middle: Vector3?,
	held: Vector3?,
	way: Vector3,
	stops: { { root: BasePart, stop: GloveStop.Stop } },
}

-- The furthest a glove moves in a second, in studs: as fast as a punch starts.
local FASTEST = 2 * Config.glove.reach / Config.glove.extendTime

-- `onOwnGlove` is told every time this player's own glove has moved on its way out: from where to where its middle went.
function GloveView.start(onOwnGlove: ((from: Vector3, to: Vector3) -> ())?): GloveView
	local folder = Instance.new("Folder")
	folder.Name = "Gloves"
	folder.Parent = workspace
	local entries: { [Model]: Entry } = {}

	local function forget(character: Model)
		local entry = entries[character]
		if entry ~= nil then
			entry.rig.destroy()
			entries[character] = nil
		end
	end

	local function build(gloveId: string, springId: string): GloveRig.GloveRig
		return GloveRig.new(folder, Catalogue.gloveLook(gloveId), Catalogue.springLook(springId))
	end

	local function track(character: Model)
		if entries[character] == nil then
			local owner = Players:GetPlayerFromCharacter(character)
			local gloveId, springId = Cosmetics.wornBy(owner, "Glove"), Cosmetics.wornBy(owner, "Spring")
			entries[character] = {
				rig = build(gloveId, springId),
				owner = owner,
				gloveId = gloveId,
				springId = springId,
				punchedAt = nil,
				direction = nil,
				backAt = nil,
				backFrom = 0,
				goingOut = false,
				spot = nil,
				drawn = 0,
				middle = nil,
				held = nil,
				way = Vector3.zAxis,
				stops = {},
			}
		end
	end

	-- A player who put on another glove skin or spring style gets a new glove.
	local function restyle(entry: Entry)
		local gloveId, springId = Cosmetics.wornBy(entry.owner, "Glove"), Cosmetics.wornBy(entry.owner, "Spring")
		if gloveId ~= entry.gloveId or springId ~= entry.springId then
			entry.rig.destroy()
			entry.rig = build(gloveId, springId)
			entry.gloveId = gloveId
			entry.springId = springId
		end
	end

	-- This player's own glove, held by a body whose middle is at `middle`, is this many seconds under way.
	local function follow(entry: Entry, middle: Vector3, direction: Vector3, elapsed: number)
		local glove = Config.glove
		local held = PunchRules.heldPosition(middle, direction, glove)
		local spot = PunchRules.glovePosition(held, direction, PunchRules.outward(elapsed, glove))
		local from = entry.spot or held
		entry.spot = spot
		entry.goingOut = PunchRules.isExtending(elapsed, glove)
		if onOwnGlove ~= nil then
			onOwnGlove(from, spot)
		end
	end

	-- How far out a glove is drawn that would be this far out by now: no further than the bodies it hit let it.
	local function stopped(entry: Entry, extension: number, seconds: number): number
		if #entry.stops == 0 then
			return extension
		end
		local limit = entry.drawn
		for _, hit in entry.stops do
			if hit.root.Parent == nil then
				-- That body is gone: nothing is in the way any more.
				limit = extension
			else
				limit = math.max(limit, GloveStop.limit(hit.stop, entry.way, hit.root.Position))
			end
		end
		-- (A glove that may go further all at once does not jump.)
		return math.min(extension, limit, entry.drawn + FASTEST * seconds)
	end

	local renderName = "PunchThemOffGloves"
	-- Right after Roblox moves the characters, so the glove sticks to the body.
	RunService:BindToRenderStep(renderName, Enum.RenderPriority.Character.Value + 1, function(seconds: number)
		local now = os.clock()
		-- Every player's character in the world has a glove, from the moment it is there (see Bodies.all).
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if character ~= nil and character.Parent ~= nil then
				track(character)
			end
		end
		for character, entry in entries do
			if character.Parent == nil then
				forget(character)
				continue
			end
			restyle(entry)
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local root = character:FindFirstChild("HumanoidRootPart")
			-- No glove on a body that is down: it would float about while the body flops around.
			local down = character:GetAttribute(KnockRules.DOWN_ATTRIBUTE) == true
			if down or humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
				entry.rig.setVisible(false)
				entry.punchedAt = nil
				entry.direction = nil
				entry.backAt = nil
				entry.goingOut = false
				entry.drawn = 0
				entry.middle = nil
				table.clear(entry.stops)
				continue
			end
			local extension = 0
			local direction = PunchRules.flatDirection(root.CFrame.LookVector)
			local punchedAt = entry.punchedAt
			if punchedAt ~= nil then
				direction = entry.direction or direction
				local backAt = entry.backAt
				local over: boolean
				if backAt ~= nil then
					extension = PunchRules.springBack(entry.backFrom, now - backAt, Config.glove)
					over = now - backAt >= Config.glove.retractTime
				else
					local elapsed = now - punchedAt
					extension = PunchRules.extension(elapsed, Config.glove)
					over = elapsed >= PunchRules.duration(Config.glove)
				end
				if over then
					entry.punchedAt = nil
					entry.direction = nil
					entry.backAt = nil
					table.clear(entry.stops)
				end
			end
			-- (A body without a chest, which no Roblox avatar is, holds no glove, and cannot punch either.)
			local middle = AvatarGeometry.punchOrigin(character, humanoid, direction)
			entry.rig.setVisible(middle ~= nil)
			entry.middle = middle
			if middle ~= nil then
				entry.held = PunchRules.heldPosition(middle, direction, Config.glove)
				entry.way = direction
				if entry.goingOut and punchedAt ~= nil then
					follow(entry, middle, direction, now - punchedAt)
				end
				-- Only the wearer gets the close-up pose. Check the actual zoom so scrolling in
				-- and forced first person work alike, and spectators keep the world-space rig.
				local camera = workspace.CurrentCamera
				local firstPerson = entry.owner == Players.LocalPlayer
					and camera ~= nil
					and camera.CameraSubject == humanoid
					and camera.CameraType ~= Enum.CameraType.Scriptable
					and (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1
				-- (In first person the body itself hides a glove behind it, and the glove has to reach the middle of the
				-- picture to look like a hit.)
				if not firstPerson and entry.backAt == nil then
					extension = stopped(entry, extension, seconds)
				end
				entry.drawn = extension
				entry.rig.pose(
					CFrame.lookAt(middle, middle + direction),
					extension,
					if firstPerson then camera else nil
				)
			end
		end
	end)

	return {
		punch = function(character: Model)
			track(character)
			local entry = entries[character]
			entry.punchedAt = os.clock()
			entry.backAt = nil
			entry.goingOut = entry.owner == Players.LocalPlayer
			entry.spot = nil
			entry.drawn = 0
			table.clear(entry.stops)
			local root = character:FindFirstChild("HumanoidRootPart")
			entry.direction = if entry.owner == Players.LocalPlayer
					and root ~= nil
					and root:IsA("BasePart")
				then PunchRules.flatDirection(root.CFrame.LookVector)
				else nil
		end,
		springBack = function(character: Model)
			local entry = entries[character]
			local punchedAt = if entry ~= nil then entry.punchedAt else nil
			if entry == nil or punchedAt == nil or entry.backAt ~= nil then
				return
			end
			entry.backFrom = entry.drawn
			entry.backAt = os.clock()
			entry.goingOut = false
			table.clear(entry.stops)
		end,
		stopAt = function(character: Model, root: BasePart, point: Vector3)
			local entry = entries[character]
			local held = if entry ~= nil then entry.held else nil
			if entry == nil or held == nil or entry.punchedAt == nil or entry.backAt ~= nil then
				return
			end
			for _, hit in entry.stops do
				if hit.root == root then
					return
				end
			end
			local stop = GloveStop.new(held, entry.way, point, root.Position, Config.glove, Config.effects)
			table.insert(entry.stops, { root = root, stop = stop })
		end,
		isOut = function(character: Model): boolean
			local entry = entries[character]
			local punchedAt = if entry ~= nil then entry.punchedAt else nil
			return punchedAt ~= nil
				and entry.backAt == nil
				and PunchRules.isExtending(os.clock() - punchedAt, Config.glove)
		end,
		drawn = function(character: Model): Drawn?
			local entry = entries[character]
			local middle = if entry ~= nil then entry.middle else nil
			if entry == nil or middle == nil then
				return nil
			end
			return {
				middle = middle,
				way = entry.way,
				extension = entry.drawn,
				gloveId = entry.gloveId,
				springId = entry.springId,
			}
		end,
		destroy = function()
			RunService:UnbindFromRenderStep(renderName)
			folder:Destroy()
			table.clear(entries)
		end,
	}
end

return GloveView
