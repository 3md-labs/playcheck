local Details = require("../Details")
local Exporter = require("../../plugin/Exporter")
local Kit = require("../Kit")
local Status = require("../../core/Status")
local Theme = require("../Theme")
local Util = require("../../core/Util")

local LIMIT = 150

local function export(context: any, report: any): { any }
	local ui, store = context.ui, context.store
	local format = ui.format or "json"
	local text = Exporter.text(report, format)
	local tooLong = #text > 60000
	return {
		Kit.row({ gap = 8, wraps = true }, {
			Kit.button("Back to results", function()
				ui.exporting = nil
				store:changed()
			end),
			Kit.choice(Exporter.FORMATS, format, function(id)
				ui.format = id
				store:changed()
			end),
		}),
		Kit.text(Exporter.fileName(report, format), { size = 17, font = Theme.bold, wrap = true }),
		Kit.dim(
			"Studio plugins cannot save files directly. Copy the text, keep a copy in the place, or use the companion tool to write a file.",
			{ wrap = true }
		),
		Kit.row({ gap = 8, wraps = true }, {
			Kit.button("Save a copy in this place", function()
				local ok, result = Exporter.saveInPlace(report, format)
				if ok then context.openInstance(result) end
				store:notify(
					if ok then `Saved as {result:GetFullName()}. Remove it before publishing if you do not want it in the place.` else tostring(result),
					if ok then "good" else "bad"
				)
			end),
			Kit.button("Send to companion", function()
				task.spawn(function()
					local ok, message = Exporter.sendToCompanion(report, format, store.config.companionPort, ui.token or "")
					store:notify(if ok then message else message, if ok then "good" else "bad")
				end)
			end),
			Kit.input(ui.token or "", function(value) ui.token = value end, { width = 190, placeholder = "Companion token", name = "Token" }),
		}),
		if tooLong
			then Kit.dim(
				`This report is {math.round(#text / 1000)} KB, too long to show here in full. Save a copy or use the companion instead. The start is shown below.`,
				{ wrap = true, color = Theme.warn }
			)
			else false,
		Kit.card({ Kit.text(if tooLong then string.sub(text, 1, 12000) else text, { size = 13, font = Theme.mono, wrap = true, copy = true }) }),
	}
end

return {
	id = "Results",
	label = "Results",
	render = function(context: any): { any }
		local store, ui = context.store, context.ui
		local report = store.viewing
		if not report then
			return {
				Kit.empty(
					"No results yet",
					"Run your tests and the results appear here.",
					{ Kit.button("Run all tests", function() context.run(nil) end, { style = "primary", disabled = store.running ~= nil }) }
				),
			}
		elseif ui.exporting then
			return export(context, report)
		end
		local summary = report.summary
		local bad = summary.failed + summary.errored + summary.timedOut
		ui.open = ui.open or {}
		local filter = ui.resultFilter or (if bad > 0 then "attention" else "all")
		local errors = report.runtimeErrors
		local out = {
			Kit.row({ gap = 8, wraps = true }, {
				Kit.button(
					"Run failed again",
					function() context.runFailed(report) end,
					{ style = if bad > 0 then "primary" else "normal", disabled = bad == 0 or store.running ~= nil }
				),
				Kit.button("Export", function()
					ui.exporting = true
					store:changed()
				end),
			}),
			Kit.dim(
				`{context.when(report.startedAt)}, run {report.runId}{if report.label ~= "" then `, version {report.label}` else ""}{if report.git
					then `, commit {string.sub(report.git.commit or "", 1, 8)}`
					else ""}. {summary.passed} passed, {bad} need attention, {summary.skipped} skipped, {summary.canceled} canceled. {summary.assertions} checks in {Util.formatDuration(
					report.duration
				)}.`,
				{ wrap = true }
			),
			Kit.choice(
				{ { "attention", `Needs attention {bad}` }, { "all", `All tests {summary.total}` }, { "errors", `Script errors {#errors}` } },
				filter,
				function(id)
					ui.resultFilter = id
					store:changed()
				end
			),
			Kit.input(ui.resultSearch or "", function(text)
				ui.resultSearch = text
				store:changed()
			end, { placeholder = "Filter this list, then press Enter", name = "Filter" }),
		} :: { any }
		for _, item in report.infrastructure do
			table.insert(out, Kit.card({ Kit.tag("3MD PlayCheck or Studio problem", Theme.warn), Kit.text(item.message, { wrap = true, copy = true }) }))
		end
		local search = string.lower(ui.resultSearch or "")
		local shown = 0
		if filter == "errors" then
			for _, entry in errors do
				if search == "" or string.find(string.lower(entry.message .. " " .. (entry.trace or "")), search, 1, true) then
					shown += 1
					local source = entry.trace and string.match(entry.trace, "^([^\n]-), line %d+")
					local line = entry.trace and string.match(entry.trace, "line (%d+)")
					table.insert(
						out,
						Kit.card({
							Kit.row({ gap = 12, wraps = true }, {
								Kit.tag(if entry.level == "error" then "Error" else "Warning", if entry.level == "error" then Theme.bad else Theme.warn),
								Kit.dim(entry.context),
								Kit.dim(`{entry.session} session`),
								entry.count > 1 and Kit.dim(`{entry.count} times`) or false,
							}),
							Kit.text(entry.message, { wrap = true, copy = true }),
							entry.trace and Kit.text(entry.trace, { size = 13, font = Theme.mono, wrap = true, copy = true, color = Theme.dim }) or false,
							source and Kit.button("Open script", function() context.openSource(`{source}:{line}`) end, { small = true }) or false,
						}, { gap = 6 })
					)
				end
			end
		else
			local rows = {}
			for _, test in report.tests do
				local keep = (filter == "all" or Status.isBad(test.status))
					and (search == "" or string.find(string.lower(test.id .. " " .. test.status), search, 1, true))
				if keep then
					shown += 1
					if shown <= LIMIT then
						table.insert(
							rows,
							Details.test(context, test, ui.open[test.id] == true, function()
								ui.open[test.id] = not ui.open[test.id] or nil
								store:changed()
							end)
						)
					end
				end
			end
			if shown > 0 then table.insert(out, Kit.column({ gap = 3 }, rows)) end
			if shown > LIMIT then table.insert(out, Kit.dim(`Showing the first {LIMIT} of {shown}. Filter the list to see others.`)) end
		end
		if shown == 0 then
			table.insert(
				out,
				Kit.dim(
					if search ~= ""
						then "Nothing matches that filter."
						elseif filter == "errors" then "No script errors or warnings were recorded."
						else "Every test that ran has passed.",
					{ size = 15 }
				)
			)
		end
		return out
	end,
}
