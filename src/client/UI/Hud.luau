--!strict

-- What the player sees on screen in the lobby and during a match: the banner at the top (the countdown and how many
-- players are ready), the big 3-2-1, "GO!" and winner in the middle, the AFK button, the tutorial prompt, the spectating
-- bar with the Back to lobby button, and the messages about AFK and lost data. A plain first version; the styled HUD
-- comes in stage 6. It only shows the state it is given and never changes the game: its buttons ask the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local HudText = require(ReplicatedStorage.Shared.Game.HudText)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local Net = require(ReplicatedStorage.Shared.Net)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Role = require(ReplicatedStorage.Shared.Game.Role)
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideCharm = require(ReplicatedStorage.Packages.VideCharm)
local Spectator = require(script.Parent.Parent.Spectate.Spectator)
local Sync = require(script.Parent.Parent.Sync)

local create = Vide.create
local source = Vide.source
local derive = Vide.derive

local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local WHITE = Color3.new(1, 1, 1)
local OUTLINE = Color3.fromRGB(30, 36, 70)
local PANEL = Color3.fromRGB(30, 36, 70)
local RED = Color3.fromRGB(232, 64, 52)
local AFK_ON = Color3.fromRGB(255, 160, 40)
local AFK_OFF = Color3.fromRGB(90, 100, 140)
local BLUE = Color3.fromRGB(40, 140, 230)
-- How long the "you are now AFK" message stays, in seconds.
local NOTICE_SECONDS = 6

local Hud = {}

-- White text with a dark outline, readable on sand, water and sky.
local function text(props: { [any]: any }): Instance
	props.BackgroundTransparency = 1
	props.FontFace = FONT
	props.TextColor3 = props.TextColor3 or WHITE
	props.TextScaled = true
	table.insert(props, create("UIStroke")({ Color = OUTLINE, Thickness = props.StrokeThickness or 2 }))
	props.StrokeThickness = nil
	return create("TextLabel")(props)
end

local function corner(radius: number): Instance
	return create("UICorner")({ CornerRadius = UDim.new(0, radius) })
end

local function button(props: { [any]: any }): Instance
	props.FontFace = FONT
	props.TextColor3 = WHITE
	props.TextScaled = true
	props.AutoButtonColor = true
	table.insert(props, corner(12))
	table.insert(
		props,
		create("UIStroke")({ ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = OUTLINE, Thickness = 3 })
	)
	table.insert(props, create("UIPadding")({ PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }))
	return create("TextButton")(props)
end

-- How to punch, for the device the player is using.
local function punchHint(input: Enum.PreferredInput): string
	if input == Enum.PreferredInput.Touch then
		return "Tap the PUNCH button"
	elseif input == Enum.PreferredInput.Gamepad then
		return "Press X or the right trigger to punch"
	end
	return "Click, or press F, to punch"
end

