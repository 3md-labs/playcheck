--!strict
-- Collects suites, tests, checkpoints, adapters and extensions. This is the
-- `pc` object handed to every test file.
local Assertions = require("./Assertions")
local Config = require("./Config")
local Scenario = require("./Scenario")
local StepSchema = require("./StepSchema")

export type Test = {
	id: string,
	suite: string,
	name: string,
	tags: { string },
	mode: string,
	players: number,
	timeout: number?,
	retries: number?,
	isolate: boolean,
	skip: string?,
	failOnRuntimeErrors: boolean?,
	body: (any) -> (),
	file: string,
	order: number,
}
export type Suite = {
	name: string,
	beforeAll: { any },
	afterAll: { any },
	beforeEach: { any },
	afterEach: { any },
	tests: { Test },
}

local Registry = {}
Registry.__index = Registry

local TEST_OPTIONS = {
	tags = "table",
	mode = "string",
	players = "number",
	timeout = "number",
	retries = "number",
	isolate = "boolean",
	skip = "string",
	failOnRuntimeErrors = "boolean",
}

function Registry.new(): any
	local self = setmetatable({}, Registry) :: any
	self.suites = {} :: { [string]: Suite }
	self.suiteOrder = {}
	self.tests = {} :: { Test }
	self.byId = {}
	self.problems = {}
	self.checkpoints = {}
	self.adapters = {}
	self.assertions = table.clone(Assertions.library)
	self.actions = {}
	for name, definition in StepSchema.steps do
		self.actions[name] = definition
	end
	self.extensions = {}
	self.scenarios = {} -- scenario files as written, for editors
	self.file = "?"
	return self
end

function Registry:problem(message: string) table.insert(self.problems, { file = self.file, message = message }) end

function Registry:_options(where: string, options: any): any
	local result: any = {}
	if options == nil then
		return result
	elseif type(options) ~= "table" then
		self:problem(`{where}: options must be a table.`)
		return result
	end
	for key, value in pairs(options) do
		local expected = TEST_OPTIONS[key]
		if not expected then
			self:problem(`{where}: unknown option "{tostring(key)}".`)
		elseif key == "skip" and value == true then
			result.skip = "Marked to skip"
		elseif key == "skip" and value == false then
			continue
		elseif type(value) ~= expected then
			self:problem(`{where}: option "{key}" must be a {expected}.`)
		else
			result[key] = value
		end
	end
	if result.mode and not Scenario.MODES[result.mode] then
		self:problem(`{where}: mode must be "server", "play" or "multiplayer".`)
		result.mode = nil
	end
	if result.players and (result.players < 1 or result.players > 8 or result.players % 1 ~= 0) then
		self:problem(`{where}: players must be a whole number from 1 to 8.`)
		result.players = nil
	end
	if result.timeout and not (result.timeout > 0) then
		self:problem(`{where}: timeout must be a positive number of seconds.`)
		result.timeout = nil
	end
	if result.retries and (result.retries < 0 or result.retries > 10 or result.retries % 1 ~= 0) then
		self:problem(`{where}: retries must be a whole number from 0 to 10.`)
		result.retries = nil
	end
	return result
end

function Registry:_suite(name: string): Suite
	local suite = self.suites[name]
	if not suite then
		suite = { name = name, beforeAll = {}, afterAll = {}, beforeEach = {}, afterEach = {}, tests = {} }
		self.suites[name] = suite
		table.insert(self.suiteOrder, name)
	end
	return suite
end

