--!strict

-- The Quests window (stage 9): today's three daily quests and this week's three weekly quests side by side, each with
-- what it pays and a bar of how far the player is, and when each kind starts again. Under them the weekly box: finishing
-- every weekly quest earns one, the box's odds are shown, and the Open button opens one. Opening shakes the box until
-- the server answers, then shows what was in it. Quests pay the moment they are done, so there is nothing to claim.
--
-- The server counts the quests and decides what is in a box (see Quests, Boxes and ProgressService); the window only
-- shows the player's data and asks to open a box.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Calendar = require(ReplicatedStorage.Shared.Game.Calendar)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local ProgressText = require(ReplicatedStorage.Shared.Game.ProgressText)
local Quests = require(ReplicatedStorage.Shared.Game.Quests)
local RewardNotes = require(ReplicatedStorage.Shared.Game.RewardNotes)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ProgressActions = require(script.Parent.Parent.Progress.ProgressActions)
local BoxArt = require(script.Parent.BoxArt)
local Clock = require(script.Parent.Clock)
local Focus = require(script.Parent.Focus)
local ItemArt = require(script.Parent.ItemArt)
local MenuWindow = require(script.Parent.MenuWindow)
local Style = require(script.Parent.Style)
local ShopStyle = require(script.Parent.Shop.ShopStyle)

local create = Vide.create
local source = Vide.source
local derive = Vide.derive

-- The window's largest size, the height of the weekly box's strip, the gap between things, the height of a list's
-- heading and of a quest's contents, in pixels.
local LARGEST = Vector2.new(780, 560)
local STRIP_HEIGHT = 76
local GAP = 10
local HEADING_HEIGHT = 30
local ROW_CONTENT = 48
-- The box shakes for at least this long when opened, even if the server answers sooner, and this much each way.
local SHAKE_SECONDS = 0.7
local SHAKE_DEGREES = 12
-- What was in the box pops in: it starts this much smaller and grows to its size in this many seconds.
local REVEAL_SCALE = 0.3
local REVEAL_SECONDS = 0.35

export type Props = {
	profile: () -> PlayerProfile.View?,
	visible: () -> boolean,
	-- The size of the screen in the HUD's units (see UiScale.window).
	area: () -> Vector2,
	onClose: () -> (),
}

-- The box being opened: shaking while the server is asked, then what was in it.
type Reveal = {
	shown: boolean,
	item: string,
	coins: number,
}

