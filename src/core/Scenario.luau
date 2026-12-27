--!strict
-- Scenario files: a documented, version-controllable list of steps.
local StepSchema = require("./StepSchema")

local Scenario = {}

Scenario.FORMAT = 1
Scenario.MODES = { server = true, play = true, multiplayer = true }

local FIELDS = {
	playcheckScenario = true,
	name = true,
	suite = true,
	description = true,
	tags = true,
	mode = true,
	players = true,
	timeout = true,
	retries = true,
	steps = true,
	isolate = true,
	failOnRuntimeErrors = true,
}

local function checkParam(param: any, value: any): string?
	if value == nil then return if param.required then `needs "{param.name}"` else nil end
	local kind = type(value)
	if param.type == "path" then
		return if kind == "string" and value ~= "" then nil else `"{param.name}" must be a path`
	elseif param.type == "any" then
		return if kind == "string" or kind == "number" or kind == "boolean" then nil else `"{param.name}" must be text, a number, or true/false`
	elseif kind ~= param.type then
		return `"{param.name}" must be a {param.type}`
	elseif kind == "string" and param.required and value == "" then
		return `needs "{param.name}"`
	elseif kind == "number" and (value ~= value or value < 0) then
		return `"{param.name}" must not be negative`
	end
	return nil
end

-- Returns every problem found; an empty list means the scenario can run.
-- `known` maps action names to definitions, including extension actions.
function Scenario.validate(scenario: any, known: { [string]: any }?): { string }
	if type(scenario) ~= "table" then return { "A scenario must be a table." } end
	local actions = known or StepSchema.steps
	local problems = {}
	local function problem(text: string) table.insert(problems, text) end
	if scenario.playcheckScenario ~= Scenario.FORMAT then problem(`"playcheckScenario" must be {Scenario.FORMAT}, the format this version understands.`) end
	if type(scenario.name) ~= "string" or scenario.name == "" then problem("The scenario needs a name.") end
	for key in pairs(scenario) do
		if not FIELDS[key] then problem(`Unknown field "{tostring(key)}".`) end
	end
	local mode = scenario.mode or "play"
	if not Scenario.MODES[mode] then problem(`Mode must be "server", "play" or "multiplayer".`) end
	local players = scenario.players
	if players ~= nil and (type(players) ~= "number" or players % 1 ~= 0 or players < 1 or players > 8) then
		problem("Players must be a whole number from 1 to 8.")
		players = nil
	end
	if type(players) == "number" and players > 1 and mode ~= "multiplayer" then problem(`More than one player needs mode "multiplayer".`) end
	if scenario.timeout ~= nil and (type(scenario.timeout) ~= "number" or not (scenario.timeout > 0)) then
		problem("Timeout must be a positive number of seconds.")
	end
	if type(scenario.steps) ~= "table" or #scenario.steps == 0 then
		problem("The scenario needs at least one step.")
		return problems
	end
	local limit = if mode == "multiplayer" then players or 2 else 1
	for index, step: any in ipairs(scenario.steps :: { any }) do
		local action = if type(step) == "table" then step.action else nil
		local definition = if type(action) == "string" then actions[action] else nil
		if not definition then
			problem(`Step {index}: unknown action "{tostring(action)}".`)
			continue
		end
		local accepted: { [string]: boolean } = { action = true, note = true, optional = true }
		for _, param in (definition.params or {}) :: { any } do
			accepted[param.name] = true
			local issue = checkParam(param, step[param.name])
			if issue then problem(`Step {index} ({action}): {issue}.`) end
			if param.name == "player" then
				if mode == "server" then
					problem(`Step {index} ({action}): needs a player, but mode "server" has none.`)
				elseif type(step.player) == "number" and (step.player < 1 or step.player > limit or step.player % 1 ~= 0) then
					problem(`Step {index} ({action}): there is no player {step.player}.`)
				end
			end
		end
		for key in pairs(step :: { [string]: any }) do
			if not accepted[key] then problem(`Step {index} ({action}): unknown field "{tostring(key)}".`) end
		end
	end
	return problems
end

-- One readable line per step, used in logs and editors.
function Scenario.describeStep(step: any, known: { [string]: any }?): string
	local definition = (known or StepSchema.steps)[step.action]
	local parts = {}
	for _, param in (if definition then definition.params else nil) or {} do
		local value = step[param.name]
		if value ~= nil and param.name ~= "timeout" then table.insert(parts, `{param.name} {tostring(value)}`) end
	end
	local label = if definition then definition.label or step.action else step.action
	return if #parts > 0 then `{label}: {table.concat(parts, ", ")}` else label
end

return Scenario