function Registry:_add(suite: Suite, name: any, defaults: any, options: any, body: any)
	if type(name) ~= "string" or name == "" then return self:problem(`Suite "{suite.name}" has a test without a name.`) end
	local where = `{suite.name} / {name}`
	if type(body) ~= "function" then return self:problem(`{where}: the test needs a function.`) end
	if self.byId[where] then return self:problem(`{where}: two tests have this name in the same suite.`) end
	local own = self:_options(where, options)
	local function pick(key: string): any
		if own[key] ~= nil then return own[key] end
		return defaults[key]
	end
	local tags = {}
	for _, list in { defaults.tags or {}, own.tags or {} } do
		for _, tag in list do
			if type(tag) == "string" and not table.find(tags, tag) then table.insert(tags, tag) end
		end
	end
	local players = pick("players")
	local mode = pick("mode") or (if players and players > 1 then "multiplayer" else "play")
	if players and players > 1 and mode ~= "multiplayer" then
		self:problem(`{where}: more than one player needs mode "multiplayer".`)
		mode = "multiplayer"
	end
	local test: Test = {
		id = where,
		suite = suite.name,
		name = name,
		tags = tags,
		mode = mode,
		players = if mode == "server" then 0 elseif mode == "play" then 1 else players or 2,
		timeout = pick("timeout"),
		retries = pick("retries"),
		isolate = pick("isolate") == true,
		skip = pick("skip"),
		failOnRuntimeErrors = pick("failOnRuntimeErrors"),
		body = body,
		file = self.file,
		order = #self.tests + 1,
	}
	self.byId[where] = test
	table.insert(self.tests, test)
	table.insert(suite.tests, test)
end

-- pc.suite(name, options?, function(suite) ... end)
function Registry:suite(name: any, second: any, third: any)
	local options, define = second, third
	if type(second) == "function" and third == nil then
		options, define = nil, second
	end
	if type(name) ~= "string" or name == "" or type(define) ~= "function" then return self:problem("pc.suite needs a name and a function.") end
	local suite = self:_suite(name)
	local defaults = self:_options(`Suite "{name}"`, options)
	local registry = self
	local api = {}
	-- suite:test(name, options?, function(t) ... end); options may also come last.
	function api:test(testName: any, a: any, b: any)
		local testOptions, body = a, b
		if type(a) == "function" then
			testOptions, body = b, a
		end
		registry:_add(suite, testName, defaults, testOptions, body)
	end
	function api:scenario(scenario: any) registry:_scenario(scenario, suite, defaults) end
	for _, hook in { "beforeAll", "afterAll", "beforeEach", "afterEach" } do
		(api :: any)[hook] = function(_, callback: any)
			if type(callback) ~= "function" then return registry:problem(`Suite "{name}": {hook} needs a function.`) end
			table.insert((suite :: any)[hook], callback)
		end
	end
	local ok, err = pcall(define, api)
	if not ok then self:problem(`Suite "{name}" stopped while being set up: {tostring(err)}`) end
end

function Registry:_scenario(scenario: any, suite: Suite?, defaults: any?)
	local problems = Scenario.validate(scenario, self.actions)
	local name = if type(scenario) == "table" then scenario.name else nil
	if #problems > 0 then
		for _, text in problems do
			self:problem(`Scenario "{tostring(name)}": {text}`)
		end
		return
	end
	local owner = suite or self:_suite(scenario.suite or "Scenarios")
	self:_add(owner, name, defaults or {}, {
		tags = scenario.tags,
		mode = scenario.mode,
		players = scenario.players,
		timeout = scenario.timeout,
		retries = scenario.retries,
		isolate = scenario.isolate,
		failOnRuntimeErrors = scenario.failOnRuntimeErrors,
	}, function(t) t:runSteps(scenario.steps) end)
end

function Registry:checkpoint(id: any, setup: any)
	if type(id) ~= "string" or type(setup) ~= "function" then
		return self:problem("pc.checkpoint needs a name and a setup function.")
	elseif self.checkpoints[id] then
		return self:problem(`Checkpoint "{id}" is defined twice.`)
	end
	self.checkpoints[id] = setup
end

function Registry:adapter(name: any, implementation: any)
	if type(name) ~= "string" or type(implementation) ~= "table" then
		return self:problem("pc.adapter needs a name and a table of functions.")
	elseif self.adapters[name] then
		return self:problem(`Adapter "{name}" is defined twice.`)
	end
	self.adapters[name] = implementation
end

