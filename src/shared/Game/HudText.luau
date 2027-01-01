--!strict

-- What the screen says at every moment of the lobby and the match: a banner at the top (with a smaller line under it)
-- and big text in the middle (the 3-2-1, "GO!" and the winner). Only words, worked out from plain facts, so every
-- case can be tested. The HUD shows whatever this returns.
local Phase = require(script.Parent.Phase)
local Role = require(script.Parent.Role)

export type Facts = {
	phase: Phase.Phase,
	-- What this player is doing (see Role).
	role: Role.Role,
	secondsLeft: number,
	-- Players ready for the next match, and how many a match needs.
	waitingCount: number,
	minPlayers: number,
	-- The winner's name while it shows ("" when nobody won), and whether the match ended in a draw.
	winnerName: string,
	draw: boolean,
	-- Whether this player is AFK (sits out the next matches).
	afk: boolean,
	-- Whether "GO!" is showing (the first moment of the fight).
	go: boolean,
	-- How this player went out of the running match ("Anna knocked you off!"), or "" if they are not out or it is not
	-- known.
	outMessage: string,
}

export type Text = {
	-- The banner at the top, and the line under it. An empty title hides the banner.
	title: string,
	subtitle: string,
	-- The big text in the middle of the screen. Empty hides it.
	center: string,
}

local HudText = {}

local function players(count: number): string
	return if count == 1 then "1 player" else `{count} players`
end

local function text(title: string, subtitle: string, center: string): Text
	return { title = title, subtitle = subtitle, center = center }
end

-- How an AFK player joins again: the switch says "AFK: Play" then.
local AFK = "You are AFK. Tap AFK: Play to join"

-- What a player who is not in the running match is told.
local function sidelined(facts: Facts): Text
	return text("Match in progress", if facts.afk then AFK else "You join the next match", "")
end

-- How a match ended. `winnerName` is "" when nobody won.
function HudText.result(winnerName: string, draw: boolean): string
	if draw then
		return "Draw!"
	end
	return if winnerName ~= "" then `{winnerName} wins!` else "Nobody wins"
end

function HudText.describe(facts: Facts): Text
	local phase: Phase.Phase, role: Role.Role = facts.phase, facts.role

	if phase == Phase.Winner then
		return text("", "", HudText.result(facts.winnerName, facts.draw))
	end

	if Phase.isMatchPhase(facts.phase) then
		if role == Role.Out then
			local title = if facts.outMessage ~= "" then facts.outMessage else "You are out!"
			return text(title, "Watch the fight, or go back to the lobby", "")
		end
		if role ~= Role.Fighting then
			return sidelined(facts)
		end
		if phase == Phase.Intro then
			return text("", "", tostring(math.max(facts.secondsLeft, 1)))
		end
		return text("", "", if facts.go then "GO!" else "")
	end

	if phase == Phase.LobbyCountdown then
		return text(
			`Match starts in {facts.secondsLeft}`,
			if facts.afk then "You are AFK and sit this match out" else `{players(facts.waitingCount)} ready`,
			""
		)
	end

	-- Waiting for enough players. (With enough of them, the countdown starts within a second.)
	local ready = if facts.waitingCount >= facts.minPlayers
		then `{players(facts.waitingCount)} ready`
		else `{facts.waitingCount}/{facts.minPlayers} players ready`
	return text("Waiting for players", if facts.afk then AFK else ready, "")
end

-- The alive counter during a match: how many players are still in it.
function HudText.alive(count: number): string
	return if count == 1 then "1 player left" else `{count} players left`
end

-- A whole number with a comma between every three digits, as the coin counter shows it: "12,450".
function HudText.number(count: number): string
	local digits = tostring(math.max(0, math.floor(count)))
	local grouped = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	return if string.sub(grouped, 1, 1) == "," then string.sub(grouped, 2) else grouped
end

-- How long until something happens, short: "2d 5h", "3h 7m" or "12m" (never less than "1m", so it never reads 0).
function HudText.timeLeft(secondsLeft: number): string
	local left = if secondsLeft == secondsLeft then math.max(0, math.floor(secondsLeft)) else 0
	local days = left // 86400
	local hours = (left % 86400) // 3600
	local minutes = (left % 3600) // 60
	if days > 0 then
		return `{days}d {hours}h`
	elseif hours > 0 then
		return `{hours}h {minutes}m`
	end
	return `{math.max(1, minutes)}m`
end

return HudText
