local Kit = require("../Kit")
local Templates = require("../../plugin/Templates")
local Theme = require("../Theme")

return {
	id = "Create",
	label = "Create",
	render = function(context: any): { any }
		local out = {
			Kit.text("Add a starter file", { size = 20, font = Theme.bold, wrap = true }),
			Kit.dim(
				"Each one adds a single ModuleScript under ServerStorage and opens it for you. Undo removes it. Nothing runs until you run it.",
				{ size = 15, wrap = true }
			),
		} :: { any }
		for _, template in Templates.list do
			table.insert(
				out,
				Kit.card({
					Kit.row({ gap = 14 }, {
						Kit.column({ gap = 3, props = { Size = UDim2.fromScale(0, 0), fill = true } }, {
							Kit.text(template.title, { size = 16, font = Theme.bold, wrap = true }),
							Kit.dim(template.summary, { wrap = true }),
							Kit.dim(`ServerStorage.{template.folder}.{template.file}`, { size = 13, font = Theme.mono, wrap = true }),
						}),
						Kit.button("Add", function() context.addTemplate(template.id) end, { name = `Add {template.id}` }),
					}),
				})
			)
		end
		return out
	end,
}
