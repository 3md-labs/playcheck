--!strict
-- The assertion library. Each entry has a fixed argument count so the optional
-- label can always be the next argument:  t.check.equal(actual, expected, "label")
local Util = require("./Util")

export type Env = {
	clock: () -> number,
	wait: (number?) -> (),
	resolve: ((any) -> any)?,
	runtimeErrors: (() -> { any })?,
	hasTag: ((any, string) -> boolean)?,
}
export type Outcome = { pass: boolean, expected: string?, actual: string?, subject: string?, detail: string? }
export type Definition = { arity: number, help: string, run: (Env, ...any) -> Outcome }

local Assertions = {}

local describe = Util.describe

local function outcome(pass: boolean, expected: any, actual: any, subject: string?, detail: string?): Outcome
	return { pass = pass, expected = expected, actual = actual, subject = subject, detail = detail }
end

-- Accepts an Instance or a path such as "Workspace.Door".
local function target(env: Env, value: any): (any, string)
	if type(value) == "string" and env.resolve then return env.resolve(value), value end
	return value, if value == nil then "nil" else describe(value)
end

local function number(name: string, value: any)
	if type(value) ~= "number" then error(`{name} needs numbers, got {typeof(value)}`, 0) end
end

local function comparison(symbol: string, compare: (number, number) -> boolean): Definition
	return {
		arity = 2,
		help = `(actual, limit) actual {symbol} limit`,
		run = function(_, actual, limit)
			number("Comparison", limit)
			return outcome(type(actual) == "number" and compare(actual, limit), `{symbol} {limit}`, describe(actual))
		end,
	}
end

local library: { [string]: Definition } = {}
Assertions.library = library

library.equal = {
	arity = 2,
	help = "(actual, expected) the same value",
	run = function(_, actual, expected) return outcome(actual == expected, describe(expected), describe(actual)) end,
}
library.notEqual = {
	arity = 2,
	help = "(actual, unexpected) a different value",
	run = function(_, actual, unexpected) return outcome(actual ~= unexpected, `anything except {describe(unexpected)}`, describe(actual)) end,
}
library.deepEqual = {
	arity = 2,
	help = "(actual, expected) tables with the same contents",
	run = function(_, actual, expected) return outcome(Util.deepEqual(actual, expected), describe(expected), describe(actual)) end,
}
library.isTrue = { arity = 1, help = "(value) exactly true", run = function(_, value) return outcome(value == true, "true", describe(value)) end }
library.isFalse = { arity = 1, help = "(value) exactly false", run = function(_, value) return outcome(value == false, "false", describe(value)) end }
library.isNil = { arity = 1, help = "(value) nil", run = function(_, value) return outcome(value == nil, "nil", describe(value)) end }
library.notNil = { arity = 1, help = "(value) anything but nil", run = function(_, value) return outcome(value ~= nil, "a value", describe(value)) end }
library.greaterThan = comparison(">", function(a, b) return a > b end)
library.atLeast = comparison(">=", function(a, b) return a >= b end)
library.lessThan = comparison("<", function(a, b) return a < b end)
library.atMost = comparison("<=", function(a, b) return a <= b end)
library.inRange = {
	arity = 3,
	help = "(actual, low, high) within the range, ends included",
	run = function(_, actual, low, high)
		number("inRange", low)
		number("inRange", high)
		return outcome(type(actual) == "number" and actual >= low and actual <= high, `{low} to {high}`, describe(actual))
	end,
}
library.near = {
	arity = 3,
	help = "(actual, expected, tolerance) close enough",
	run = function(_, actual, expected, tolerance)
		number("near", expected)
		local allowed = tolerance or 1e-3
		return outcome(type(actual) == "number" and math.abs(actual - expected) <= allowed, `{expected} ± {allowed}`, describe(actual))
	end,
}
library.contains = {
	arity = 2,
	help = "(text or list, item) includes the item",
	run = function(_, container, item)
		local found = false
		if type(container) == "string" then
			found = string.find(container, tostring(item), 1, true) ~= nil
		elseif type(container) == "table" then
			for _, value in pairs(container) do
				if value == item then
					found = true
					break
				end
			end
		end
		return outcome(found, `contains {describe(item)}`, describe(container))
	end,
}
library.matches = {
	arity = 2,
	help = "(text, pattern) matches a Luau string pattern",
	run = function(_, text, pattern) return outcome(type(text) == "string" and string.match(text, pattern) ~= nil, `matches "{pattern}"`, describe(text)) end,
}
library.throws = {
	arity = 2,
	help = "(function, text?) raises an error containing the text",
	run = function(_, callback, text)
		local ok, err = pcall(callback)
		local message = tostring(err)
		local wanted = if text then `an error containing "{text}"` else "an error"
		if ok then return outcome(false, wanted, "no error") end
		return outcome(text == nil or string.find(message, text :: string, 1, true) ~= nil, wanted, message)
	end,
}
library.doesNotThrow = {
	arity = 1,
	help = "(function) runs without raising an error",
	run = function(_, callback)
		local ok, err = pcall(callback)
		return outcome(ok, "no error", if ok then "no error" else tostring(err))
	end,
}