function Registry:assertion(name: any, definition: any)
	local issue = Assertions.validateDefinition(name, definition)
	if issue then
		return self:problem(issue)
	elseif self.assertions[name] then
		return self:problem(`Assertion "{name}" already exists.`)
	end
	self.assertions[name] = definition
end

function Registry:action(name: any, definition: any)
	local issue = StepSchema.validateDefinition(name, definition)
	if issue then
		return self:problem(issue)
	elseif self.actions[name] then
		return self:problem(`Action "{name}" already exists.`)
	end
	self.actions[name] = {
		label = definition.label or name,
		group = "Custom",
		help = definition.help or "",
		params = definition.params or {},
		run = definition.run,
	}
end

function Registry:loadExtension(extension: any)
	if type(extension) ~= "table" or type(extension.name) ~= "string" or type(extension.version) ~= "string" then
		return self:problem("An extension must return a table with a name and a version.")
	end
	local entry = {
		name = extension.name,
		version = extension.version,
		description = extension.description,
		author = extension.author,
		file = self.file,
		compatible = true,
	}
	table.insert(self.extensions, entry)
	if extension.playcheckApi ~= Config.API_VERSION then
		entry.compatible = false
		return self:problem(
			`Extension "{entry.name}" was written for 3MD PlayCheck API {tostring(extension.playcheckApi)}; this is API {Config.API_VERSION}. It was not loaded.`
		)
	elseif type(extension.setup) ~= "function" then
		entry.compatible = false
		return self:problem(`Extension "{entry.name}" has no setup function.`)
	end
	local ok, err = pcall(extension.setup, self:api())
	if not ok then
		entry.compatible = false
		self:problem(`Extension "{entry.name}" stopped while loading: {tostring(err)}`)
	end
end

-- The dot-callable API given to test files and extensions.
function Registry:api(): any
	if self._api then return self._api end
	local api: any = { version = Config.VERSION, apiVersion = Config.API_VERSION }
	for _, name in { "suite", "checkpoint", "adapter", "assertion", "action" } do
		api[name] = function(...) return self[name](self, ...) end
	end
	api.scenario = function(scenario) return self:_scenario(scenario) end
	self._api = api
	return api
end

-- Loads whatever a test file returned: a function, a scenario, or a list of scenarios.
function Registry:loadModule(file: string, value: any)
	self.file = file
	if type(value) == "function" then
		local ok, err = pcall(value, self:api())
		if not ok then self:problem(`The file stopped while loading: {tostring(err)}`) end
	elseif type(value) == "table" and value.playcheckScenario ~= nil then
		table.insert(self.scenarios, { file = file, scenario = value })
		self:_scenario(value)
	elseif type(value) == "table" and #value > 0 then
		for _, scenario in ipairs(value) do
			self:_scenario(scenario)
		end
	else
		self:problem("A test file must return function(pc) ... end, or a scenario table.")
	end
end

-- A plain description of everything found, safe to send between data models.
function Registry:describe(): any
	local tests = {}
	for _, test in self.tests do
		table.insert(tests, {
			id = test.id,
			suite = test.suite,
			name = test.name,
			tags = test.tags,
			mode = test.mode,
			players = test.players,
			isolate = test.isolate,
			skip = test.skip,
			file = test.file,
			timeout = test.timeout,
			retries = test.retries,
		})
	end
	local actions = {}
	for name, definition in self.actions do
		if definition.group == "Custom" then
			actions[name] = { label = definition.label, group = definition.group, help = definition.help, params = definition.params }
		end
	end
	local checkpoints, adapters = {}, {}
	for id in self.checkpoints do
		table.insert(checkpoints, id)
	end
	for id in self.adapters do
		table.insert(adapters, id)
	end
	table.sort(checkpoints)
	table.sort(adapters)
	return {
		tests = tests,
		problems = self.problems,
		actions = actions,
		checkpoints = checkpoints,
		adapters = adapters,
		extensions = self.extensions,
		scenarios = self.scenarios,
	}
end

return Registry
