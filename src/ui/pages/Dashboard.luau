local Compare = require("../../core/Compare")
local Kit = require("../Kit")
local Status = require("../../core/Status")
local Theme = require("../Theme")
local Util = require("../../core/Util")

local function welcome(context: any): { any }
	local function step(number: number, title: string, body: string, control: any): Frame
		return Kit.card({ Kit.text(`{number}. {title}`, { size = 17, font = Theme.bold, wrap = true }), Kit.dim(body, { wrap = true, size = 15 }), control })
	end
	return {
		Kit.text("Test your game without playing it by hand", { size = 24, font = Theme.bold, wrap = true }),
		Kit.dim(
			"3MD PlayCheck starts Studio playtests, checks the things you tell it to, and keeps a history so you notice when something breaks.",
			{ size = 16, wrap = true }
		),
		step(
			1,
			"Add your first tests",
			"Adds one ModuleScript to ServerStorage.PlayCheckTests. Nothing else in your place changes, and Undo removes it.",
			Kit.row({ gap = 8, wraps = true }, {
				Kit.button("Add player tests", function() context.addTemplate("player") end, { style = "primary" }),
				Kit.button("See all templates", function() context.go("Create") end),
			})
		),
		step(
			2,
			"Run them",
			"Studio starts a playtest by itself, then stops it. Test files are never used in your published game.",
			Kit.button("Run all tests", function() context.run(nil) end)
		),
		step(
			3,
			"Know what 3MD PlayCheck does",
			"It reads its own test folders, starts playtests, and saves history on this computer. It sends nothing anywhere. If your game saves data in Studio, your own scripts still do so during a playtest, so use a test place or a mock store.",
			Kit.button("Got it", function() context.store:setWelcomed() end)
		),
	}
end

local function historyStrip(context: any): Frame
	local store = context.store
	local columns = {}
	for index = math.min(#store.reports, 20), 1, -1 do
		local report = store.reports[index]
		local summary = report.summary
		local share = if summary.total > 0 then summary.passed / summary.total else 0
		local button = Kit.new("TextButton", {
			Name = `Run {report.runId}`,
			Text = "",
			Size = UDim2.fromOffset(16, 48),
			BackgroundTransparency = 0,
			BackgroundColor3 = Theme.raised,
			AutoButtonColor = false,
		}, {
			Kit.corner(4),
			Kit.new("Frame", {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.fromScale(1, math.max(share, 0.06)),
				BackgroundTransparency = 0,
				BackgroundColor3 = if report.outcome == "passed" then Theme.good elseif report.outcome == "failed" then Theme.bad else Theme.neutral,
			}, { Kit.corner(4) }),
		})
		button.Activated:Connect(function()
			store.viewing = report
			context.go("Results")
		end)
		table.insert(columns, button)
	end
	return Kit.row({ gap = 5, wraps = true }, columns)
end

return {
	id = "Dashboard",
	label = "Dashboard",
	render = function(context: any): { any }
		local store = context.store
		local report = store.reports[1]
		if not report and (not store.welcomed or not store.catalog or #store.catalog.tests == 0) then
			return welcome(context)
		elseif not report then
			return {
				Kit.empty(
					`{#store.catalog.tests} tests are ready`,
					"Run them to see results here.",
					{ Kit.button("Run all tests", function() context.run(nil) end, { style = "primary" }) }
				),
			}
		end
		local summary = report.summary
		local bad = summary.failed + summary.errored + summary.timedOut
		local parts, legend = {}, {}
		for _, status in { "passed", "failed", "errored", "timedOut", "skipped", "canceled" } do
			table.insert(parts, { summary[status], Theme.status[status] })
			if summary[status] > 0 then table.insert(legend, Kit.tag(`{summary[status]} {string.lower(Status.LABELS[status])}`, Theme.status[status])) end
		end
		local out = {
			Kit.card({
				Kit.row({ gap = 12, wraps = true }, {
					Kit.text(
						if report.outcome == "passed"
							then `All {summary.passed} passed`
							elseif bad > 0 then `{bad} of {summary.total} need attention`
							elseif report.outcome == "canceled" then "The last run was stopped"
							else "The last run did not finish",
						{ size = 26, font = Theme.bold }
					),
				}),
				Kit.dim(
					`{context.when(report.startedAt)}{if report.label ~= "" then `, version {report.label}` else ""}, took {Util.formatDuration(report.duration)}`,
					{ wrap = true }
				),
				Kit.bar(parts, 10),
				Kit.row({ gap = 16, wraps = true }, legend),
				Kit.row({ gap = 8, wraps = true, pad = { 0, 4 } }, {
					Kit.button("Run all tests", function() context.run(nil) end, { style = "primary", disabled = store.running ~= nil }),
					bad > 0 and Kit.button("Run failed again", function() context.runFailed(report) end, { disabled = store.running ~= nil }) or false,
					Kit.button("See results", function()
						store.viewing = if store.viewing and store.viewing.runId == report.runId then store.viewing else report
						context.go("Results")
					end),
				}),
			}, { gap = 10, pad = 18 }),
		} :: { any }
		local previous = store:previousOf(report.runId)
		if previous then
			local comparison = Compare.reports(previous, report)
			local lines = {}
			for _, entry in
				{
					{ comparison.regressions, "newly failing", Theme.bad },
					{ comparison.fixed, "fixed", Theme.good },
					{ comparison.newErrors, "new script errors", Theme.bad },
					{ comparison.slower, "slower", Theme.warn },
				}
			do
				if #entry[1] > 0 then table.insert(lines, Kit.tag(`{#entry[1]} {entry[2]}`, entry[3])) end
			end
			table.insert(
				out,
				Kit.card({
					Kit.heading(
						"Since the run before",
						{ Kit.button("Details", function()
							context.ui.compare = report.runId
							context.go("History")
						end, { small = true }) }
					),
					if #lines > 0 then Kit.row({ gap = 16, wraps = true }, lines) else Kit.dim("No changes."),
				})
			)
		end
		if bad > 0 then
			local rows = { Kit.heading("Needs attention") } :: { any }
			local shown = 0
			for _, test in report.tests do
				if Status.isBad(test.status) then
					shown += 1
					if shown > 6 then
						table.insert(rows, Kit.dim(`and {bad - 6} more`))
						break
					end
					table.insert(
						rows,
						Kit.item({
							Kit.new("Frame", { Size = UDim2.fromOffset(92, 20) }, { Kit.status(test.status) }),
							Kit.column({ gap = 1, props = { Size = UDim2.fromScale(0, 0), fill = true } }, {
								Kit.text(test.id, { wrap = true }),
								test.failures[1] and Kit.dim(Util.truncate(test.failures[1].message, 140), { wrap = true }) or false,
							}),
						}, function()
							store.viewing = report
							context.ui.open = { [test.id] = true }
							context.go("Results")
						end, { pad = { 0, 5 }, name = test.id })
					)
				end
			end
			table.insert(out, Kit.card(rows, { gap = 4 }))
		end
		if #store.reports > 1 then
			table.insert(
				out,
				Kit.card({ Kit.heading("Recent runs"), Kit.dim("Taller bars mean more tests passed. Newest on the right."), historyStrip(context) })
			)
		end
		return out
	end,
}
