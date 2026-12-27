-- Prints the generated part of the reference as Markdown. Run by build-reference.mjs.
local Assertions = require("../src/core/Assertions")
local StepSchema = require("../src/core/StepSchema")
local Config = require("../src/core/Config")
local Util = require("../src/core/Util")

local function cell(text: any): string
	return (string.gsub(tostring(text), "|", "\\|"))
end

print("## Assertions\n")
print("| Name | Arguments and meaning |\n|---|---|")
for _, name in Util.sortedKeys(Assertions.library) do
	print(`| \`{name}\` | {cell(Assertions.library[name].help)} |`)
end

print("\n## Scenario steps\n")
for _, group in StepSchema.GROUPS do
	local rows = {}
	for _, name in Util.sortedKeys(StepSchema.steps) do
		local step = StepSchema.steps[name]
		if step.group == group then
			local params = {}
			for _, param in step.params do
				local extra = if param.required then "required" elseif param.default ~= nil then `default {param.default}` else "optional"
				table.insert(params, `\`{param.name}\` ({param.type}, {extra}): {param.help}`)
			end
			table.insert(rows, `| \`{name}\` | {cell(step.help)} | {cell(if #params > 0 then table.concat(params, "<br>") else "None")} |`)
		end
	end
	if #rows > 0 then
		print(`### {group}\n\n| Action | What it does | Fields |\n|---|---|---|\n{table.concat(rows, "\n")}\n`)
	end
end

print("## Setting defaults\n\n| Setting | Default |\n|---|---|")
for _, name in Util.sortedKeys(Config.DEFAULTS) do
	local value = Config.DEFAULTS[name]
	if type(value) ~= "table" then
		print(`| \`{name}\` | \`{if value == "" then "(empty)" else tostring(value)}\` |`)
	end
end

print("\n## Performance presets\n\nStarting points only; Roblox does not publish universal requirements.\n")
local limits = Util.sortedKeys(Config.PRESETS.general)
print(`| Preset | {table.concat(limits, " | ")} |\n|---|{string.rep("---|", #limits)}`)
for _, preset in Config.PRESET_ORDER do
	local values = {}
	for _, limit in limits do
		table.insert(values, tostring(Config.PRESETS[preset][limit]))
	end
	print(`| {preset} | {table.concat(values, " | ")} |`)
end
