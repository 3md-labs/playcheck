-- Coordinates scanning and running: plan sessions, launch them, build a report.
local HttpService = game:GetService("HttpService")

local Config = require("../core/Config")
local Planner = require("../core/Planner")
local Project = require("./Project")
local Report = require("../core/Report")
local Session = require("./Session")

local Engine = {}
Engine.__index = Engine

function Engine.new(root: Instance, store: any, addons: { Instance }?)
	return setmetatable({ edition = "PlayCheck", root = root, store = store, addons = addons, busy = false, stopRequested = false }, Engine)
end

local function now(): string return DateTime.now():ToIsoDate() end

local function newId(): string return string.sub(HttpService:GenerateGUID(false), 1, 8) end

function Engine:_begin(running: any): boolean
	if self.busy then
		self.store:notify("3MD PlayCheck is already busy.", "warn")
		return false
	end
	local ready, reason = Session.available()
	if ready then
		ready, reason = Session.mayAddScripts()
	end
	if not ready then
		self.store:notify(reason, "warn")
		return false
	end
	self.busy = true
	self.stopRequested = false
	self.store.notice = nil
	self.store.running = running
	self.store:changed()
	return true
end

function Engine:_end()
	self.busy = false
	self.store.running = nil
	self.store:changed()
end

-- Loads the test files in a short Run session, never in the open place, so
-- project code does not execute with plugin permissions.
function Engine:_scan(): string?
	local args = {
		playcheck = 1,
		kind = "discover",
		edition = self.edition,
		sessionId = newId(),
		mode = "server",
		players = 0,
		timeout = 60,
		config = self.store.config,
	}
	local result, problem = Session.launch(self.root, args, self.addons)
	if not result then
		return problem or "The scan was stopped before it finished."
	elseif not result.tests or result.infrastructure then
		return if result.infrastructure and result.infrastructure[1] then result.infrastructure[1].message else "The scan returned nothing."
	end
	self.store:setCatalog({
		tests = result.tests,
		problems = result.problems,
		actions = result.actions,
		scenarios = result.scenarios,
		checkpoints = result.checkpoints,
		adapters = result.adapters,
		extensions = result.extensions,
		scannedAt = now(),
		fingerprint = Project.fingerprint(),
	})
	return nil
end

