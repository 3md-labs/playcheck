local Kit = require("../Kit")
local Theme = require("../Theme")

return {
	id = "Extensions",
	label = "Extensions",
	render = function(context: any): { any }
		local catalog = context.store.catalog
		local out = {
			Kit.dim(
				"Extensions add checks and scenario steps. They are ModuleScripts in ServerStorage.PlayCheckExtensions and run only inside test sessions. Only add ones you trust: they are code, like any other module.",
				{ wrap = true, size = 15 }
			),
			Kit.row({ gap = 8, wraps = true }, {
				Kit.button("Create an extension", function() context.addTemplate("extension") end),
				Kit.button("Scan again", function() context.scan() end, { disabled = context.store.running ~= nil }),
			}),
		} :: { any }
		if not catalog then
			table.insert(out, Kit.dim("Scan for tests to see what is installed."))
			return out
		end
		for _, extension in catalog.extensions or {} do
			table.insert(
				out,
				Kit.card({
					Kit.row({ gap = 10, wraps = true }, {
						Kit.text(extension.name, { size = 16, font = Theme.bold }),
						Kit.dim(`{extension.version or ""}{if extension.author then ` by {extension.author}` else ""}`),
					}),
					extension.description and Kit.dim(extension.description, { wrap = true }) or false,
				}, { gap = 4 })
			)
		end
		if #(catalog.extensions or {}) == 0 then table.insert(out, Kit.dim("No extensions are installed.")) end
		local function names(title: string, list: { any }, none: string)
			table.insert(
				out,
				Kit.card({
					Kit.heading(title),
					Kit.text(if #list > 0 then table.concat(list, ", ") else none, { wrap = true, color = if #list > 0 then Theme.text else Theme.dim }),
				}, { gap = 4 })
			)
		end
		local actions = {}
		for name in catalog.actions or {} do
			table.insert(actions, name)
		end
		table.sort(actions)
		names("Adapters", catalog.adapters or {}, "None. Adapters tell 3MD PlayCheck how to read your objectives, story and inventory.")
		names("Checkpoints", catalog.checkpoints or {}, "None. A checkpoint lets a test start in the middle of the game.")
		names("Extra scenario steps", actions, "None.")
		return out
	end,
}
