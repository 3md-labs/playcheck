--!strict
-- Builds the one report structure used by history, exports and comparison.
local Config = require("./Config")
local Status = require("./Status")
local Util = require("./Util")

local Report = {}

Report.SCHEMA = 1

Report.LIMITATIONS = {
	"Performance numbers come from Roblox Studio on this computer. They do not represent phones, consoles or live servers.",
	"3MD PlayCheck verifies the conditions written in the tests. It does not judge visuals, writing, sound or fun.",
}

function Report.summarize(tests: { any }): any
	local summary = { total = #tests, passed = 0, failed = 0, errored = 0, timedOut = 0, skipped = 0, canceled = 0, flaky = 0, assertions = 0 } :: any
	for _, test in tests do
		summary[test.status] += 1
		summary.assertions += test.assertions or 0
		if test.flaky then
			summary.flaky += 1
		end
	end
	return summary
end

-- One word for the whole run. A run with nothing executed is never "passed".
function Report.outcome(report: any): string
	local summary = report.summary
	if summary.failed + summary.errored + summary.timedOut > 0 then
		return "failed"
	elseif #report.infrastructure > 0 then
		return "errored"
	elseif summary.canceled > 0 or report.canceled then
		return "canceled"
	elseif summary.passed == 0 then
		return "empty"
	end
	return "passed"
end

-- input: { runId, project, label, startedAt, finishedAt, duration, config, sessions,
--          tests, runtimeErrors, performance, infrastructure, problems, studio, canceled, git }
function Report.build(input: any): any
	local clean = if input.config and input.config.redactSecrets == false then function(value: any) return value end else Report.redactAll
	local report: any = {
		schema = Report.SCHEMA,
		tool = { name = "PlayCheck", version = Config.VERSION },
		runId = input.runId,
		project = input.project,
		label = input.label or "",
		git = input.git,
		startedAt = input.startedAt,
		finishedAt = input.finishedAt,
		duration = input.duration or 0,
		canceled = input.canceled == true,
		config = Util.sanitize(input.config or {}),
		studio = input.studio,
		sessions = input.sessions or {},
		summary = Report.summarize(input.tests or {}),
		tests = clean(Util.sanitize(input.tests or {})),
		runtimeErrors = clean(Util.sanitize(input.runtimeErrors or {})),
		performance = input.performance or {},
		infrastructure = clean(Util.sanitize(input.infrastructure or {})),
		problems = clean(Util.sanitize(input.problems or {})),
		knownTests = input.knownTests,
		limitations = Report.LIMITATIONS,
	}
	report.outcome = Report.outcome(report)
	return report
end

function Report.redactAll(value: any): any
	if type(value) == "string" then
		return Util.redact(value)
	elseif type(value) == "table" then
		local result = {}
		for key, item in pairs(value) do
			result[key] = Report.redactAll(item)
		end
		return result
	end
	return value
end

-- Checks a report that came from outside (an import). Returns a problem or nil.
function Report.validate(report: any): string?
	if type(report) ~= "table" then
		return "This is not a 3MD PlayCheck report."
	elseif type(report.schema) ~= "number" or type(report.tests) ~= "table" or type(report.summary) ~= "table" then
		return "This is not a 3MD PlayCheck report."
	elseif report.schema > Report.SCHEMA then
		return `This report uses format {report.schema}. This version of 3MD PlayCheck reads up to format {Report.SCHEMA}.`
	elseif type(report.runId) ~= "string" then
		return "The report has no run ID."
	end
	for _, name in { "sessions", "runtimeErrors", "performance", "infrastructure", "problems" } do
		if report[name] ~= nil and type(report[name]) ~= "table" then return `The report's "{name}" section is damaged.` end
		for _, entry in report[name] or {} do
			if type(entry) ~= "table" then return `The report's "{name}" section is damaged.` end
		end
	end
	for index, test in ipairs(report.tests :: { any }) do
		if type(test) ~= "table" or type(test.id) ~= "string" or not Status.LABELS[test.status] then return `Test {index} in the report is damaged.` end
	end
	local recount = Report.summarize(report.tests)
	for _, name in { "total", "passed", "failed", "errored", "timedOut", "skipped", "canceled" } do
		if report.summary[name] ~= recount[name] then return "The report's totals do not match its tests." end
	end
	return nil
end

-- Fills in whatever an older or hand-edited report leaves out.
function Report.normalize(report: any): any
	for _, name in { "sessions", "runtimeErrors", "performance", "infrastructure", "problems" } do
		report[name] = report[name] or {}
	end
	report.label = if type(report.label) == "string" then report.label else ""
	report.duration = tonumber(report.duration) or 0
	report.summary.assertions = tonumber(report.summary.assertions) or 0
	for _, test in report.tests do
		test.suite, test.name = tostring(test.suite or "?"), tostring(test.name or test.id)
		test.duration, test.attempts, test.assertions = tonumber(test.duration) or 0, tonumber(test.attempts) or 0, tonumber(test.assertions) or 0
		test.tags, test.failures, test.runtimeErrors = test.tags or {}, test.failures or {}, test.runtimeErrors or {}
	end
	for _, entry in report.runtimeErrors do
		entry.message, entry.count = tostring(entry.message), tonumber(entry.count) or 1
	end
	report.outcome = Report.outcome(report)
	return report
end

-- Smaller copy for saved history: long logs and traces go first.
function Report.compact(report: any): any
	local result = Util.copy(report)
	for _, test in result.tests do
		test.logs = nil
		if #(test.failures or {}) > 5 then
			for index = #test.failures, 6, -1 do
				table.remove(test.failures, index)
			end
		end
		for _, failure in test.failures or {} do
			if failure.trace then failure.trace = Util.truncate(failure.trace, 600) end
		end
		for _, entry in test.runtimeErrors or {} do
			entry.trace = nil
		end
	end
	while #result.runtimeErrors > 40 do
		table.remove(result.runtimeErrors)
	end
	for _, entry in result.runtimeErrors do
		if entry.trace then entry.trace = Util.truncate(entry.trace, 600) end
	end
	return result
end

return Report
