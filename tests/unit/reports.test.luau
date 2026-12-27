-- Reports, exports, comparison, configuration, JSON and redaction.
local H = require("./Harness")
local Compare = require("../../src/core/Compare")
local Config = require("../../src/core/Config")
local Json = require("../../src/core/Json")
local Report = require("../../src/core/Report")
local Util = require("../../src/core/Util")
local Html = require("../../src/reporting/Html")
local Markdown = require("../../src/reporting/Markdown")
local test, eq = H.test, H.eq

local function make(statuses: { [string]: string }, extra: any?): any
	local tests = {}
	for _, id in Util.sortedKeys(statuses) do
		table.insert(tests, {
			id = id,
			suite = "S",
			name = id,
			status = statuses[id],
			duration = 1,
			assertions = 1,
			failures = if statuses[id] == "failed" then { { kind = "assertion", message = "m", expected = "1", actual = "2" } } else {},
		})
	end
	local input = Util.merge({ runId = "r", project = { name = "P", id = "p" }, startedAt = "t", tests = tests }, extra)
	return Report.build(input)
end
local function has(text: string, part: string) eq(string.find(text, part, 1, true) ~= nil, true, `contains {part}`) end

test("totals add up and outcomes are honest", function()
	local report = make({ a = "passed", b = "failed", c = "skipped", d = "timedOut", e = "errored", f = "canceled" })
	local s = report.summary
	eq(s.total, 6)
	eq(s.passed + s.failed + s.skipped + s.timedOut + s.errored + s.canceled, 6)
	eq(report.outcome, "failed")
	eq(make({ a = "passed" }).outcome, "passed")
	eq(make({ a = "skipped" }).outcome, "empty")
	eq(make({}).outcome, "empty")
	eq(make({ a = "passed", b = "canceled" }).outcome, "canceled")
	eq(make({ a = "passed" }, { infrastructure = { { message = "x" } } }).outcome, "errored")
end)
test("a report survives JSON and validates", function()
	local report = make({ a = "passed", b = "failed" }, { label = 'v1 "x"\n\u{1F600}' })
	local back = Json.decode(Json.encode(report, true))
	eq(Report.validate(back), nil)
	eq(back.label, report.label)
	eq(#back.tests, 2)
end)
test("damaged or newer reports are refused", function()
	for _, bad in { nil :: any, 5, {}, { schema = 1, tests = {}, summary = {} } } do
		eq(Report.validate(bad) ~= nil, true)
	end
	local newer = make({ a = "passed" })
	newer.schema = 99
	has(Report.validate(newer) :: string, "format 99")
	local lying = make({ a = "failed" })
	lying.summary.passed = 5
	has(Report.validate(lying) :: string, "totals")
	local broken = make({ a = "passed" })
	broken.tests[1].status = "great"
	has(Report.validate(broken) :: string, "damaged")
end)
test("comparison classifies every kind of change", function()
	local before = make({ a = "passed", b = "failed", c = "passed", d = "failed", e = "passed", g = "skipped", h = "passed" })
	local after = make({ a = "failed", b = "passed", c = "passed", d = "timedOut", f = "passed", g = "failed", h = "skipped" })
	local c = Compare.reports(before, after)
	eq(#c.regressions, 1)
	eq(c.regressions[1].id, "a")
	eq(#c.fixed, 1)
	eq(c.fixed[1].id, "b")
	eq(#c.stillFailing, 1)
	eq(c.stillFailing[1].id, "d")
	eq(#c.removed, 1)
	eq(#c.newlySkipped, 1)
	eq(#c.added, 2)
	eq(c.unchanged, 1)
	eq(c.verdict, "regressed")
end)
test("a partial run does not claim tests were removed", function()
	local c = Compare.reports(make({ a = "passed", b = "passed" }), make({ a = "passed" }, { knownTests = { "a", "b" } }))
	eq(#c.removed, 0)
	eq(#c.notRun, 1)
	eq(c.verdict, "same")
end)
test("a canceled test is not a regression", function()
	local c = Compare.reports(make({ a = "passed" }), make({ a = "canceled" }))
	eq(#c.regressions, 0)
	eq(#c.notRun, 1)
end)
test("script errors are compared ignoring numbers", function()
	local function e(text) return { runtimeErrors = { { context = "server", level = "error", message = text } } } end
	eq(#Compare.reports(make({}, e("Door:12: bad 5")), make({}, e("Door:19: bad 7"))).newErrors, 0)
	local c = Compare.reports(make({}, e("old")), make({}, e("new")))
	eq(#c.newErrors, 1)
	eq(#c.resolvedErrors, 1)
	eq(c.verdict, "newErrors")
end)
test("performance direction depends on the metric", function()
	local function p(fps, ms)
		return {
			performance = {
				{ session = "play", context = "client", id = "clientFps", label = "FPS", unit = "fps", value = fps, basis = "measured" },
				{ session = "play", context = "client", id = "frame", label = "Frame", unit = "ms", value = ms, basis = "measured" },
			},
		}
	end
	local c = Compare.reports(make({}, p(60, 16)), make({}, p(30, 33)))
	eq(#c.performance, 2)
	eq(c.performance[1].better, false)
	eq(c.performance[2].better, false)
	eq(#Compare.reports(make({}, p(60, 16)), make({}, p(58, 17))).performance, 0)
end)
test("slower needs both a ratio and an amount", function()
	local before, after = make({ a = "passed", b = "passed" }), make({ a = "passed", b = "passed" })
	before.tests[1].duration = 0.01
	after.tests[1].duration = 0.1
	before.tests[2].duration = 2
	after.tests[2].duration = 5
	local c = Compare.reports(before, after)
	eq(#c.slower, 1)
	eq(c.slower[1].id, "b")
end)
test("exports escape hostile text", function()
	local report = make({ ["<script>alert(1)</script>|x"] = "failed" }, { label = "<b>" })
	local html = Html.render(report)
	eq(string.find(html, "<script", 1, true), nil)
	eq(string.find(html, '<b>"', 1, true), nil)
	has(html, "&lt;script&gt;")
	has(Markdown.render(report), "\\|x")
	has(Markdown.renderComparison(Compare.reports(report, report)), "comparison")
end)
test("reports state their limits", function()
	has(Markdown.render(make({ a = "passed" })), "do not represent phones")
	has(Html.render(make({ a = "passed" })), "do not represent phones")
end)
test("secrets are redacted and ordinary text is kept", function()
	for _, case in
		{
			{ "password = hunter2", "hunter2" },
			{ 'api_key: "abc123"', "abc123" },
			{ "Authorization: Bearer abc.def", "abc.def" },
			{ "Token=xyz789 ok", "xyz789" },
			{ "https://discord.com/api/webhooks/123/abc-DEF", "abc-DEF" },
			{ "ghp_abcdefghijklmnop", "ghp_abc" },
			{ "sk-ant-REDACTED", "abcdefgh" },
			{ '{"secret":"s3cr3t"}', "s3cr3t" },
		}
	do
		eq(string.find(Util.redact(case[1]), case[2], 1, true), nil, case[1])
	end
	local plain = "Door:12: attempt to index nil with 'Open'"
	eq(Util.redact(plain), plain)
	eq(Util.redact("sk-8 board"), "sk-8 board")
	local report = make({}, { runtimeErrors = { { message = "password=abcd", context = "server" } } })
	eq(string.find(Json.encode(report), "abcd", 1, true), nil)
end)
test("compacting keeps the outcome and still validates", function()
	local report = make({ a = "failed" })
	for _ = 1, 30 do
		table.insert(report.tests[1].failures, { kind = "assertion", message = "x", trace = string.rep("t", 5000) })
	end
	local small = Report.compact(report)
	eq(#small.tests[1].failures, 5)
	eq(#report.tests[1].failures, 31)
	eq(Report.validate(small), nil)
	eq(#Json.encode(small) < 6000, true)
end)
test("settings are validated one by one", function()
	local config, problems =
		Config.resolve({ defaultTimeout = -1, seed = 7, nope = 1, preset = 5, thresholds = { minClientFps = 20, bogus = 1 }, historyLimit = 2.5 })
	eq(config.defaultTimeout, 30)
	eq(config.seed, 7)
	eq(config.thresholds.minClientFps, 20)
	eq(config.historyLimit, 20)
	eq(#problems, 5)
	eq(#select(2, Config.resolve(nil)), 0)
	eq(#select(2, Config.resolve("x")), 1)
	config.thresholds.minClientFps = 1
	eq(Config.resolve(nil).thresholds.minClientFps, 45, "defaults must not be shared")
	for name, preset in Config.PRESETS do
		for key in Config.DEFAULTS.thresholds do
			eq(type(preset[key]), "number", name)
		end
	end
end)
test("JSON handles edges and rejects nonsense", function()
	eq(Json.encode({ b = 1, a = { true, 1.5 } }), '{"a":[true,1.5],"b":1}')
	eq(Json.decode('"\\u00e9\\ud83d\\ude00\\n"'), "\u{e9}\u{1F600}\n")
	eq(Json.decode(" [1, -2.5e2 ] ")[2], -250)
	eq(#Json.decode("[]"), 0)
	eq(Json.decode('{"a":null}').a, nil)
	for _, bad in { "", "{", "[1,]", '{"a" 1}', "tru", "1 2", '"\\x"', '"abc', '"\\ud800"', string.rep("[", 200) } do
		eq(pcall(Json.decode, bad), false, bad)
	end
	eq(pcall(Json.encode, 0 / 0), false)
	local loop: any = {}
	loop.x = loop
	eq(pcall(Json.encode, loop), false)
end)
test("usernames are replaced in messages but not in identifiers", function()
	local out = Util.anonymize({ id = "Suite / sam_9", message = "sam_9 fell; sam_99 did not", logs = { "Players.sam_9.PlayerGui" } }, { sam_9 = "Player1" })
	eq(out.id, "Suite / sam_9")
	eq(out.message, "Player1 fell; sam_99 did not")
	eq(out.logs[1], "Players.Player1.PlayerGui")
end)
test("an incomplete imported report is filled in", function()
	local report = {
		schema = 1,
		runId = "x",
		tests = { { id = "A / b", status = "passed" } },
		summary = { total = 1, passed = 1, failed = 0, errored = 0, timedOut = 0, skipped = 0, canceled = 0 },
	} :: any
	eq(Report.validate(report), nil)
	Report.normalize(report)
	eq(type(report.runtimeErrors), "table")
	eq(report.tests[1].duration, 0)
	eq(report.outcome, "passed")
	report.runtimeErrors = { 5 }
	eq(Report.validate(report) ~= nil, true)
end)
test("sanitize makes anything exportable", function()
	local loop: any = {}
	loop.self = loop
	eq(type(Json.encode(Util.sanitize({ f = print, n = 0 / 0, l = loop, [1.5] = "x" }))), "string")
end)
H.finish()
