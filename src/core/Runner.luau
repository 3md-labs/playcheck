--!strict
-- Runs tests one at a time and records exactly what happened. Time and threads
-- come from `scheduler`, so this can be tested outside Roblox.
local Util = require("./Util")

export type Scheduler = {
	clock: () -> number,
	wait: (number?) -> (),
	spawn: (() -> ()) -> thread,
	cancel: (thread) -> (),
}

local Runner = {}
Runner.__index = Runner

local CLEANUP_LIMIT = 10
local MAX_FAILURES = 50
local MAX_LOGS = 200

-- Thrown to stop a test on purpose; never reported as an error.
Runner.STOP = { playcheckStop = true }

function Runner.skipSignal(reason: string?): any return { playcheckSkip = reason or "Skipped by the test" } end

function Runner.configurationError(message: string): any return { playcheckConfiguration = message } end

-- options: scheduler, config, makeContext(test, record) -> (t, finish),
--          onEvent(name, data)?, errorsSince(mark)?, errorMark()?
function Runner.new(options: any): any
	local self = setmetatable({}, Runner) :: any
	self.scheduler = options.scheduler :: Scheduler
	self.config = options.config
	self.makeContext = options.makeContext
	self.onEvent = (options.onEvent or function() end) :: any
	self.errorMark = options.errorMark or function() return 0 end
	self.errorsSince = options.errorsSince or function() return {} end
	self.canceled = false
	return self
end

-- Runs `callback` with a limit. Returns "ok", "error" (with details) or "timeout".
function Runner:_bounded(callback: () -> (), limit: number): (string, any, string?)
	local scheduler: Scheduler = self.scheduler
	local finished, ok, err, trace = false, false, nil :: any, nil :: string?
	local thread = scheduler.spawn(function()
		ok = xpcall(callback, function(problem)
			err = problem
			if type(problem) ~= "table" then trace = debug.traceback(nil, 2) end
		end)
		finished = true
	end)
	local started = scheduler.clock()
	while not finished do
		-- A thread killed by the engine (script time limit) dies without finishing.
		if coroutine.status(thread) == "dead" and not finished then
			return "error", "The script was stopped by the engine, usually because it ran too long without yielding.", nil
		end
		if self.canceled then
			pcall(scheduler.cancel, thread)
			return "canceled", nil, nil
		end
		if scheduler.clock() - started >= limit then
			pcall(scheduler.cancel, thread)
			return "timeout", nil, nil
		end
		scheduler.wait()
	end
	return if ok then "ok" else "error", err, trace
end

local function addFailure(record: any, failure: any)
	if #record.failures < MAX_FAILURES then table.insert(record.failures, failure) end
end

local RANK: { [string]: number } = { passed = 0, skipped = 1, failed = 2, errored = 3, timedOut = 4, canceled = 5 }
local function worsen(record: any, status: string)
	if RANK[status] > RANK[record.status] then record.status = status end
end

function Runner:_handle(record: any, result: string, err: any, trace: string?, limit: number, phase: string)
	local elapsed = self.scheduler.clock() - record.startedAt
	if result == "ok" then
		return
	elseif result == "canceled" then
		worsen(record, "canceled")
	elseif result == "timeout" then
		worsen(record, "timedOut")
		addFailure(record, {
			kind = "timeout",
			message = `{phase} did not finish within {limit} s`,
			expected = `finished within {limit} s`,
			actual = record.waitingFor or "still running",
			elapsed = elapsed,
		})
	elseif type(err) == "table" and err.playcheckStop then
		return -- the failed requirement is already recorded
	elseif type(err) == "table" and err.playcheckSkip then
		if record.status == "passed" then
			record.status = "skipped"
			record.skipReason = err.playcheckSkip
		end
	elseif type(err) == "table" and err.playcheckConfiguration then
		worsen(record, "errored")
		addFailure(record, { kind = "configuration", message = err.playcheckConfiguration, elapsed = elapsed })
	else
		worsen(record, "errored")
		addFailure(record, {
			kind = "exception",
			message = if type(err) == "table" then Util.describe(err) else tostring(err),
			trace = trace,
			elapsed = elapsed,
			detail = `Raised during {phase}.`,
		})
	end
end

function Runner:_attempt(test: any, suite: any): any
	local scheduler = self.scheduler :: any
	local limit = test.timeout or self.config.defaultTimeout
	local record: any = {
		status = "passed",
		failures = {},
		logs = {},
		assertions = 0,
		startedAt = scheduler.clock(),
		cleanups = {},
		limit = limit,
	}
	local mark = self.errorMark()
	record.errorMark = mark
	local t, finish = self.makeContext(test, record)

	local result, err, trace = self:_bounded(function()
		for _, hook in suite.beforeEach do
			hook(t)
		end
		test.body(t)
	end, limit)
	self:_handle(record, result, err, trace, limit, "The test")

	-- Cleanup always runs, newest first, and each piece is isolated.
	local cleanups = {}
	for _, hook in suite.afterEach do
		table.insert(cleanups, function() hook(t) end)
	end
	for index = #record.cleanups, 1, -1 do
		table.insert(cleanups, record.cleanups[index])
	end
	local wasCanceled = self.canceled
	self.canceled = false
	for _, cleanup in cleanups do
		local cleanResult, cleanErr, cleanTrace = self:_bounded(cleanup, CLEANUP_LIMIT)
		if cleanResult ~= "ok" and not (type(cleanErr) == "table" and cleanErr.playcheckStop) then
			worsen(record, "errored")
			addFailure(record, {
				kind = "cleanup",
				message = if cleanResult == "timeout" then "Cleanup took too long and was stopped" else `Cleanup failed: {tostring(cleanErr)}`,
				trace = cleanTrace,
				elapsed = scheduler.clock() - record.startedAt,
			})
		end
	end
	self.canceled = self.canceled or wasCanceled
	if finish then finish() end

	record.runtimeErrors = self.errorsSince(mark)
	local strict = test.failOnRuntimeErrors
	if strict == nil then strict = self.config.failOnRuntimeErrors end
	if strict and #record.runtimeErrors > 0 and record.status ~= "skipped" then
		worsen(record, "failed")
		for _, entry in record.runtimeErrors do
			addFailure(record, {
				kind = "runtime",
				message = entry.message,
				expected = "no script errors",
				actual = entry.message,
				subject = entry.script,
				trace = entry.trace,
				context = entry.context,
				elapsed = entry.elapsed,
			})
		end
	end
	record.duration = scheduler.clock() - record.startedAt
	return record
