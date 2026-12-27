-- Shared pieces that show one test result or one comparison.
local Kit = require("./Kit")
local Status = require("../core/Status")
local Theme = require("./Theme")
local Util = require("../core/Util")

local Details = {}

local function pair(label: string, value: any): any
	if value == nil or value == "" then return false end
	return Kit.row({ gap = 10, align = Enum.VerticalAlignment.Top }, {
		Kit.new("TextLabel", {
			Text = label,
			TextSize = 14,
			FontFace = Theme.font,
			TextColor3 = Theme.dim,
			Size = UDim2.fromOffset(72, 18),
			TextXAlignment = Enum.TextXAlignment.Left,
		}),
		Kit.text(value, { size = 14, wrap = "row", copy = true, font = Theme.mono }),
	})
end

function Details.failure(context: any, failure: any): Frame
	local buttons = {}
	if failure.source then table.insert(buttons, Kit.button("Open test file", function() context.openSource(failure.source) end, { small = true })) end
	if failure.subject and string.find(failure.subject, ".", 1, true) then
		table.insert(buttons, Kit.button("Select object", function() context.select(failure.subject) end, { small = true }))
	end
	return Kit.column({ gap = 5, pad = { 0, 4 } }, {
		Kit.text(
			failure.message,
			{ size = 15, font = Theme.medium, wrap = true, copy = true, color = if failure.kind == "runtime" then Theme.warn else Theme.bad }
		),
		pair("Type", Status.KINDS[failure.kind] or failure.kind),
		pair("Expected", failure.expected),
		pair("Actual", failure.actual),
		pair("Object", failure.subject),
		pair("Where", failure.source),
		pair("Side", failure.context),
		if #buttons > 0 then Kit.row({ gap = 6, wraps = true }, buttons) else false,
	})
end

function Details.test(context: any, test: any, open: boolean, toggle: () -> ()): Frame
	local ui = context.ui
	local row = Kit.item({
		Kit.new("Frame", { Size = UDim2.fromOffset(92, 20) }, { Kit.status(test.status) }),
		Kit.text(if ui.showSuite == false then test.name else test.id, { cut = true }),
		test.flaky and Kit.tag("Flaky", Theme.warn) or false,
		Kit.dim(if test.status == "skipped" or test.status == "canceled" then "" else Util.formatDuration(test.duration)),
	}, toggle, { open = open, name = test.id })
	if not open then return row end
	local body = {
		Kit.row({ gap = 14, wraps = true }, {
			Kit.dim(`{if test.mode == "multiplayer" then `{test.players} players` elseif test.mode == "play" then "1 player" else "Server only"}`),
			Kit.dim(`{test.assertions} check{if test.assertions == 1 then "" else "s"}`),
			test.attempts > 1 and Kit.dim(`{test.attempts} attempts`) or false,
			#(test.tags or {}) > 0 and Kit.dim(table.concat(test.tags, ", ")) or false,
		}),
		test.skipReason and Kit.dim(`Skipped: {test.skipReason}`, { wrap = true }) or false,
		test.status == "canceled" and Kit.dim("The session ended before this test finished.", { wrap = true }) or false,
	} :: { any }
	for _, failure in test.failures or {} do
		table.insert(body, Kit.line())
		table.insert(body, Details.failure(context, failure))
	end
	if test.logs and #test.logs > 0 then
		table.insert(body, Kit.line())
		table.insert(body, Kit.dim("Log"))
		local lines = {}
		for _, entry in test.logs do
			table.insert(lines, if type(entry) == "table" then tostring(entry.text or entry.message) else tostring(entry))
		end
		table.insert(body, Kit.text(table.concat(lines, "\n"), { size = 13, font = Theme.mono, wrap = true, copy = true, color = Theme.dim }))
	end
	return Kit.column(
		{ gap = 2, props = { BackgroundTransparency = 0, BackgroundColor3 = Theme.card } },
		{ Kit.corner(6), row, Kit.column({ gap = 8, pad = { 14, 10 } }, body) }
	)
end

local GROUPS = {
	{ "regressions", "Newly failing", Theme.bad },
	{ "fixed", "Fixed", Theme.good },
	{ "stillFailing", "Still failing", Theme.warn },
	{ "added", "New in this run", Theme.info },
	{ "removed", "Gone from this run", Theme.neutral },
	{ "newlySkipped", "Newly skipped", Theme.neutral },
	{ "slower", "Slower", Theme.warn },
	{ "faster", "Faster", Theme.good },
	{ "newErrors", "New script errors", Theme.bad },
	{ "resolvedErrors", "Script errors gone", Theme.good },
}

-- Every non-empty group of a comparison.
function Details.comparison(comparison: any): { any }
	local out = {}
	for _, group in GROUPS do
		local items = comparison[group[1]]
		if items and #items > 0 then
			local rows = { Kit.tag(`{group[2]}: {#items}`, group[3]) } :: { any }
			for index, item in items do
				if index > 12 then
					table.insert(rows, Kit.dim(`and {#items - 12} more`))
					break
				end
				local text = item.id or item.message
				if group[1] == "slower" or group[1] == "faster" then
					text ..= `  ({Util.formatDuration(item.before)} to {Util.formatDuration(item.after)})`
				end
				table.insert(rows, Kit.text(text, { size = 14, wrap = true }))
			end
			table.insert(out, Kit.card(rows, { gap = 5 }))
		end
	end
	if #out == 0 then table.insert(out, Kit.dim("Nothing changed between these two runs.", { wrap = true })) end
	return out
end

return Details
