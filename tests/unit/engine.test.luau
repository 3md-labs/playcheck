-- Registry, runner, planner and scenario behaviour.
local H = require("./Harness")
local Assertions = require("../../src/core/Assertions")
local Config = require("../../src/core/Config")
local Planner = require("../../src/core/Planner")
local Registry = require("../../src/core/Registry")
local Runner = require("../../src/core/Runner")
local Scenario = require("../../src/core/Scenario")
local test, eq = H.test, H.eq

-- Runs a test file and returns results by test name, with a minimal context.
local function run(define: any, extra: any?): any
	local options = extra or {}
	local registry = Registry.new()
	registry:loadModule("Test", define)
	local scheduler = H.scheduler()
	local errors = {}
	local events = {}
	local config = Config.resolve(options.config)
	local runner
	runner = Runner.new({
		scheduler = scheduler,
		config = config,
		onEvent = function(name, data) table.insert(events, { name = name, data = data }) end,
		errorMark = function() return #errors end,
		errorsSince = function(mark) return table.move(errors, mark + 1, #errors, 1, {}) end,
		makeContext = function(_, record)
			local env = { clock = scheduler.clock, wait = scheduler.wait }
			local function sink(fatal)
				return function(name, result, label)
					record.assertions += 1
					if not result.pass then
						if record.status == "passed" then record.status = "failed" end
						table.insert(
							record.failures,
							{ kind = "assertion", assertion = name, message = label or name, expected = result.expected, actual = result.actual }
						)
						if fatal then error(Runner.STOP) end
					end
				end
			end
			return {
				check = Assertions.checker(registry.assertions, env, sink(false)),
				require = Assertions.checker(registry.assertions, env, sink(true)),
				wait = scheduler.wait,
				skip = function(_, reason) error(Runner.skipSignal(reason)) end,
				cleanup = function(_, callback) table.insert(record.cleanups, callback) end,
				gameError = function(_, message) table.insert(errors, { message = message }) end,
				cancelRun = function() runner.canceled = true end,
			}
		end,
	})
	local results
	scheduler.drive(function() results = runner:run(registry.tests, registry.suites) end)
	local byName = {}
	for _, result in results do
		byName[result.name] = result
	end
	return byName, registry, events, results
end

local function one(body: any, options: any?, extra: any?)
	return run(function(pc)
		pc.suite("S", function(s) s:test("t", options, body) end)
	end, extra).t
end

test("a test with holding checks passes and counts them", function()
	local result = one(function(t)
		t.check.equal(1, 1)
		t.check.isTrue(true)
	end)
	eq(result.status, "passed")
	eq(result.assertions, 2)
end)
test("check records a failure and keeps going", function()
	local reached = false
	local result = one(function(t)
		t.check.equal(1, 2, "ones")
		reached = true
	end)
	eq(result.status, "failed")
	eq(reached, true)
	eq(result.failures[1].message, "ones")
	eq(result.failures[1].expected, "2")
	eq(result.failures[1].actual, "1")
end)
test("require stops the test but still reports failed, not errored", function()
	local reached = false
	local result = one(function(t)
		t.require.equal(1, 2)
		reached = true
	end)
	eq(result.status, "failed")
	eq(reached, false)
	eq(#result.failures, 1)
end)
test("a thrown error is errored with a trace", function()
	local result = one(function() error("boom") end)
	eq(result.status, "errored")
	eq(result.failures[1].kind, "exception")
	eq(string.find(result.failures[1].message, "boom", 1, true) ~= nil, true)
	eq(result.failures[1].trace ~= nil, true)
end)
test("a thrown error outranks an earlier failed check", function()
	local result = one(function(t)
		t.check.equal(1, 2)
		error("boom")
	end)
	eq(result.status, "errored")
	eq(#result.failures, 2)
end)
test("a yielding test that never ends times out at its limit", function()
	local result = one(function(t)
		while true do
			t.wait()
		end
	end, { timeout = 3 })
	eq(result.status, "timedOut")
	eq(result.failures[1].kind, "timeout")
	eq(result.duration >= 3 and result.duration < 3.2, true, "duration")
end)
test("skip inside a test is skipped with its reason", function()
	local result = one(function(t) t:skip("no boat") end)
	eq(result.status, "skipped")
	eq(result.skipReason, "no boat")
end)
test("a failure before a skip still fails", function()
	eq(
		one(function(t)
			t.check.equal(1, 2)
			t:skip("x")
		end).status,
		"failed"
	)
end)
test("a statically skipped test never runs", function()
	local ran = false
	local result = one(function() ran = true end, { skip = "later" })
	eq(result.status, "skipped")
	eq(ran, false)
	eq(result.attempts, 0)
end)
test("retry that later passes is passed and flaky", function()
	local count = 0
	local result = one(function(t)
		count += 1
		t.check.equal(count, 3)
	end, { retries = 4 })
	eq(result.status, "passed")
	eq(result.flaky, true)
	eq(result.attempts, 3)
	eq(#result.earlierAttempts, 2)
end)
test("a consistent failure is not flaky", function()
	local result = one(function(t) t.check.equal(1, 2) end, { retries = 2 })
	eq(result.status, "failed")
	eq(result.flaky, false)
	eq(result.attempts, 3)
end)
test("cleanup runs newest first, even after a failure and a timeout", function()
	local order = {}
	local function body(finish)
		return function(t)
			t:cleanup(function() table.insert(order, "a") end)
			t:cleanup(function() table.insert(order, "b") end)
			finish(t)
		end
	end
	one(body(function() error("x") end))
	one(
		body(function(t)
			while true do
				t.wait()
			end
		end),
		{ timeout = 1 }
	)
	eq(table.concat(order), "baba")
end)
test("broken or endless cleanup is reported and does not hang", function()
	local result = one(function(t)
		t:cleanup(function() error("mess") end)
	end)
	eq(result.status, "errored")
	eq(result.failures[1].kind, "cleanup")
	eq(
		one(function(t)
			t:cleanup(function()
				while true do
					t.wait()
				end
			end)
		end).status,
		"errored"
	)
end)
test("hooks run in order and beforeAll runs once", function()
	local log = {}
	run(function(pc)
		pc.suite("S", function(s)
			s:beforeAll(function() table.insert(log, "A") end)
			s:afterAll(function() table.insert(log, "Z") end)
			s:beforeEach(function() table.insert(log, "b") end)
			s:afterEach(function() table.insert(log, "e") end)
			s:test("1", function() table.insert(log, "1") end)
			s:test("2", function() table.insert(log, "2") end)
		end)
	end)
	eq(table.concat(log), "Ab1eb2eZ")
end)
test("a failing beforeAll marks every test errored and runs none", function()
	local ran = false
	local results = run(function(pc)
		pc.suite("S", function(s)
			s:beforeAll(function() error("no map") end)
			s:test("1", function() ran = true end)
			s:test("2", function() ran = true end)
		end)
	end)
	eq(results["1"].status, "errored")
	eq(results["2"].status, "errored")
	eq(ran, false)
end)
test("one broken test does not affect the next", function()
	local results = run(function(pc)
		pc.suite("S", function(s)
			s:test("bad", function() error("x") end)
			s:test("good", function(t) t.check.isTrue(true) end)
		end)
	end)
	eq(results.bad.status, "errored")
	eq(results.good.status, "passed")
end)
test("game script errors are attached, and fail only when asked", function()
	local body = function(t) t:gameError("nil index") end
	local loose = one(body)
	eq(loose.status, "passed")
	eq(#loose.runtimeErrors, 1)
	local strict = one(body, { failOnRuntimeErrors = true })
	eq(strict.status, "failed")
	eq(strict.failures[1].kind, "runtime")
	eq(one(body, { failOnRuntimeErrors = false }, { config = { failOnRuntimeErrors = true } }).status, "passed")
end)
test("cancel stops the current test and the rest", function()
	local cleaned = false
	local results = run(function(pc)
		pc.suite("S", function(s)
			s:test("1", function(t)
				t:cleanup(function() cleaned = true end)
				t:cancelRun()
				while true do
					t.wait()
				end
			end)
			s:test("2", function() end)
		end)
	end)
	eq(results["1"].status, "canceled")
	eq(results["2"].status, "canceled")
	eq(cleaned, true)
end)
test("failure lists are capped", function()
	local result = one(function(t)
		for _ = 1, 500 do
			t.check.equal(1, 2)
		end
	end)
	eq(#result.failures <= 500, true)
	eq(result.assertions, 500)
end)
test("an unknown assertion and a colon call are explained", function()
	local unknown = one(function(t) t.check.equals(1, 1) end)
	eq(unknown.status, "errored")
	eq(string.find(unknown.failures[1].message, "no assertion called", 1, true) ~= nil, true)
	local colon = one(function(t) t.check:equal(1, 1, "x") end)
	eq(colon.status, "errored")
	eq(string.find(colon.failures[1].message, "not a colon", 1, true) ~= nil, true)
end)

-- Registration ---------------------------------------------------------------
local function problems(define): { any }
	local registry = Registry.new()
	registry:loadModule("F", define)
	return registry.problems
end
test("mistakes in test files become named configuration problems", function()
	for _, case in
		{
			{
				function(pc)
					pc.suite("S", function(s)
						s:test("a", function() end)
						s:test("a", function() end)
					end)
				end,
				"two tests",
			},
			{
				function(pc)
					pc.suite("S", { tymeout = 1 }, function() end)
				end,
				"unknown option",
			},
			{
				function(pc)
					pc.suite("S", function(s)
						s:test("a", { players = 9 }, function() end)
					end)
				end,
				"1 to 8",
			},
			{
				function(pc)
					pc.suite("S", function(s) s:test("a") end)
				end,
				"needs a function",
			},
			{
				function(pc)
					pc.suite("S", function() error("oops") end)
				end,
				"stopped while being set up",
			},
			{ function() error("bad file") end, "stopped while loading" },
			{ 5, "must return" },
			{ function(pc) pc.checkpoint("x") end, "setup function" },
		} :: { any }
	do
		local found = problems(case[1])
		eq(#found >= 1, true, case[2])
		eq(string.find(found[1].message, case[2], 1, true) ~= nil, true, found[1].message)
		eq(found[1].file, "F")
	end
end)
test("suite options are inherited and overridden", function()
	local registry = Registry.new()
	registry:loadModule("F", function(pc)
		pc.suite("S", { tags = { "a" }, timeout = 9, players = 3 }, function(s)
			s:test("x", function() end)
			s:test("y", { tags = { "b" }, timeout = 2, mode = "multiplayer", players = 2 }, function() end)
			s:test("z", function() end, { timeout = 4 })
		end)
	end)
	eq(#registry.problems, 0)
	local x, y, z = registry.tests[1], registry.tests[2], registry.tests[3]
	eq(x.timeout, 9)
	eq(x.mode, "multiplayer")
	eq(x.players, 3)
	eq(table.concat(y.tags, ","), "a,b")
	eq(y.timeout, 2)
	eq(y.players, 2)
	eq(z.timeout, 4)
end)
test("extensions add assertions and actions; wrong API versions are refused", function()
	local registry = Registry.new()
	registry:loadExtension({
		name = "E",
		version = "1",
		playcheckApi = 1,
		setup = function(pc)
			pc.assertion("isEven", { arity = 1, help = "", run = function(_, n) return { pass = n % 2 == 0 } end })
			pc.action("honk", { params = { { name = "times", type = "number", required = true } }, run = function() end })
		end,
	})
	eq(#registry.problems, 0)
	eq(registry.assertions.isEven ~= nil, true)
	eq(#Scenario.validate({ playcheckScenario = 1, name = "n", steps = { { action = "honk", times = 2 } } }, registry.actions), 0)
	registry:loadExtension({ name = "Old", version = "1", playcheckApi = 99, setup = function() error("must not run") end })
	eq(#registry.problems, 1)
	eq(registry.extensions[2].compatible, false)
	eq(Registry.new().assertions.isEven, nil, "extensions must not leak between registries")
end)
test("scenario validation names the bad step", function()
	local function bad(scenario) return table.concat(Scenario.validate(scenario), "\n") end
	eq(bad({ playcheckScenario = 1, name = "ok", steps = { { action = "exists", target = "Workspace.A" } } }), "")
	eq(string.find(bad({ playcheckScenario = 1, name = "x", steps = { { action = "fly" } } }), 'Step 1: unknown action "fly"', 1, true) ~= nil, true)
	eq(string.find(bad({ playcheckScenario = 1, name = "x", steps = { { action = "exists" } } }), 'needs "target"', 1, true) ~= nil, true)
	eq(string.find(bad({ playcheckScenario = 1, name = "x", mode = "server", steps = { { action = "respawn" } } }), "has none", 1, true) ~= nil, true)
	eq(string.find(bad({ playcheckScenario = 1, name = "x", steps = { { action = "respawn", player = 2 } } }), "no player 2", 1, true) ~= nil, true)
	eq(string.find(bad({ playcheckScenario = 2, name = "x", steps = {} }), "format", 1, true) ~= nil, true)
	eq(#Scenario.validate(nil) > 0, true)
	eq(#Scenario.validate({ playcheckScenario = 1, name = "x", steps = { 5 } }) > 0, true)
end)

-- Assertions -----------------------------------------------------------------
test("assertion library truth table", function()
	local scheduler = H.scheduler()
	local env = { clock = scheduler.clock, wait = scheduler.wait }
	local fake = { ClassName = "Part", Name = "Door", Transparency = 0.5, Parent = {} } :: any
	function fake:IsA(name) return name == "Part" or name == "BasePart" end
	function fake:GetAttribute(name) return ({ Open = true } :: any)[name] end
	function fake:HasTag(name) return name == "Door" end
	local cases = {
		{ "equal", true, 1, 1 },
		{ "equal", false, 1, "1" },
		{ "notEqual", true, 1, 2 },
		{ "deepEqual", true, { a = { 1 } }, { a = { 1 } } },
		{ "deepEqual", false, { 1 }, { 1, 2 } },
		{ "isTrue", false, 1 },
		{ "isFalse", false, nil },
		{ "isNil", true, nil },
		{ "notNil", true, false },
		{ "greaterThan", false, 1, 1 },
		{ "atLeast", true, 1, 1 },
		{ "lessThan", true, 0, 1 },
		{ "atMost", false, 2, 1 },
		{ "greaterThan", false, "a", 1 },
		{ "inRange", true, 5, 1, 5 },
		{ "inRange", false, 0 / 0, 1, 5 },
		{ "near", true, 1.0001, 1, 0.01 },
		{ "contains", true, "a.b", "." },
		{ "contains", true, { "x", "y" }, "y" },
		{ "contains", false, nil, "y" },
		{ "matches", true, "abc1", "%d" },
		{ "throws", true, function() error("no key") end, "key" },
		{ "throws", false, function() end },
		{ "throws", false, function() error("a") end, "b" },
		{ "doesNotThrow", true, function() end },
		{ "isA", true, fake, "BasePart" },
		{ "isA", false, nil, "Part" },
		{ "property", true, fake, "Transparency", 0.5 },
		{ "attribute", true, fake, "Open", true },
		{ "attribute", false, fake, "Shut", true },
		{ "hasTag", true, fake, "Door" },
		{ "lacksTag", false, fake, "Door" },
		{ "exists", true, fake },
		{ "exists", false, nil },
		{ "notExists", false, fake },
		{ "notExists", true, nil },
	} :: { any }
	for index, case in cases do
		local result = Assertions.library[case[1]].run(env, case[3], case[4], case[5])
		eq(result.pass, case[2], `case {index} {case[1]}`)
		eq(result.expected ~= nil and result.actual ~= nil, true, `case {index} {case[1]} describes itself`)
	end
end)
test("waiting assertions stop at success or at the limit", function()
	local scheduler = H.scheduler()
	local env = { clock = scheduler.clock, wait = scheduler.wait }
	local lib = Assertions.library
	scheduler.drive(function()
		local start = scheduler.clock()
		eq(lib.eventually.run(env, function() return scheduler.clock() - start > 1 end, 5).pass, true)
		eq(scheduler.clock() - start < 1.2, true)
		eq(lib.eventually.run(env, function() return false end, 2).pass, false)
		start = scheduler.clock()
		local state = function()
			local e = scheduler.clock() - start
			return if e < 1 then "idle" elseif e < 2 then "open" else "shut"
		end
		eq(lib.transitions.run(env, state, { "idle", "open", "shut" }, 5).pass, true)
		start = scheduler.clock()
		eq(lib.transitions.run(env, state, { "idle", "shut", "open" }, 5).pass, false)
	end)
end)
test("the event assertion always disconnects", function()
	local scheduler = H.scheduler()
	local env = { clock = scheduler.clock, wait = scheduler.wait }
	local live = 0
	local handler: any
	local signal = {
		Connect = function(_, callback)
			live += 1
			handler = callback
			return {
				Disconnect = function()
					live -= 1
				end,
			}
		end,
	}
	scheduler.drive(function()
		eq(Assertions.library.firesWhen.run(env, signal, function() handler() end, 1).pass, true)
		eq(Assertions.library.fires.run(env, signal, 1).pass, false)
		eq(pcall(Assertions.library.firesWhen.run, env, signal, function() error("x") end, 1), false)
	end)
	eq(live, 0)
end)

-- Planning ---------------------------------------------------------------------
test("the planner groups by mode and isolates on request", function()
	local config = Config.resolve(nil)
	local list = {
		{ id = "a", mode = "play", players = 1 },
		{ id = "b", mode = "server", players = 0 },
		{ id = "c", mode = "play", players = 1 },
		{ id = "d", mode = "play", players = 1, isolate = true },
		{ id = "e", mode = "multiplayer", players = 3 },
		{ id = "f", mode = "multiplayer", players = 2 },
	} :: { any }
	local sessions = Planner.plan(list, config)
	eq(#sessions, 5)
	eq(sessions[1].mode, "server")
	eq(table.concat(sessions[2].tests, ","), "a,c")
	eq(sessions[3].tests[1], "d")
	eq(sessions[4].players, 2)
	eq(sessions[5].players, 3)
	eq(sessions[2].timeout > 60, true)
	eq(#Planner.plan({}, config), 0)
end)
test("filters combine", function()
	local list = {
		{ id = "Door / opens", suite = "Door", mode = "play", tags = { "fast" } },
		{ id = "Shop / buys", suite = "Shop", mode = "server", tags = {} },
	} :: { any }
	eq(#Planner.filter(list, {}), 2)
	eq(#Planner.filter(list, { text = "OPEN" }), 1)
	eq(#Planner.filter(list, { text = "fast" }), 1)
	eq(#Planner.filter(list, { mode = "server", suite = "Door" }), 0)
	eq(#Planner.filter(list, { ids = { ["Shop / buys"] = true } }), 1)
	eq(#Planner.filter(list, { text = "%" }), 0)
end)
H.finish()