-- Roblox objects -----------------------------------------------------------
library.exists = {
	arity = 1,
	help = "(instance or path) the object is in the game",
	run = function(env, value)
		local instance, subject = target(env, value)
		return outcome(instance ~= nil, "to exist", if instance ~= nil then "exists" else "not found", subject)
	end,
}
library.notExists = {
	arity = 1,
	help = "(instance or path) the object is not in the game",
	run = function(env, value)
		local instance, subject = target(env, value)
		local present = instance ~= nil and (type(value) == "string" or instance.Parent ~= nil)
		return outcome(not present, "not to exist", if present then "exists" else "not found", subject)
	end,
}

local function needs(env: Env, value: any, check: (any, string) -> Outcome): Outcome
	local instance, subject = target(env, value)
	if instance == nil then
		return outcome(false, "the object to exist", "not found", subject, "The object could not be found, so nothing else was compared.")
	end
	return check(instance, subject)
end

library.isA = {
	arity = 2,
	help = "(instance or path, className) is that class",
	run = function(env, value, className)
		return needs(env, value, function(instance, subject) return outcome(instance:IsA(className), className, instance.ClassName, subject) end)
	end,
}
library.property = {
	arity = 3,
	help = "(instance or path, property, expected) property has the value",
	run = function(env, value, name, expected)
		return needs(env, value, function(instance, subject)
			local ok, actual = pcall(function() return instance[name] end)
			if not ok then return outcome(false, describe(expected), "unreadable", `{subject}.{name}`, tostring(actual)) end
			return outcome(Assertions.matchesValue(actual, expected), describe(expected), describe(actual), `{subject}.{name}`)
		end)
	end,
}
library.attribute = {
	arity = 3,
	help = "(instance or path, attribute, expected) attribute has the value",
	run = function(env, value, name, expected)
		return needs(env, value, function(instance, subject)
			local actual = instance:GetAttribute(name)
			return outcome(actual == expected, describe(expected), describe(actual), `{subject}@{name}`)
		end)
	end,
}
library.hasTag = {
	arity = 2,
	help = "(instance or path, tag) has the tag",
	run = function(env, value, tag)
		return needs(env, value, function(instance, subject)
			local tagged = instance:HasTag(tag)
			return outcome(tagged, `tag "{tag}"`, if tagged then "tagged" else "not tagged", subject)
		end)
	end,
}
library.lacksTag = {
	arity = 2,
	help = "(instance or path, tag) does not have the tag",
	run = function(env, value, tag)
		return needs(env, value, function(instance, subject)
			local tagged = instance:HasTag(tag)
			return outcome(not tagged, `no tag "{tag}"`, if tagged then "tagged" else "not tagged", subject)
		end)
	end,
}

-- Waiting -------------------------------------------------------------------
local function waitUntil(env: Env, timeout: number, predicate: () -> boolean): (boolean, number)
	local started = env.clock()
	while true do
		if predicate() then return true, env.clock() - started end
		if env.clock() - started >= timeout then return false, env.clock() - started end
		env.wait()
	end
end

