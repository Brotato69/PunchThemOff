--!strict

-- One place for messages about what the game is doing, instead of scattered `print` calls.
-- Debug and Info messages are for developers watching the Output window, Warn and Error mean something is wrong.
export type Level = "Debug" | "Info" | "Warn" | "Error"

local rank: { [Level]: number } = { Debug = 1, Info = 2, Warn = 3, Error = 4 }
local WARN_RANK = 3

local minimumRank = 2 -- Info

local Log = {}

function Log.setLevel(level: Level)
	minimumRank = rank[level]
end

local function write(level: Level, tag: string, message: string)
	if rank[level] < minimumRank then
		return
	end

	local line = `[{tag}] {message}`
	if rank[level] >= WARN_RANK then
		warn(`{level}: {line}`)
	else
		print(line)
	end
end

function Log.debug(tag: string, message: string)
	write("Debug", tag, message)
end

function Log.info(tag: string, message: string)
	write("Info", tag, message)
end

function Log.warn(tag: string, message: string)
	write("Warn", tag, message)
end

function Log.error(tag: string, message: string)
	write("Error", tag, message)
end

return Log