local function QuestsWindow(props: Props): Instance
	local message, say = MenuWindow.messages()
	local clock = Clock.ticking(props.visible)
	local day = derive(function(): number
		return Calendar.dayOf(clock())
	end)
	local week = derive(function(): number
		return Calendar.weekOf(clock())
	end)
	-- The player's quests as they stand today (fresh ones if a new day or week began since their data was last updated).
	local quests = derive(function(): Quests.QuestData
		local view = props.profile()
		if view == nil then
			return Quests.new(day(), week())
		end
		return Quests.current(view.quests, day(), week())
	end)
	local boxes = derive(function(): number
		return quests().boxes
	end)

	local function questRow(quest: Config.Quest, order: number): Instance
		local done = derive(function(): boolean
			return Quests.isDone(quests(), quest)
		end)
		return MenuWindow.card({
			Name = quest.id,
			LayoutOrder = order,
			Size = UDim2.new(1, 0, 1 / 3, -GAP * 2 / 3),
			BackgroundColor3 = function(): Color3
				return if done() then ShopStyle.WORN else ShopStyle.CARD
			end,
			Radius = 12,
			EdgeThickness = 2,
			create("Frame")({
				Name = "Contents",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10, 0.5, 0),
				Size = UDim2.new(1, -20, 0, ROW_CONTENT),
				BackgroundTransparency = 1,
				ShopStyle.text({
					Name = "Task",
					Size = UDim2.new(0.56, 0, 0, 20),
					TextXAlignment = Enum.TextXAlignment.Left,

					Text = RewardNotes.questText(quest),
				}),
				ShopStyle.text({
					Name = "Reward",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.new(0.44, -6, 0, 18),
					TextXAlignment = Enum.TextXAlignment.Right,

					TextColor3 = ShopStyle.WARNING,
					Text = RewardNotes.amounts(quest.coins, quest.xp),
				}),
				create("Frame")({
					Name = "Bar",
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					Size = UDim2.new(1, 0, 0, 18),
					BackgroundColor3 = ShopStyle.MINT,
					BorderSizePixel = 0,
					create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
					create("UIStroke")({ Color = ShopStyle.LAGOON, Thickness = 1.5 }),
					create("Frame")({
						Name = "Fill",
						Size = function(): UDim2
							return UDim2.fromScale(Quests.progressOf(quests(), quest) / quest.goal, 1)
						end,
						BackgroundColor3 = function(): Color3
							return if done() then ShopStyle.GREEN else ShopStyle.TURQUOISE
						end,
						BorderSizePixel = 0,
						create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
					}),
					ShopStyle.text({
						Name = "Progress",
						Position = UDim2.fromOffset(6, 1),
						Size = UDim2.new(1, -12, 1, -2),

						Text = function(): string
							if done() then
								return "Done!"
							end
							return ProgressText.progress(Quests.progressOf(quests(), quest), quest.goal)
						end,
					}),
				}),
			}),
		})
	end

	-- The daily or weekly quests, on the left (`side` 0) or the right (1), with when they start again.
	local function questList(name: string, entries: { Config.Quest }, newIn: () -> number, side: number): Instance
		local rows: { Instance } = {}
		for order, quest in entries do
			table.insert(rows, questRow(quest, order))
		end
		return create("Frame")({
			Name = name,
			AnchorPoint = Vector2.new(side, 0),
			Position = UDim2.fromScale(side, 0),
			Size = UDim2.new(0.5, -GAP / 2, 1, -STRIP_HEIGHT - GAP),
			BackgroundTransparency = 1,
			ShopStyle.text({
				Name = "Heading",
				Size = UDim2.new(0.5, 0, 0, HEADING_HEIGHT),
				TextXAlignment = Enum.TextXAlignment.Left,
				Headline = true,

				Text = name,
			}),
			ShopStyle.text({
				Name = "NewIn",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 0, 0, 6),
				Size = UDim2.new(0.5, 0, 0, 20),
				TextXAlignment = Enum.TextXAlignment.Right,

				TextColor3 = ShopStyle.SOFT,
				Text = function(): string
					return ProgressText.newIn(newIn())
				end,
			}),
			create("Frame")({
				Name = "Rows",
				Position = UDim2.fromOffset(0, HEADING_HEIGHT + 4),
				Size = UDim2.new(1, 0, 1, -HEADING_HEIGHT - 4),
				BackgroundTransparency = 1,
				create("UIListLayout")({
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, GAP),
				}),
				rows,
			}),
		})
	end

	-- Opening a box: the box shakes until the server answers (and at least SHAKE_SECONDS), then what was in it shows.
	local reveal = source(nil :: Reveal?)
	local busy = false
	local function open()
		if busy then
			return
		end
		if boxes() <= 0 then
			say(ProgressText.afterOpen("NoBox"))
			return
		end
		busy = true
		reveal({ shown = false, item = "", coins = 0 })
		local started = os.clock()
		task.spawn(function()
			local answer = ProgressActions.openBox()
			local left = SHAKE_SECONDS - (os.clock() - started)
			if left > 0 then
				task.wait(left)
			end
			busy = false
			if answer.result == "Opened" and reveal() ~= nil then
				reveal({ shown = true, item = answer.item, coins = answer.coins })
			else
				reveal(nil)
				if answer.result ~= "Opened" then
					say(ProgressText.afterOpen(answer.result))
				end
			end
		end)
	end
	-- An open reveal is put away when the window closes.
	Vide.effect(function()
		if not props.visible() then
			reveal(nil)
		end
	end)
	local function shown(): boolean
		local now = reveal()
		return now ~= nil and now.shown
	end
	local function revealedItem(): Catalogue.Item?
		local now = reveal()
		return if now ~= nil and now.shown then Catalogue.item(now.item) else nil
	end

	-- The box shakes while it is being opened.
	local shakingBox = create("Frame")({
		Name = "Shaking",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(130, 130),
		BackgroundTransparency = 1,
		Visible = function(): boolean
			local now = reveal()
			return now ~= nil and not now.shown
		end,
		BoxArt.draw(130),
	}) :: Frame
	local shake = TweenService:Create(
		shakingBox,
		TweenInfo.new(0.09, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Rotation = SHAKE_DEGREES }
	)
	Vide.effect(function()
		local now = reveal()
		if now ~= nil and not now.shown then
			shakingBox.Rotation = -SHAKE_DEGREES
			shake:Play()
		else
			shake:Cancel()
			shakingBox.Rotation = 0
		end
	end)
	Vide.cleanup(function()
		shake:Cancel()
	end)
	local pop = create("UIScale")({ Scale = 1 }) :: UIScale
	Vide.effect(function()
		if shown() then
			pop.Scale = REVEAL_SCALE
			TweenService
				:Create(
					pop,
					TweenInfo.new(REVEAL_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Scale = 1 }
				)
				:Play()
		end
	end)

	local revealView = create("TextButton")({
		Name = "Reveal",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Style.OUTLINE,
		BackgroundTransparency = 0.35,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		ZIndex = 10,
		Visible = function(): boolean
			return reveal() ~= nil
		end,
		-- A press next to the box puts it away, once it is open.
		Activated = function()
			if shown() then
				reveal(nil)
			end
		end,
		Style.corner(18),
		Style.panel({
			Name = "Box",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(400, 290),
			Radius = 16,
			EdgeThickness = 4,
			Focus.INSIDE,
			-- Takes a press on the box itself, which would otherwise go through to the button behind it.
			create("TextButton")({
				Name = "Catcher",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Selectable = false,
				Text = "",
				ZIndex = 0,
			}),
			shakingBox,
			Style.text({
				Name = "Opening",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -24),
				Size = UDim2.new(1, -40, 0, 34),
				Comic = true,
				StrokeThickness = 2.5,
				Text = "Opening...",
				Visible = function(): boolean
					local now = reveal()
					return now ~= nil and not now.shown
				end,
			}),
			-- What was in it.
			create("Frame")({
				Name = "Item",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Visible = shown,
				create("Frame")({
					Name = "Prize",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.fromOffset(200, 14),
					Size = UDim2.fromOffset(120, 120),
					BackgroundTransparency = 1,
					pop,
					create("Frame")({
						Name = "Glow",
						Size = UDim2.fromScale(1, 1),
						BackgroundColor3 = function(): Color3
							local item = revealedItem()
							return if item ~= nil then Catalogue.rarityColor(item.rarity) else Style.GREY
						end,
						BackgroundTransparency = 0.45,
						BorderSizePixel = 0,
						create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
					}),
					create("Frame")({
						Name = "Picture",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(0.8, 0.8),
						BackgroundTransparency = 1,
						ItemArt.live(function(): string
							local now = reveal()
							return if now ~= nil and now.shown then now.item else ""
						end, 96),
					}),
				}),
				Style.text({
					Name = "Rarity",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.fromOffset(200, 140),
					Size = UDim2.new(1, -40, 0, 20),
					StrokeThickness = 1.5,
					TextColor3 = function(): Color3
						local item = revealedItem()
						return if item ~= nil then Catalogue.rarityColor(item.rarity) else Style.GREY
					end,
					Text = function(): string
						local item = revealedItem()
						return if item ~= nil then string.upper(item.rarity) else ""
					end,
				}),
				Style.text({
					Name = "ItemName",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.fromOffset(200, 162),
					Size = UDim2.new(1, -40, 0, 34),
					Comic = true,
					StrokeThickness = 2.5,
					Text = function(): string
						local now = reveal()
						if now == nil or not now.shown then
							return ""
						end
						local name = ProgressText.opened(now.item, now.coins)
						return name
					end,
				}),
				Style.text({
					Name = "Line",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.fromOffset(200, 198),
					Size = UDim2.new(1, -40, 0, 22),
					StrokeThickness = 1.5,
					TextColor3 = Style.YELLOW,
					Text = function(): string
						local now = reveal()
						if now == nil or not now.shown then
							return ""
						end
						local _, line = ProgressText.opened(now.item, now.coins)
						return line
					end,
				}),
				Style.button({
					Name = "Ok",
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -14),
					Size = UDim2.fromOffset(150, 44),
					BackgroundColor3 = Style.GREEN,
					Text = "Nice!",
					Activated = function()
						reveal(nil)
					end,
				}),
			}),
		}),
	})
	Vide.effect(function()
		if shown() then
			Focus.visit(revealView, "Ok")
		end
	end)

	return MenuWindow.new({
		name = "QuestsWindow",
		title = "Quests",
		visible = props.visible,
		area = props.area,
		largest = LARGEST,
		onClose = props.onClose,
		message = function(): string
			local notice = message()
			if notice ~= "" then
				return notice
			end
			local completed = 0
			for _, quest in Config.quests.daily do
				if Quests.isDone(quests(), quest) then
					completed += 1
				end
			end
			return `Daily quests completed  {completed} / {#Config.quests.daily}`
		end,
		extras = { revealView },
		body = {
			questList("Daily", Config.quests.daily, function(): number
				return Calendar.dayStartsAt(day() + 1) - clock()
			end, 0),
			questList("Weekly", Config.quests.weekly, function(): number
				return Calendar.weekStartsAt(week() + 1) - clock()
			end, 1),
			-- The weekly box.
			MenuWindow.card({
				Name = "WeeklyBox",
				EdgeColor = ShopStyle.TURQUOISE,
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, STRIP_HEIGHT),
				BackgroundColor3 = ShopStyle.NAVY,
				Radius = 14,
				create("Frame")({
					Name = "Picture",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 10, 0.5, 0),
					Size = UDim2.fromOffset(62, 62),
					BackgroundTransparency = 1,
					BoxArt.draw(62),
				}),
				Style.text({
					Name = "Title",
					Position = UDim2.fromOffset(84, 6),
					Size = UDim2.new(1, -270, 0, 22),
					TextXAlignment = Enum.TextXAlignment.Left,
					Comic = true,
					StrokeThickness = 2,
					Text = "Weekly box",
				}),
				Style.text({
					Name = "Status",
					Position = UDim2.fromOffset(84, 30),
					Size = UDim2.new(1, -270, 0, 18),
					TextXAlignment = Enum.TextXAlignment.Left,
					StrokeThickness = 1.5,
					TextColor3 = function(): Color3
						return if quests().setDone then Style.YELLOW else Style.WHITE
					end,
					Text = function(): string
						local mine = quests()
						local done = 0
						for _, quest in Config.quests.weekly do
							if Quests.isDone(mine, quest) then
								done += 1
							end
						end
						return ProgressText.boxStatus(done, #Config.quests.weekly, mine.setDone)
					end,
				}),
				Style.text({
					Name = "Odds",
					Position = UDim2.fromOffset(84, 52),
					Size = UDim2.new(1, -270, 0, 16),
					TextXAlignment = Enum.TextXAlignment.Left,
					StrokeThickness = 1.5,
					TextColor3 = Style.XP,
					Text = `One shop item: {ProgressText.odds()}`,
				}),
				Style.button({
					Name = "Open",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -14, 0.5, 0),
					Size = UDim2.fromOffset(150, 46),
					BackgroundColor3 = function(): Color3
						return if boxes() > 0 then Style.GREEN else Style.GREY
					end,
					Text = function(): string
						return ProgressText.openButton(boxes())
					end,
					Activated = open,
				}),
			}),
		},
	})
end

return QuestsWindow
