--!strict

-- Where a controller's selection goes when the HUD's windows open and close (a keyboard can walk over the buttons in the
-- same way). It moves into a window that opens, onto the button that window starts on. It cannot walk out of the window
-- (see INSIDE). When the window closes, it goes back to the button that opens it. A player who uses a mouse or a thumb
-- has no selection, and notices nothing.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Vide = require(ReplicatedStorage.Packages.Vide)

-- One of the HUD's menus: the name of the button that opens it, of its window, and of the button in the window that the
-- selection starts on.
export type Menu = {
	button: string,
	window: string,
	first: () -> string,
}

local Focus = {}

-- For the list part of a window's props: a selection in the window stays in it.
Focus.INSIDE = {
	SelectionGroup = true,
	SelectionBehaviorUp = Enum.SelectionBehavior.Stop,
	SelectionBehaviorDown = Enum.SelectionBehavior.Stop,
	SelectionBehaviorLeft = Enum.SelectionBehavior.Stop,
	SelectionBehaviorRight = Enum.SelectionBehavior.Stop,
} :: any

-- Whether something on the screen can be seen: it is in a layer that is on, and nothing around it is hidden.
function Focus.isShown(object: Instance): boolean
	local now: Instance? = object
	while now ~= nil do
		if now:IsA("LayerCollector") then
			return now.Enabled
		elseif now:IsA("GuiObject") and not now.Visible then
			return false
		end
		now = now.Parent
	end
	return false
end

-- The first button with this name in `room` that can be seen and selected.
function Focus.find(room: Instance, name: string): GuiObject?
	for _, object in room:GetDescendants() do
		if object.Name == name and object:IsA("GuiButton") and object.Selectable and Focus.isShown(object) then
			return object
		end
	end
	return nil
end

-- Moves the selection into `room`, something small that opened over a window, onto its button called `first`; and back
-- once it has gone: to where it was, or to the window's cross when that cannot be seen any more (the Locker opens the
-- shop with an item on top of it). For use in a Vide scope that lasts as long as `room` shows.
function Focus.visit(room: Instance, first: string)
	local before = GuiService.SelectedObject
	if before == nil and UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then
		return
	end
	local behind: Instance? = nil
	local moving = task.defer(function()
		behind = room.Parent
		GuiService.SelectedObject = Focus.find(room, first) or before
	end)
	Vide.cleanup(function()
		if coroutine.status(moving) == "suspended" then
			task.cancel(moving)
		end
		if before ~= nil and Focus.isShown(before) then
			GuiService.SelectedObject = before
		else
			GuiService.SelectedObject = if behind ~= nil then Focus.find(behind, "Close") else nil
		end
	end)
end

-- Moves the selection along with `open`, the menu that is open ("" for none). For use inside the Vide component that
-- makes the buttons and the windows, which are in `gui` by the time the first menu opens.
function Focus.follow(gui: () -> Instance?, open: () -> string, menus: { [string]: Menu })
	local last = ""
	-- Whether the player was walking over the buttons before the first window opened.
	local wasSelecting = false

	local function move(from: string, to: string)
		local screen = gui()
		if screen == nil then
			return
		end
		if to == "" then
			local menu: Menu? = menus[from]
			local home = if wasSelecting and menu ~= nil then Focus.find(screen, menu.button) else nil
			GuiService.SelectedObject = home
			return
		end
		if not wasSelecting and UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then
			return
		end
		local menu: Menu? = menus[to]
		local window = if menu ~= nil then screen:FindFirstChild(menu.window, true) else nil
		if menu == nil or window == nil then
			return
		end
		-- (Something in the window may have taken it already: the shop can open with an item on top of it.)
		local selected = GuiService.SelectedObject
		if selected ~= nil and selected:IsDescendantOf(window) and Focus.isShown(selected) then
			return
		end
		GuiService.SelectedObject = Focus.find(window, menu.first()) or Focus.find(window, "Close")
	end

	Vide.effect(function()
		local now = open()
		local before = last
		last = now
		if now == before then
			return
		end
		if before == "" then
			wasSelecting = GuiService.SelectedObject ~= nil
		end
		-- After a moment, once everything shows or is hidden as it should be.
		local moving = task.defer(move, before, now)
		Vide.cleanup(function()
			if coroutine.status(moving) == "suspended" then
				task.cancel(moving)
			end
		end)
	end)
end

return Focus
