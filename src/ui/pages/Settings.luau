local Config = require("../../core/Config")
local Kit = require("../Kit")
local Project = require("../../plugin/Project")
local Theme = require("../Theme")

return {
	id = "Settings",
	label = "Settings",
	render = function(context: any): { any }
		local store, ui = context.store, context.ui
		local config = store.config
		local function number(key: string, label: string, help: string): Frame
			return Kit.field(
				label,
				help,
				Kit.input(tostring(config[key]), function(text)
					local value = tonumber(text)
					if value then
						store:setConfig({ [key] = value })
					else
						store:notify(`{label} needs a number.`, "bad")
					end
				end, { width = 90, name = key })
			)
		end
		local function toggle(key: string, label: string, help: string): Frame
			return Kit.field(label, help, Kit.checkbox(config[key], function(on) store:setConfig({ [key] = on }) end, key))
		end
		local installed = Project.installed()
		local names = {}
		for _, item in installed do
			table.insert(names, item:GetFullName())
		end
		return {
			Kit.dim("Settings are saved on this computer for this place.", { wrap = true }),
			Kit.card({
				Kit.heading("Running tests"),
				Kit.field(
					"Version label",
					"Added to each new run so you can tell them apart.",
					Kit.input(config.versionLabel, function(text) store:setConfig({ versionLabel = text }) end, { width = 150, name = "versionLabel" })
				),
				number("defaultTimeout", "Time limit", "Seconds a test may take unless it sets its own."),
				number("defaultRetries", "Retries", "Extra attempts after a failure. A test that then passes is marked flaky."),
				number("seed", "Random seed", "Makes t.random repeat the same numbers every run."),
				toggle("failOnRuntimeErrors", "Script errors fail the test", "Any game script error during a test fails it."),
			}, { gap = 14 }),
			Kit.card({
				Kit.heading("What to collect"),
				toggle("collectWarnings", "Warnings", "Record warnings as well as errors."),
				toggle("collectPerformance", "Performance", "Record frame times, memory and network numbers."),
				toggle(
					"redactSecrets",
					"Hide secrets",
					"Replaces text that looks like a key, token or cookie before a report is saved. It cannot catch everything."
				),
				number("historyLimit", "Runs to keep", "Between 1 and 50."),
				number("companionPort", "Companion port", "Used only when you press Send to companion."),
			}, { gap = 14 }),
			Kit.card({
				Kit.heading("3MD PlayCheck in this place"),
				Kit.dim(if #names > 0 then table.concat(names, "\n") else "3MD PlayCheck has added nothing to this place.", { wrap = true }),
				#names > 0 and (if ui.confirmRemove
					then Kit.column({ gap = 8 }, {
						Kit.text(
							"This removes these folders, including the tests and reports inside them. Undo brings them back until you close the place.",
							{ wrap = true, color = Theme.warn }
						),
						Kit.row({ gap = 8 }, {
							Kit.button("Remove them", function()
								ui.confirmRemove = nil
								local ok, result = Project.removeAll()
								store.catalog = nil
								store:notify(
									if ok then `Removed {result} folder{if result == 1 then "" else "s"}.` else tostring(result),
									if ok then "good" else "bad"
								)
							end, { style = "danger" }),
							Kit.button("Keep them", function()
								ui.confirmRemove = nil
								store:changed()
							end),
						}),
					})
					else Kit.button("Remove 3MD PlayCheck from this place", function()
						ui.confirmRemove = true
						store:changed()
					end, { style = "danger" })) or false,
			}, { gap = 10 }),
			Kit.dim(`3MD PlayCheck {Config.VERSION} by 3M Direct Labs. Not affiliated with or endorsed by Roblox.`, { wrap = true }),
		}
	end,
}
