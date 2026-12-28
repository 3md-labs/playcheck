--!strict
-- A single self-contained HTML page: no scripts and no outside requests.
local Status = require("../core/Status")
local Util = require("../core/Util")

local Html = {}

function Html.escape(value: any): string
	local map: { [string]: string } = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&#39;" }
	return (string.gsub(tostring(value), "[&<>\"']", function(char: string) return map[char] end :: any))
end

Html.STYLE = [[
:root{color-scheme:light dark;--bg:#f6f7f9;--card:#fff;--text:#1b1f27;--dim:#5b6472;--line:#d9dee6;--good:#0b7a43;--bad:#b3261e;--warn:#8a5300}
@media(prefers-color-scheme:dark){:root{--bg:#14171c;--card:#1c2027;--text:#e8ebf0;--dim:#a2abba;--line:#303743;--good:#4cc987;--bad:#ff8a80;--warn:#f2b45c}}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:15px/1.5 system-ui,"Segoe UI",sans-serif}
main{max-width:980px;margin:0 auto;padding:32px 20px}h1{font-size:26px;margin:0 0 4px}h2{font-size:18px;margin:32px 0 12px}.dim{color:var(--dim)}
.totals{display:flex;flex-wrap:wrap;gap:20px;margin:20px 0}.totals b{display:block;font-size:24px;font-variant-numeric:tabular-nums}
.passed{color:var(--good)}.failed,.errored,.timedOut{color:var(--bad)}.skipped,.canceled{color:var(--dim)}.warning{color:var(--warn)}
article{background:var(--card);border:1px solid var(--line);border-radius:8px;padding:14px 16px;margin:0 0 12px}article h3{margin:0 0 8px;font-size:15px}
dl{display:grid;grid-template-columns:max-content 1fr;gap:2px 14px;margin:6px 0}dt{color:var(--dim)}dd{margin:0;overflow-wrap:anywhere}
pre{overflow:auto;background:var(--bg);padding:10px;border-radius:6px;font-size:13px}.scroll{overflow-x:auto}
table{border-collapse:collapse;width:100%}th,td{text-align:left;padding:7px 10px;border-bottom:1px solid var(--line);vertical-align:top}th{color:var(--dim);font-weight:600}
]]

function Html.page(title: string, body: string): string
	return `<!doctype html>\n<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>{Html.escape(
		title
	)}</title><style>{Html.STYLE}</style></head><body><main>{body}</main></body></html>\n`
end

function Html.render(report: any): string
	local e = Html.escape
	local out: { string } = {}
	local function add(text: string) table.insert(out, text) end
	local project = if report.project then report.project.name else "Unknown project"
	add(
		`<h1>{e(project)}</h1><p class="dim">3MD PlayCheck run {e(report.runId)}{if report.label ~= "" then `, version {e(report.label)}` else ""}. {e(
			report.startedAt or ""
		)}, took {e(Util.formatDuration(report.duration))}.</p>`
	)
	add('<div class="totals">')
	for _, status in { "passed", "failed", "errored", "timedOut", "skipped", "canceled" } do
		add(`<div class="{status}"><b>{report.summary[status]}</b>{Status.LABELS[status]}</div>`)
	end
	add("</div>")
	for _, group in { { "3MD PlayCheck or Studio problems", report.infrastructure }, { "Configuration problems", report.problems } } do
		local items = group[2] :: { any }
		if #items > 0 then
			add(`<h2>{group[1]}</h2>`)
			for _, item in items do
				add(`<article>{if item.file then `<strong>{e(item.file)}</strong>: ` else ""}{e(item.message)}</article>`)
			end
		end
	end
	local headed = false
	for _, test in report.tests do
		if Status.isBad(test.status) then
			if not headed then
				headed = true
				add("<h2>Problems found</h2>")
			end
			add(`<article><h3>{e(test.id)} <span class="{test.status}">{Status.LABELS[test.status]}</span></h3>`)
			for _, failure in test.failures or {} do
				add(`<p>{e(Status.KINDS[failure.kind] or failure.kind)}: {e(failure.message)}</p><dl>`)
				for _, field in { { "Expected", failure.expected }, { "Actual", failure.actual }, { "Object", failure.subject }, { "Source", failure.source } } do
					if field[2] ~= nil then add(`<dt>{field[1]}</dt><dd>{e(field[2])}</dd>`) end
				end
				add("</dl>")
				if failure.trace and failure.kind ~= "assertion" then add(`<pre>{e(failure.trace)}</pre>`) end
			end
			add("</article>")
		end
	end
	if #report.runtimeErrors > 0 then
		add("<h2>Script errors and warnings</h2>")
		for _, entry in report.runtimeErrors do
			local warning = entry.level == "warning"
			add(
				`<article><span class="{if warning then "warning" else "failed"}">{if warning then "Warning" else "Error"}</span> <span class="dim">{e(
					entry.context
				)}, {entry.count or 1}×</span><br>{e(entry.message)}</article>`
			)
		end
	end
	add('<h2>All tests</h2><div class="scroll"><table><thead><tr><th>Test</th><th>Result</th><th>Time</th></tr></thead><tbody>')
	for _, test in report.tests do
		add(
			`<tr><td>{e(test.id)}</td><td class="{test.status}">{Status.LABELS[test.status]}{if test.flaky then " (flaky)" else ""}</td><td>{e(
				Util.formatDuration(test.duration or 0)
			)}</td></tr>`
		)
	end
	add("</tbody></table></div>")
	if #report.performance > 0 then
		add(
			'<h2>Performance in Studio</h2><div class="scroll"><table><thead><tr><th>Session</th><th>Where</th><th>Metric</th><th>Value</th><th>Limit</th><th>Basis</th></tr></thead><tbody>'
		)
		for _, metric in report.performance do
			add(
				`<tr><td>{e(metric.session)}</td><td>{e(metric.context)}</td><td>{e(metric.label)}</td><td{if metric.exceeded then ' class="warning"' else ""}>{e(
					metric.value
				)} {e(metric.unit)}</td><td>{e(metric.limit or "-")}</td><td>{e(metric.basis)}</td></tr>`
			)
		end
		add("</tbody></table></div>")
	end
	add("<h2>Limits of this report</h2><ul>")
	for _, text in report.limitations or {} do
		add(`<li>{e(text)}</li>`)
	end
	add("</ul>")
	return Html.page(`{project} - 3MD PlayCheck report`, table.concat(out))
end

return Html
