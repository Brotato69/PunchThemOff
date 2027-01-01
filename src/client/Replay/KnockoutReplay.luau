--!strict

-- The knockout replay: a player who is punched into the water sees it again right after, in slow motion, as a short film
-- on their own screen, and then goes back to the lobby. This part decides when there is one. It records the fight around
-- the player (ReplayRecorder), and when the server says that a punch threw them into the water (Net.knockoutReplay), it
-- waits until they splash on this screen too and plays the film (ReplayView).
--
-- It is only a film. The server has already decided everything, and the match goes on for everyone else. A new body, a
-- new match or the lobby always ends it at once, and when something was not seen well enough, there is simply no film and
-- the player watches the fight, as always. One film a match at most.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Charm = require(ReplicatedStorage.Packages.Charm)
local Config = require(ReplicatedStorage.Shared.Config)
local Feed = require(ReplicatedStorage.Shared.Game.Feed)
local HudText = require(ReplicatedStorage.Shared.Game.HudText)
local Log = require(ReplicatedStorage.Shared.Log)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local Net = require(ReplicatedStorage.Shared.Net)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local ReplayFilm = require(ReplicatedStorage.Shared.Game.ReplayFilm)
local Safely = require(ReplicatedStorage.Shared.Safely)
local GloveView = require(script.Parent.Parent.Punch.GloveView)
local Settings = require(script.Parent.Parent.Settings)
local ReplayRecorder = require(script.Parent.ReplayRecorder)
local ReplayView = require(script.Parent.ReplayView)

local KnockoutReplay = {}

-- A word from the server that is older than this, in seconds, is not about now.
local OLDEST_WORD = 2
-- The film is over this long before everyone goes back to the lobby, in seconds.
local SPARE_SECONDS = 0.1

-- `setReplaying` is told whether there is a film on this screen, from the server's word until the player is in the lobby
-- or watches the match.
function KnockoutReplay.start(
	store: MatchStore.MatchStore,
	settings: Settings.Settings,
	gloves: GloveView.GloveView,
	setReplaying: (on: boolean) -> ()
)
	local tuning = Config.knockoutReplay
	if not tuning.enabled then
		return
	end
	local player = Players.LocalPlayer
	local id = tostring(player.UserId)
	local recorder = ReplayRecorder.new(store, gloves.drawn)
	-- (Something that went wrong once would go wrong every time: no more films this visit.)
	local broken = false
	-- Whether this match had its film, and which one is being made or shown now (every new one gets a number).
	local used = false
	local number = 0
	local view: ReplayView.ReplayView? = nil
	-- Whether the film has taken the player to the lobby, and only the wave still shows.
	local goingBack = false
	local message = ""
	local winnerSince = 0

	local function finish()
		number += 1
		view = nil
		goingBack = false
		recorder.clear()
		setReplaying(false)
	end
	local function stop()
		local current = view
		if current ~= nil then
			current.stop()
		else
			finish()
		end
	end

	local function guarded(work: () -> ())
		if not broken and not Safely.run("KnockoutReplay", work) then
			broken = true
			stop()
		end
	end

	-- After the bodies and the gloves are where they are drawn (see GloveView).
	RunService:BindToRenderStep("PunchThemOffReplay", Enum.RenderPriority.Character.Value + 2, function()
		guarded(function()
			recorder.record(os.clock(), store.phase() == Phase.Fight and store.alive()[id] == true and not used)
		end)
	end)

	Net.hit:connect(
		function(
			attacker: number,
			victim: Model,
			point: Vector3,
			damageAfter: number,
			_press: number,
			direction: Vector3,
			place: Vector3
		)
			if victim == player.Character and store.phase() == Phase.Fight and not used then
				guarded(function()
					recorder.hit(attacker, point, place, direction, damageAfter, os.clock())
				end)
			end
		end
	)

	-- Who did it, as the HUD says it.
	Net.feed:connect(function(event: Feed.Event)
		message = Feed.messageFor(event, player.UserId) or message
	end)

	local function play(by: number, place: Vector3)
		local hit = recorder.last()
		if hit == nil or hit.by ~= by then
			Log.debug("KnockoutReplay", "No film: the punch was not seen")
			return
		end
		used = true
		number += 1
		local mine = number
		local function isNeeded(): boolean
			return number == mine
		end
		setReplaying(true)
		local wordAt = os.clock()
		local cast = ReplayView.cast(hit, isNeeded)
		-- Until they splash on this screen, which draws them a little later than they are.
		while isNeeded() and hit.landedAt == nil and os.clock() - wordAt < tuning.landingWait do
			task.wait()
		end
		if not isNeeded() then
			return
		end
		local landedAt = hit.landedAt
		if landedAt ~= nil then
			-- (First they see their own splash for a moment.)
			task.wait(landedAt + tuning.startDelay - os.clock())
			if not isNeeded() then
				return
			end
		end
		local film, fault = ReplayFilm.make(hit, place, tuning)
		if film == nil or cast == nil then
			Log.debug("KnockoutReplay", `No film: {fault or "the players could not be copied"}`)
			finish()
			return
		end
		view = ReplayView.play(
			{
				film = film,
				calm = not settings.screenShake(),
			},
			cast,
			{
				-- (The film lies over the winner's name.)
				message = function(): string
					local told = if message ~= "" then message else "You were knocked off!"
					if store.phase() ~= Phase.Winner then
						return told
					end
					return `{told} {HudText.result(store.winnerName(), store.draw())}`
				end,
				secondsLeft = function(): number
					if store.phase() ~= Phase.Winner then
						return math.huge
					end
					return winnerSince + Config.match.winnerShownFor - SPARE_SECONDS - os.clock()
				end,
				canWatch = function(): boolean
					return store.phase() == Phase.Fight
				end,
				goBack = function()
					goingBack = true
					-- (Only the server can do that, and only once a match. If everyone goes back anyway, it does nothing.)
					Net.backToLobby:fire()
				end,
				watch = function()
					setReplaying(false)
				end,
				closed = finish,
			}
		)
	end

	Net.knockoutReplay:connect(function(by: number, place: Vector3, sentAt: number)
		local phase = store.phase()
		if
			used
			or math.abs(workspace:GetServerTimeNow() - sentAt) > OLDEST_WORD
			or (phase ~= Phase.Fight and phase ~= Phase.Winner)
			or store.fighters()[id] ~= true
		then
			return
		end
		guarded(function()
			play(by, place)
		end)
	end)

	player.CharacterAdded:Connect(function()
		message = ""
		local current = view
		if current ~= nil and goingBack then
			current.arrived()
			setReplaying(false)
		else
			stop()
		end
	end)
	Charm.subscribe(store.phase, function(phase: string)
		if phase == Phase.Winner then
			winnerSince = os.clock()
		elseif phase == Phase.Intro then
			used = false
			stop()
		elseif phase ~= Phase.Fight and not goingBack then
			-- Everyone is in the lobby.
			stop()
		end
	end)
end

return KnockoutReplay
