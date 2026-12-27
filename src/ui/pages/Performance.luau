local Config = require("../../core/Config")
local Kit = require("../Kit")
local Theme = require("../Theme")

local PRESETS = { mobile = "Mobile", general = "General", desktop = "Desktop", cinematic = "Cinematic" }
local FIELDS = {
	{ "minClientFps", "Lowest average frames per second" },
	{ "maxFrameMsP95", "Highest frame time, 95th percentile (ms)" },
	{ "maxClientMemoryMb", "Highest client memory (MB)" },
	{ "maxServerHeartbeatMsP95", "Highest server step interval, 95th percentile (ms)" },
	{ "maxLoadSeconds", "Longest time until ready (s)" },
}

return {
	id = "Performance",
	label = "Performance",
	render = function(context: any): { any }
		local store = context.store
		local report = store.viewing
		local config = store.config
		local out = {
			Kit.dim(
				"Measured in Studio on this computer. Use these numbers to compare your own runs. They do not predict phones, consoles or live servers. Studio's own memory is included.",
				{ wrap = true, size = 15 }
			),
		} :: { any }
		if report and #report.performance > 0 then
			local groups, order = {}, {}
			for _, metric in report.performance do
				local key = if metric.context == "server" then `Server in the {metric.session} session` else `{metric.context} in the {metric.session} session`
				if not groups[key] then
					groups[key] = {}
					table.insert(order, key)
				end
				table.insert(groups[key], metric)
			end
			for _, key in order do
				local rows = { Kit.heading((string.gsub(key, "^client", "Player"))) } :: { any }
				for _, metric in groups[key] do
					table.insert(
						rows,
						Kit.row({ gap = 12 }, {
							Kit.column({ gap = 0, props = { Size = UDim2.fromScale(0, 0), fill = true } }, {
								Kit.text(metric.label, { wrap = true }),
								Kit.dim(`{metric.source} ({metric.basis})`, { size = 13, wrap = true }),
							}),
							metric.limit and Kit.tag(
								if metric.exceeded then `Over limit {metric.limit}` else `Limit {metric.limit}`,
								if metric.exceeded then Theme.bad else Theme.dim
							) or false,
							Kit.text(
								`{context.number(metric.value)}{if metric.unit ~= "" then " " .. metric.unit else ""}`,
								{ font = Theme.bold, color = if metric.exceeded then Theme.bad else Theme.text }
							),
						})
					)
				end
				table.insert(out, Kit.card(rows))
			end
		else
			table.insert(
				out,
				Kit.dim(
					if config.collectPerformance then "Run your tests to collect measurements." else "Collecting is off. Turn it on in Settings.",
					{ size = 15 }
				)
			)
		end
		local choices = {}
		for _, id in Config.PRESET_ORDER do
			table.insert(choices, { id, PRESETS[id] })
		end
		local fields = {
			Kit.heading("Limits"),
			Kit.dim("Starting points only; Roblox sets no universal requirements. Going over a limit is shown here and never fails a test.", { wrap = true }),
			Kit.choice(choices, config.preset, function(id) store:setConfig({ preset = id, thresholds = table.clone(Config.PRESETS[id]) }) end),
		} :: { any }
		for _, field in FIELDS do
			table.insert(
				fields,
				Kit.field(
					field[2],
					nil,
					Kit.input(tostring(config.thresholds[field[1]]), function(text)
						local thresholds = table.clone(config.thresholds)
						thresholds[field[1]] = tonumber(text) or thresholds[field[1]]
						store:setConfig({ thresholds = thresholds })
					end, { width = 90, name = field[1] })
				)
			)
		end
		table.insert(out, Kit.card(fields))
		return out
	end,
}
