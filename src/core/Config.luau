--!strict
-- Project settings: defaults, validation, and performance presets.
local Util = require("./Util")

local Config = {}

Config.VERSION = "0.9.0"
Config.API_VERSION = 1
Config.ICON = "" -- toolbar image; set once the icon has been uploaded

-- Starting points only. Roblox does not publish universal requirements, and
-- Studio on a desktop PC does not behave like a player's device.
Config.PRESETS = {
	mobile = { minClientFps = 30, maxFrameMsP95 = 40, maxClientMemoryMb = 1200, maxServerHeartbeatMsP95 = 25, maxLoadSeconds = 20 },
	general = { minClientFps = 45, maxFrameMsP95 = 28, maxClientMemoryMb = 2500, maxServerHeartbeatMsP95 = 22, maxLoadSeconds = 20 },
	desktop = { minClientFps = 55, maxFrameMsP95 = 20, maxClientMemoryMb = 4000, maxServerHeartbeatMsP95 = 20, maxLoadSeconds = 25 },
	cinematic = { minClientFps = 28, maxFrameMsP95 = 45, maxClientMemoryMb = 4000, maxServerHeartbeatMsP95 = 25, maxLoadSeconds = 40 },
} :: { [string]: { [string]: number } }

Config.PRESET_ORDER = { "mobile", "general", "desktop", "cinematic" }

Config.DEFAULTS = {
	defaultTimeout = 30, -- seconds one test may take
	defaultRetries = 0, -- extra attempts after a failure
	seed = 1, -- seed for t.random
	failOnRuntimeErrors = false, -- a script error during a test fails that test
	collectWarnings = true,
	collectPerformance = true,
	redactSecrets = true,
	historyLimit = 20, -- saved runs per project
	versionLabel = "",
	preset = "general",
	thresholds = Util.copy(Config.PRESETS.general),
	companionPort = 34873,
} :: { [string]: any }

local RANGES: { [string]: { number } } = {
	defaultTimeout = { 1, 3600 },
	defaultRetries = { 0, 10 },
	seed = { 0, 2 ^ 31 - 1 },
	historyLimit = { 1, 50 },
	companionPort = { 1024, 65535 },
}
local WHOLE = { defaultRetries = true, seed = true, historyLimit = true, companionPort = true }

-- Returns a complete, valid config plus a list of problems it corrected.
function Config.resolve(input: any): ({ [string]: any }, { string })
	local problems = {}
	local result = Util.copy(Config.DEFAULTS)
	if input == nil then return result, problems end
	if type(input) ~= "table" then return result, { "Settings must be a table; defaults were used." } end
	for key, value in pairs(input :: { [string]: any }) do
		local default = Config.DEFAULTS[key]
		if default == nil then
			table.insert(problems, `Unknown setting "{tostring(key)}" was ignored.`)
		elseif type(value) ~= type(default) then
			table.insert(problems, `Setting "{key}" should be a {type(default)}; the default was used.`)
		elseif type(value) == "number" then
			local range = RANGES[key]
			if value ~= value or (range and (value < range[1] or value > range[2])) or (WHOLE[key] and value % 1 ~= 0) then
				table.insert(problems, `Setting "{key}" is out of range; the default was used.`)
			else
				result[key] = value
			end
		elseif key == "thresholds" then
			for name, limit in pairs(value :: { [string]: any }) do
				if Config.DEFAULTS.thresholds[name] == nil or type(limit) ~= "number" or limit <= 0 or limit ~= limit then
					table.insert(problems, `Performance threshold "{tostring(name)}" was ignored.`)
				else
					result.thresholds[name] = limit
				end
			end
		else
			result[key] = value
		end
	end
	return result, problems
end

return Config