function Engine:scan()
	if not self:_begin({ text = "Scanning for tests" }) then return end
	local ok, problem = pcall(self._scan, self)
	self:_end()
	if not ok or problem then
		self.store:notify(tostring(problem), "bad")
	else
		local catalog = self.store.catalog
		self.store:notify(
			`Found {#catalog.tests} test{if #catalog.tests == 1 then "" else "s"}{if #catalog.problems > 0
				then ` and {#catalog.problems} configuration problem{if #catalog.problems == 1 then "" else "s"}`
				else ""}.`,
			if #catalog.problems > 0 then "warn" else "good"
		)
	end
end

function Engine:isStale(): boolean
	local catalog = self.store.catalog
	return catalog == nil or catalog.fingerprint ~= Project.fingerprint()
end

-- ids: a set of test ids, or nil for every test.
function Engine:run(ids: { [string]: boolean }?)
	if not self:_begin({ text = "Preparing" }) then return end
	local ok, problem = pcall(self._run, self, ids)
	self:_end()
	if not ok then self.store:notify(`3MD PlayCheck hit a problem: {tostring(problem)}`, "bad") end
end

function Engine:_run(ids: { [string]: boolean }?)
	local store = self.store
	local started, clock = now(), os.clock()
	if self:isStale() then
		store.running = { text = "Scanning for changes" }
		store:changed()
		local problem = self:_scan()
		if problem then
			store:notify(problem, "bad")
			return
		end
	end
	local catalog = store.catalog
	local chosen = Planner.filter(catalog.tests, { ids = ids })
	if #chosen == 0 then
		store:notify(
			if #catalog.tests == 0 then "There are no tests yet. Add one from the Create page." else "None of the chosen tests exist any more.",
			"warn"
		)
		return
	end
	local sessions = Planner.plan(chosen, store.config)
	local byId = {}
	for _, test in chosen do
		byId[test.id] = test
	end
	local tests, errors, performance, infrastructure, ran = {}, {}, {}, {}, {}
	local canceled = false
	local function cancelAll(session: any)
		for _, id in session.tests do
			local test = byId[id]
			table.insert(tests, {
				id = id,
				suite = test.suite,
				name = test.name,
				tags = test.tags,
				mode = test.mode,
				players = test.players,
				file = test.file,
				status = "canceled",
				duration = 0,
				attempts = 0,
				flaky = false,
				assertions = 0,
				failures = {},
				logs = {},
				runtimeErrors = {},
			})
		end
	end
	for index, session in sessions do
		if canceled or self.stopRequested then
			canceled = true
			cancelAll(session)
			continue
		end
		local label = if session.mode == "multiplayer" then `multiplayer ({session.players})` else session.mode
		store.running =
			{ text = `Running {#session.tests} test{if #session.tests == 1 then "" else "s"} in {label} mode`, session = index, sessions = #sessions }
		store:changed()
		local args = {
			playcheck = 1,
			kind = "run",
			edition = self.edition,
			sessionId = newId(),
			mode = session.mode,
			players = session.players,
			tests = session.tests,
			timeout = session.timeout,
			config = store.config,
			session = index,
			sessions = #sessions,
		}
		local began = os.clock()
		local result, problem = Session.launch(self.root, args, self.addons)
		table.insert(ran, { mode = session.mode, players = session.players, tests = #session.tests, duration = math.round((os.clock() - began) * 100) / 100 })
		if not result then
			cancelAll(session)
			if problem then
				table.insert(infrastructure, { message = problem })
			else
				canceled = true -- stopped by hand
			end
			continue
		end
		local returned = {}
		for _, test in result.tests do
			returned[test.id] = true
			table.insert(tests, test)
		end
		local missing = { tests = {} }
		for _, id in session.tests do
			if not returned[id] then table.insert(missing.tests, id) end
		end
		cancelAll(missing)
		for _, item in result.runtimeErrors or {} do
			item.session = label
			table.insert(errors, item)
		end
		table.move(result.performance or {}, 1, #(result.performance or {}), #performance + 1, performance)
		table.move(result.infrastructure, 1, #result.infrastructure, #infrastructure + 1, infrastructure)
		canceled = canceled or result.canceled == true
		task.wait(0.5) -- let Studio finish returning to edit mode
	end
	-- Report in the order tests were written, not the order sessions ran.
	local order, known = {}, {}
	for index, test in catalog.tests do
		order[test.id] = index
		known[index] = test.id
	end
	table.sort(tests, function(a, b) return (order[a.id] or 0) < (order[b.id] or 0) end)
	local report = Report.build({
		runId = newId(),
		project = store.project,
		label = store.config.versionLabel,
		startedAt = started,
		finishedAt = now(),
		duration = math.round((os.clock() - clock) * 100) / 100,
		config = store.config,
		sessions = ran,
		tests = tests,
		runtimeErrors = errors,
		performance = performance,
		infrastructure = infrastructure,
		problems = catalog.problems,
		canceled = canceled,
		knownTests = known,
		-- selene: allow(undefined_variable)
		studio = { version = version() },
		git = store.git,
	})
	store:addReport(report)
	store.page = "Results"
	local s = report.summary
	local bad = s.failed + s.errored + s.timedOut
	store:notify(
		if report.outcome == "passed"
			then (if s.passed == 1 then "The test passed." else `All {s.passed} tests passed.`)
			elseif report.outcome == "canceled" then `The run was stopped. {s.passed} passed before that.`
			elseif #infrastructure > 0 and s.canceled > 0 then `Something went wrong and {s.canceled} of {s.total} tests did not run. See the details below.`
			else `{bad} of {s.total} {if s.total == 1 then "test needs" else "tests need"} attention.`,
		if report.outcome == "passed" then "good" elseif report.outcome == "canceled" then "warn" else "bad"
	)
end

-- Runs one session handled by an addon. Returns its result, or nil and a reason.
function Engine:runAddon(name: string, options: any): (any, string?)
	if not self:_begin({ text = options.text or "Working" }) then return nil, nil end
	local args = {
		playcheck = 1,
		kind = "addon",
		addon = name,
		edition = self.edition,
		sessionId = newId(),
		mode = options.mode or "play",
		players = options.players or 1,
		timeout = options.timeout or 600,
		config = self.store.config,
		options = options.options,
	}
	local ok, result, problem = pcall(Session.launch, self.root, args, self.addons)
	self:_end()
	if not ok then return nil, tostring(result) end
	return result, problem
end

Engine.VERSION = Config.VERSION
return Engine