-- Puts the HUD on this player's screen. `role` says what the player is doing (see MyRole). Returns a function that
-- takes it away.
function Hud.mount(
	playerGui: Instance,
	store: MatchStore.MatchStore,
	personal: Sync.Personal,
	spectator: Spectator.Spectator,
	myRole: () -> Role.Role
): () -> ()
	return Vide.mount(function()
		local phase = VideCharm.useAtom(store.phase)
		local secondsLeft = VideCharm.useAtom(store.secondsLeft)
		local waitingCount = VideCharm.useAtom(store.waitingCount)
		local winnerName = VideCharm.useAtom(store.winnerName)
		local draw = VideCharm.useAtom(store.draw)
		local afk = VideCharm.useAtom(personal.afk)
		local profile = VideCharm.useAtom(personal.profile)
		local watching = VideCharm.useAtom(spectator.watching)
		local watchedName = VideCharm.useAtom(spectator.name)
		local canSwitch = VideCharm.useAtom(spectator.canSwitch)

		local role = VideCharm.useAtom(myRole)

		-- "GO!" shows for a moment when the fight starts.
		local go = source(false)
		Vide.effect(function()
			if phase() ~= Phase.Fight then
				go(false)
				return
			end
			go(true)
			local hide = task.delay(Config.match.goShownFor, function()
				go(false)
			end)
			Vide.cleanup(function()
				task.cancel(hide)
			end)
		end)

		local words = derive(function(): HudText.Text
			return HudText.describe({
				phase = phase() :: Phase.Phase,
				role = role() :: Role.Role,
				secondsLeft = secondsLeft(),
				waitingCount = waitingCount(),
				minPlayers = Config.match.minPlayers,
				winnerName = winnerName(),
				draw = draw(),
				afk = afk(),
				go = go(),
			})
		end)

		local preferredInput = source(UserInputService.PreferredInput)
		Vide.cleanup(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			preferredInput(UserInputService.PreferredInput)
		end))

		-- The tutorial: new players (who never punched the training dummy) are asked to punch it, in the lobby.
		local showTutorial = derive(function(): boolean
			local view = profile()
			local now = role()
			return view ~= nil and not view.tutorialDone and (now == Role.Lobby or now == Role.Sidelined)
		end)

		-- The server switched this player to AFK for doing nothing.
		local afkNotice = source(false)
		local noticeCount = 0
		Vide.cleanup(Net.afkNotice:connect(function()
			noticeCount += 1
			local mine = noticeCount
			afkNotice(true)
			task.delay(NOTICE_SECONDS, function()
				if noticeCount == mine then
					afkNotice(false)
				end
			end)
		end))

		-- The player's data could not be loaded: they are told, and sent out a few seconds later.
		local leavingIn = source(0)
		Vide.cleanup(Net.dataFailed:connect(function()
			if leavingIn() > 0 then
				return
			end
			leavingIn(Config.data.failedNoticeSeconds)
			task.spawn(function()
				while leavingIn() > 1 do
					task.wait(1)
					leavingIn(leavingIn() - 1)
				end
			end)
		end))

		return create("ScreenGui")({
			Name = "Hud",
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,

			-- The banner at the top.
			create("Frame")({
				Name = "Banner",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 6),
				Size = UDim2.fromOffset(420, 66),
				BackgroundColor3 = PANEL,
				BackgroundTransparency = 0.25,
				Visible = function(): boolean
					return words().title ~= ""
				end,
				corner(14),
				text({
					Name = "Title",
					Position = UDim2.fromOffset(12, 4),
					Size = UDim2.new(1, -24, 0, 36),
					Text = function(): string
						return words().title
					end,
				}),
				text({
					Name = "Subtitle",
					Position = UDim2.fromOffset(12, 40),
					Size = UDim2.new(1, -24, 0, 20),
					StrokeThickness = 1.5,
					Text = function(): string
						return words().subtitle
					end,
				}),
			}),

			-- The big words in the middle: 3, 2, 1, GO! and the winner.
			text({
				Name = "Center",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.3),
				Size = UDim2.new(0.8, 0, 0, 110),
				StrokeThickness = 5,
				Text = function(): string
					return words().center
				end,
				Visible = function(): boolean
					return words().center ~= ""
				end,
			}),

			-- The AFK switch. A fighter in the running match does not need it.
			button({
				Name = "AfkButton",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 12, 0.5, 0),
				Size = UDim2.fromOffset(104, 46),
				BackgroundColor3 = function(): Color3
					return if afk() then AFK_ON else AFK_OFF
				end,
				Text = function(): string
					return if afk() then "AFK: ON" else "AFK: OFF"
				end,
				Visible = function(): boolean
					return role() ~= Role.Fighting
				end,
				Activated = function()
					Net.setAfk:fire(not afk())
				end,
			}),

			-- The tutorial prompt.
			create("Frame")({
				Name = "Tutorial",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.74),
				Size = UDim2.fromOffset(460, 86),
				BackgroundColor3 = RED,
				BackgroundTransparency = 0.1,
				Visible = showTutorial,
				corner(16),
				create("UIStroke")({ Color = OUTLINE, Thickness = 3 }),
				text({
					Name = "Title",
					Position = UDim2.fromOffset(12, 6),
					Size = UDim2.new(1, -24, 0, 42),
					StrokeThickness = 2.5,
					Text = "Punch the training dummy!",
				}),
				text({
					Name = "Hint",
					Position = UDim2.fromOffset(12, 52),
					Size = UDim2.new(1, -24, 0, 24),
					StrokeThickness = 1.5,
					Text = function(): string
						return punchHint(preferredInput())
					end,
				}),
			}),

			-- Spectating: who is watched, and the arrows to switch.
			create("Frame")({
				Name = "Spectate",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -24),
				Size = UDim2.fromOffset(400, 54),
				BackgroundColor3 = PANEL,
				BackgroundTransparency = 0.25,
				Visible = watching,
				corner(14),
				button({
					Name = "Previous",
					Position = UDim2.fromOffset(5, 5),
					Size = UDim2.fromOffset(44, 44),
					BackgroundColor3 = AFK_OFF,
					Text = "<",
					Visible = canSwitch,
					Activated = function()
						spectator.previous()
					end,
				}),
				text({
					Name = "Watching",
					Position = UDim2.fromOffset(56, 9),
					Size = UDim2.new(1, -112, 0, 36),
					Text = function(): string
						return `Watching {watchedName()}`
					end,
				}),
				button({
					Name = "Next",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -5, 0, 5),
					Size = UDim2.fromOffset(44, 44),
					BackgroundColor3 = AFK_OFF,
					Text = ">",
					Visible = canSwitch,
					Activated = function()
						spectator.next()
					end,
				}),
			}),

			-- A knocked-out player can go back to the lobby instead of watching.
			button({
				Name = "BackToLobby",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -86),
				Size = UDim2.fromOffset(220, 46),
				BackgroundColor3 = BLUE,
				Text = "Back to lobby",
				Visible = function(): boolean
					return role() == Role.Out
				end,
				Activated = function()
					Net.backToLobby:fire()
				end,
			}),

			-- Switched to AFK for doing nothing.
			create("Frame")({
				Name = "AfkNotice",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 84),
				Size = UDim2.fromOffset(520, 56),
				BackgroundColor3 = AFK_ON,
				BackgroundTransparency = 0.1,
				Visible = afkNotice,
				corner(14),
				text({
					Position = UDim2.fromOffset(12, 6),
					Size = UDim2.new(1, -24, 1, -12),
					StrokeThickness = 1.5,
					Text = `You did nothing for {Config.idle.matchesToAfk} matches, so you are AFK now. Tap AFK to play again.`,
				}),
			}),

			-- The player's data could not be loaded.
			create("Frame")({
				Name = "DataFailed",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.new(0, 0, 0),
				BackgroundTransparency = 0.35,
				ZIndex = 10,
				Visible = function(): boolean
					return leavingIn() > 0
				end,
				create("Frame")({
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(480, 150),
					BackgroundColor3 = PANEL,
					corner(16),
					text({
						Position = UDim2.fromOffset(16, 14),
						Size = UDim2.new(1, -32, 0, 44),
						Text = "Your data could not be loaded",
					}),
					text({
						Position = UDim2.fromOffset(16, 70),
						Size = UDim2.new(1, -32, 0, 56),
						StrokeThickness = 1.5,
						Text = function(): string
							return `To keep your progress safe, you leave the game in {leavingIn()} seconds. Please rejoin in a moment.`
						end,
					}),
				}),
			}),
		}) :: ScreenGui
	end, playerGui)
end

return Hud