library.eventually = {
	arity = 2,
	help = "(function, seconds) becomes true before the time runs out",
	run = function(env, predicate, timeout)
		local limit = timeout or 5
		local last: any = nil
		local ok, took = waitUntil(env, limit, function()
			last = predicate()
			return last and true or false
		end)
		return outcome(ok, `true within {limit} s`, if ok then string.format("true after %.2f s", took) else `still {describe(last)}`)
	end,
}
library.becomes = {
	arity = 3,
	help = "(function, expected, seconds) returns the value before the time runs out",
	run = function(env, getter, expected, timeout)
		local limit = timeout or 5
		local last: any = nil
		local ok = waitUntil(env, limit, function()
			last = getter()
			return Util.deepEqual(last, expected)
		end)
		return outcome(ok, `{describe(expected)} within {limit} s`, describe(last))
	end,
}
library.transitions = {
	arity = 3,
	help = "(function, {states}, seconds) goes through the states in order",
	run = function(env, getter, states, timeout)
		local limit = timeout or 10
		local seen: { any } = {}
		local nextState = 1
		local ok = waitUntil(env, limit, function()
			local value = getter()
			if #seen == 0 or seen[#seen] ~= value then table.insert(seen, value) end
			if value == states[nextState] then
				nextState += 1
			end
			return nextState > #states
		end)
		return outcome(ok, describe(states), describe(seen), nil, if ok then nil else `Never reached {describe(states[nextState])}.`)
	end,
}

local function fires(env: Env, signal: any, action: (() -> ())?, timeout: number?): Outcome
	local limit = timeout or 5
	local count = 0
	local connection = signal:Connect(function()
		count += 1
	end)
	local ok, err = pcall(function()
		if action then action() end
		waitUntil(env, limit, function() return count > 0 end)
	end)
	connection:Disconnect()
	if not ok then error(err, 0) end
	return outcome(count > 0, `the event within {limit} s`, if count > 0 then "fired" else "did not fire")
end
library.fires = {
	arity = 2,
	help = "(signal, seconds) the event fires before the time runs out",
	run = function(env, signal, timeout) return fires(env, signal, nil, timeout) end,
}
library.firesWhen = {
	arity = 3,
	help = "(signal, action, seconds) running the action makes the event fire",
	run = function(env, signal, action, timeout) return fires(env, signal, action, timeout) end,
}
library.noRuntimeErrors = {
	arity = 0,
	help = "() no game script has errored since this test began",
	run = function(env: Env)
		-- Script errors reach the log one resumption later, so give them a moment.
		env.wait()
		env.wait()
		local errors = if env.runtimeErrors then env.runtimeErrors() else {}
		local first = errors[1]
		return outcome(#errors == 0, "no script errors", if first then `{#errors}: {tostring(first.message)}` else "none")
	end,
}

-- Lets text from scenario files stand in for enum items and numbers.
function Assertions.matchesValue(actual: any, expected: any): boolean
	if actual == expected then return true end
	if type(expected) == "string" and (typeof(actual) :: string) == "EnumItem" then
		local item: any = actual
		return item.Name == expected or tostring(item) == expected
	end
	if type(actual) == "number" and type(expected) == "number" then
		return math.abs(actual - expected) <= 1e-4 -- float32 properties
	end
	return false
end

function Assertions.validateDefinition(name: any, definition: any): string?
	if type(name) ~= "string" or not string.match(name, "^%a[%w_]*$") then
		return "An assertion name must start with a letter and use only letters, digits and underscores."
	elseif type(definition) ~= "table" or type(definition.run) ~= "function" then
		return `Assertion "{name}" needs a run function.`
	elseif type(definition.arity) ~= "number" or definition.arity < 0 or definition.arity % 1 ~= 0 then
		return `Assertion "{name}" needs an arity: how many arguments come before the label.`
	end
	return nil
end

-- Builds t.check or t.require. `sink` receives every evaluated assertion.
function Assertions.checker(definitions: { [string]: Definition }, env: Env, sink: (string, Outcome, string?) -> ()): any
	return setmetatable({}, {
		__index = function(_, name: string)
			local definition = definitions[name]
			if not definition then error(`There is no assertion called "{tostring(name)}".`, 2) end
			return function(...: any): boolean
				local arguments = table.pack(...)
				if arguments.n > definition.arity + 1 then
					error(`{name} takes {definition.arity} arguments and a label. Call it with a dot, not a colon: t.check.{name}(...)`, 2)
				end
				local label = arguments[definition.arity + 1]
				if label ~= nil and type(label) ~= "string" then
					error(`The label for {name} must be text. Call it with a dot, not a colon: t.check.{name}(...)`, 2)
				end
				local result = definition.run(env, table.unpack(arguments, 1, definition.arity))
				if type(result) ~= "table" or type(result.pass) ~= "boolean" then error(`Assertion "{name}" must return a table with a pass field.`, 2) end
				sink(name, result, label)
				return result.pass
			end
		end,
	})
end

return Assertions