end

function Runner:_result(test: any): any
	local result: any = {
		id = test.id,
		suite = test.suite,
		name = test.name,
		tags = test.tags,
		mode = test.mode,
		players = test.players,
		file = test.file,
		status = "passed",
		duration = 0,
		attempts = 0,
		flaky = false,
		assertions = 0,
		failures = {},
		logs = {},
		runtimeErrors = {},
	}
	return result
end

function Runner:runTest(test: any, suite: any): any
	local result = self:_result(test) :: any
	local allowed = 1 + (test.retries or self.config.defaultRetries or 0)
	local earlier: { any } = {}
	for attempt = 1, allowed do
		local record: any = self:_attempt(test, suite)
		result.attempts = attempt
		result.status = record.status
		result.skipReason = record.skipReason
		result.duration += (record :: any).duration
		result.assertions = record.assertions
		result.failures = record.failures
		result.logs = record.logs
		result.runtimeErrors = record.runtimeErrors
		if record.status == "passed" or record.status == "skipped" or record.status == "canceled" or self.canceled then break end
		if attempt < allowed then
			table.insert(
				earlier :: { any },
				{ attempt = attempt, status = record.status, message = if record.failures[1] then record.failures[1].message else nil }
			)
		end
	end
	if #earlier > 0 then
		result.earlierAttempts = earlier
		-- The same test both failed and passed without any change: that is flaky.
		result.flaky = result.status == "passed"
	end
	return result
end

-- Runs the tests in order, grouped by suite so beforeAll/afterAll run once.
function Runner:run(tests: { any }, suites: { [string]: any }): { any }
	local results: { any } = {}
	local order: { string }, groups: { [string]: { any } } = {}, {}
	for _, test in tests do
		if not groups[test.suite] then
			groups[test.suite] = {}
			table.insert(order, test.suite)
		end
		table.insert(groups[test.suite], test)
	end
	local index = 0
	local function publish(result: any)
		index += 1
		table.insert(results, result)
		self.onEvent("testFinished", { result = result, index = index, total = #tests })
	end
	for _, name in order do
		local suite = suites[name]
		local setupProblem: any = nil
		local suiteRecord: any = { status = "passed", failures = {}, logs = {}, assertions = 0, cleanups = {}, startedAt = self.scheduler.clock() }
		local suiteContext, finishSuite = nil, nil
		local runnable = false
		for _, test in groups[name] do
			runnable = runnable or not test.skip
		end
		if runnable and not self.canceled and (#suite.beforeAll > 0 or #suite.afterAll > 0) then
			suiteContext, finishSuite = self.makeContext({ id = `{name} (suite)`, suite = name, name = "(suite)" }, suiteRecord)
			for _, hook in suite.beforeAll do
				local limit = self.config.defaultTimeout
				local result, err, trace = self:_bounded(function() hook(suiteContext) end, limit)
				self:_handle(suiteRecord, result, err, trace, limit, "beforeAll")
				if suiteRecord.status ~= "passed" then
					setupProblem = suiteRecord
					break
				end
			end
		end
		for _, test in groups[name] do
			if test.skip then
				local result = self:_result(test)
				result.status = "skipped"
				result.skipReason = test.skip
				publish(result)
			elseif self.canceled then
				local result = self:_result(test)
				result.status = "canceled"
				publish(result)
			elseif setupProblem then
				local result = self:_result(test)
				result.status = if setupProblem.status == "skipped" then "skipped" elseif setupProblem.status == "canceled" then "canceled" else "errored"
				result.skipReason = setupProblem.skipReason
				result.failures = Util.copy(setupProblem.failures)
				if result.status == "errored" then
					table.insert(result.failures, 1, { kind = "configuration", message = "The suite's beforeAll setup failed, so this test did not run." })
				end
				publish(result)
			else
				self.onEvent("testStarted", { id = test.id, index = index + 1, total = #tests })
				publish(self:runTest(test, suite))
			end
		end
		if suiteContext then
			local cleanups = {}
			for _, hook in suite.afterAll do
				table.insert(cleanups, function() hook(suiteContext) end)
			end
			for position = #suiteRecord.cleanups, 1, -1 do
				table.insert(cleanups, suiteRecord.cleanups[position])
			end
			for _, cleanup in cleanups do
				local wasCanceled = self.canceled
				self.canceled = false
				local result, err = self:_bounded(cleanup, CLEANUP_LIMIT)
				self.canceled = self.canceled or wasCanceled
				if result ~= "ok" then
					(self.onEvent :: any)(
						"suiteProblem",
						{ suite = name, message = `Suite cleanup {if result == "timeout" then "took too long" else `failed: {tostring(err)}`}` }
					)
				end
			end
			if finishSuite then finishSuite() end
		end
	end
	return results
end

Runner.MAX_LOGS = MAX_LOGS
return Runner
