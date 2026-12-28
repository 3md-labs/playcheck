--!strict
-- Human-readable report, for pull requests, chat, issues and AI assistants.
local Compare = require("../core/Compare")
local Status = require("../core/Status")
local Util = require("../core/Util")

local Markdown = {}

local function line(text: any): string return (string.gsub(string.gsub(tostring(text), "[\r\n]+", " "), "|", "\\|")) end

local function fence(text: string): string
	-- A fence longer than any run of backticks inside keeps the text contained.
	local longest = 2
	for run in string.gmatch(text, "`+") do
		longest = math.max(longest, #run)
	end
	local mark = string.rep("`", longest + 1)
	return `{mark}text\n{text}\n{mark}`
end

local OUTCOMES =
	{ passed = "Passed", failed = "Failed", errored = "Could not complete", canceled = "Canceled", empty = "No tests were executed" } :: { [string]: string }

function Markdown.render(report: any): string
	local out: { string } = {}
	local function add(text: string) table.insert(out, text) end
	local summary = report.summary
	add(`# 3MD PlayCheck report: {OUTCOMES[report.outcome] or report.outcome}`)
	add("")
	add(`- Project: {line(if report.project then report.project.name else "Unknown")}`)
	if report.label ~= "" then add(`- Version: {line(report.label)}`) end
	if report.git and report.git.commit then add(`- Commit: {line(report.git.commit)}{if report.git.branch then ` ({line(report.git.branch)})` else ""}`) end
	add(`- Run: {report.runId}`)
	add(`- Started: {report.startedAt or "unknown"}, finished: {report.finishedAt or "unknown"} ({Util.formatDuration(report.duration)})`)
	add(`- Tool: 3MD PlayCheck {if report.tool then report.tool.version else "?"}`)
	add("")
	add("| Total | Passed | Failed | Errored | Timed out | Skipped | Canceled | Flaky |")
	add("|---|---|---|---|---|---|---|---|")
	add(
		`| {summary.total} | {summary.passed} | {summary.failed} | {summary.errored} | {summary.timedOut} | {summary.skipped} | {summary.canceled} | {summary.flaky or 0} |`
	)
	add("")
	if #report.infrastructure > 0 then
		add("## 3MD PlayCheck or Studio problems")
		add("")
		add("These are problems running the tests, not findings about the game.")
		add("")
		for _, item in report.infrastructure do
			add(`- {line(item.message)}`)
		end
		add("")
	end
	if #report.problems > 0 then
		add("## Configuration problems")
		add("")
		for _, item in report.problems do
			add(`- {line(item.file)}: {line(item.message)}`)
		end
		add("")
	end
	local shown = false
	for _, test in report.tests do
		if Status.isBad(test.status) then
			if not shown then
				add("## Problems found")
				add("")
				shown = true
			end
			add(`### {line(test.id)}: {Status.LABELS[test.status]}`)
			add("")
			for _, failure in test.failures or {} do
				add(`- **{Status.KINDS[failure.kind] or failure.kind}:** {line(failure.message)}`)
				if failure.expected ~= nil then
					add(`  - Expected: {line(failure.expected)}`)
					add(`  - Actual: {line(failure.actual)}`)
				end
				if failure.subject then add(`  - Object: {line(failure.subject)}`) end
				if failure.source then add(`  - Source: {line(failure.source)}`) end
				if failure.elapsed then add(`  - After: {Util.formatDuration(failure.elapsed)}`) end
				if failure.trace and failure.kind ~= "assertion" then
					add("")
					add(fence(failure.trace))
				end
			end
			add("")
		end
	end
	if #report.runtimeErrors > 0 then
		add("## Script errors and warnings during the run")
		add("")
		for _, entry in report.runtimeErrors do
			add(`- {if entry.level == "warning" then "Warning" else "Error"} ({line(entry.context)}, {entry.count or 1}x): {line(entry.message)}`)
		end
		add("")
	end
	add("## All tests")
	add("")
	add("| Test | Result | Time |")
	add("|---|---|---|")
	for _, test in report.tests do
		local note = if test.flaky then ` (flaky: passed on attempt {test.attempts})` elseif test.skipReason then ` ({line(test.skipReason)})` else ""
		add(`| {line(test.id)} | {Status.LABELS[test.status]}{note} | {Util.formatDuration(test.duration or 0)} |`)
	end
	add("")
	if #report.performance > 0 then
		add("## Performance in Studio")
		add("")
		add("| Session | Where | Metric | Value | Limit | Basis |")
		add("|---|---|---|---|---|---|")
		for _, metric in report.performance do
			add(
				`| {line(metric.session)} | {line(metric.context)} | {line(metric.label)} | {metric.value} {metric.unit}{if metric.exceeded
					then " (over limit)"
					else ""} | {metric.limit or "-"} | {metric.basis} |`
			)
		end
		add("")
	end
	add("## Limits of this report")
	add("")
	for _, text in report.limitations or {} do
		add(`- {text}`)
	end
	return table.concat(out, "\n") .. "\n"
end

function Markdown.renderComparison(comparison: any): string
	local out: { string } = { "# 3MD PlayCheck comparison", "" }
	local function name(run: any): string return if run.label and run.label ~= "" then `{line(run.label)} ({run.startedAt})` else tostring(run.startedAt) end
	table.insert(out, `Before: {name(comparison.before)}  `)
	table.insert(out, `After: {name(comparison.after)}`)
	table.insert(out, "")
	local sections = {
		{ "Regressions: passed before, fails now", comparison.regressions },
		{ "Fixed: failed before, passes now", comparison.fixed },
		{ "Still failing", comparison.stillFailing },
		{ "New script errors", comparison.newErrors },
		{ "Script errors no longer seen", comparison.resolvedErrors },
		{ "New tests", comparison.added },
		{ "Tests no longer present", comparison.removed },
		{ "Newly skipped", comparison.newlySkipped },
		{ "Not run this time", comparison.notRun },
	}
	for _, section in sections do
		local items = section[2] :: { any }
		if #items > 0 then
			table.insert(out, `## {section[1]}`)
			table.insert(out, "")
			for _, item in items do
				table.insert(out, `- {line(item.id or item.message)}{if item.id and item.message then `: {line(item.message)}` else ""}`)
			end
			table.insert(out, "")
		end
	end
	if #comparison.slower + #comparison.performance > 0 then
		table.insert(out, "## Speed and performance changes")
		table.insert(out, "")
		for _, item in comparison.slower do
			table.insert(out, `- {line(item.id)}: {Util.formatDuration(item.before)} to {Util.formatDuration(item.after)}`)
		end
		for _, item in comparison.performance do
			table.insert(
				out,
				`- {item.label} ({item.context}, {item.session}): {item.before} to {item.after} {item.unit}, {if item.better then "better" else "worse"}`
			)
		end
		table.insert(out, "")
	end
	table.insert(out, `Unchanged tests: {comparison.unchanged}`)
	return table.concat(out, "\n") .. "\n"
end

Markdown.compare = Compare.reports
return Markdown
