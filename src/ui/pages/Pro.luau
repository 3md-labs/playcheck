local Kit = require("../Kit")
local Theme = require("../Theme")

local FEATURES = {
	{ "Visual scenario builder", "Add, reorder, duplicate and check steps without writing code. It saves the same open format this edition runs." },
	{ "Recorder", "Turns prompts, button presses and state changes from a playtest you start into scenario steps." },
	{ "Regression dashboard", "Compare any two runs, mark a known-good baseline, and see trends for each test." },
	{ "Custom reports", "Your own title, colours and sections." },
}

return {
	id = "Pro",
	label = "Pro",
	render = function(_context: any): { any }
		local out = {
			Kit.text("3MD PlayCheck Pro", { size = 22, font = Theme.bold, wrap = true }),
			Kit.dim(
				"A separate one-time purchase for people who want the extras below. It is not for sale yet. Everything in this free edition stays free, with no limits on tests, runs or exports.",
				{ size = 15, wrap = true }
			),
		} :: { any }
		for _, feature in FEATURES do
			table.insert(
				out,
				Kit.card({ Kit.text(feature[1], { size = 16, font = Theme.bold, wrap = true }), Kit.dim(feature[2], { wrap = true }) }, { gap = 3 })
			)
		end
		return out
	end,
}
