local Compare = require("../../core/Compare")
local Details = require("../Details")
local Kit = require("../Kit")
local Theme = require("../Theme")
local Util = require("../../core/Util")

return {
	id = "History",
	label = "History",
	render = function(context: any): { any }
		local store, ui = context.store, context.ui
		local import = Kit.button("Import a JSON report", context.importReport)
		if #store.reports == 0 then
			return { Kit.empty("No saved runs", `The last {store.config.historyLimit} runs of this place are kept on this computer.`, { import }) }
		end
		if ui.compare then
			for _, report in store.reports do
				local previous = report.runId == ui.compare and store:previousOf(report.runId)
				if previous then
					local out = {
						Kit.button("Back to history", function()
							ui.compare = nil
							store:changed()
						end),
						Kit.text("What changed", { size = 20, font = Theme.bold, wrap = true }),
						Kit.dim(`{context.when(previous.startedAt)} compared with {context.when(report.startedAt)}`, { wrap = true }),
					}
					table.move(Details.comparison(Compare.reports(previous, report)), 1, 99, #out + 1, out)
					return out
				end
			end
			ui.compare = nil
		end
		local out = {
			Kit.dim(`{#store.reports} of up to {store.config.historyLimit} runs saved on this computer. Name a run to remember what it was.`, { wrap = true }),
			import,
		} :: { any }
		for _, report in store.reports do
			local summary = report.summary
			local bad = summary.failed + summary.errored + summary.timedOut
			table.insert(
				out,
				Kit.card({
					Kit.row({ gap = 12, wraps = true }, {
						Kit.status(report.outcome == "empty" and "skipped" or report.outcome),
						Kit.text(context.when(report.startedAt), { font = Theme.medium }),
						Kit.dim(`{summary.passed} passed, {bad} need attention, {Util.formatDuration(report.duration)}`),
					}),
					Kit.row({ gap = 8, wraps = true }, {
						Kit.input(
							report.label,
							function(text) store:labelReport(report.runId, text) end,
							{ width = 150, placeholder = "Version or note", name = `Label {report.runId}` }
						),
						Kit.button("Open", function()
							if not store.viewing or store.viewing.runId ~= report.runId then store.viewing = report end
							context.go("Results")
						end, { name = `Open {report.runId}` }),
						store:previousOf(report.runId) and Kit.button("Compare with before", function()
							ui.compare = report.runId
							store:changed()
						end, { name = `Compare {report.runId}` }) or false,
						Kit.button("Delete", function() store:removeReport(report.runId) end, { style = "danger", name = `Delete {report.runId}` }),
					}),
				})
			)
		end
		return out
	end,
}
