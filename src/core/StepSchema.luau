--!strict
-- What each scenario step accepts. Pure data: used to validate scenario files,
-- to build editor forms, and to generate the reference documentation.
export type Param = { name: string, type: string, required: boolean?, default: any, help: string }
export type Step = { label: string, group: string, help: string, params: { Param } }

local function p(name: string, kind: string, help: string, required: boolean?, default: any): Param
	return { name = name, type = kind, help = help, required = required, default = default }
end

local TIMEOUT = p("timeout", "number", "Seconds to keep trying", false, 5)
local TARGET = p("target", "path", "Path to the object, such as Workspace.Door", true)
local PLAYER = p("player", "number", "Which player, counting from 1", false, 1)

local StepSchema = {}

StepSchema.steps = {
	exists = { label = "Check an object exists", group = "Check", help = "Waits for the object to appear.", params = { TARGET, TIMEOUT } },
	notExists = { label = "Check an object is gone", group = "Check", help = "Waits for the object to disappear.", params = { TARGET, TIMEOUT } },
	property = {
		label = "Check a property",
		group = "Check",
		help = "Waits for the property to have the value.",
		params = { TARGET, p("name", "string", "Property name", true), p("equals", "any", "Expected value", true), TIMEOUT },
	},
	attribute = {
		label = "Check an attribute",
		group = "Check",
		help = "Waits for the attribute to have the value.",
		params = { TARGET, p("name", "string", "Attribute name", true), p("equals", "any", "Expected value", true), TIMEOUT },
	},
	tag = { label = "Check a tag", group = "Check", help = "Checks that the object has a tag.", params = { TARGET, p("name", "string", "Tag name", true) } },
	objective = {
		label = "Check the active objective",
		group = "Check",
		help = "Needs an objectives adapter.",
		params = { p("id", "string", "Objective the game should be showing", true), TIMEOUT },
	},
	objectiveComplete = {
		label = "Check an objective is complete",
		group = "Check",
		help = "Needs an objectives adapter.",
		params = { p("id", "string", "Objective that should be complete", true), TIMEOUT },
	},
	scene = {
		label = "Check the current scene",
		group = "Check",
		help = "Needs a story adapter.",
		params = { p("id", "string", "Scene the game should be in", true), TIMEOUT },
	},
	hasItem = {
		label = "Check a player has an item",
		group = "Check",
		help = "Looks in the Backpack and character, or uses an inventory adapter.",
		params = { p("item", "string", "Item name", true), PLAYER, TIMEOUT },
	},
	noRuntimeErrors = { label = "Check for script errors", group = "Check", help = "Fails if any game script has errored since the test began.", params = {} },
	event = {
		label = "Wait for an event",
		group = "Wait",
		help = "Waits for a BindableEvent, or a RemoteEvent sent to the server.",
		params = { TARGET, TIMEOUT },
	},
	wait = {
		label = "Wait a fixed time",
		group = "Wait",
		help = "Prefer waiting for a condition; fixed waits make tests slow and flaky.",
		params = { p("seconds", "number", "How long", true, 1) },
	},
	prompt = {
		label = "Trigger a proximity prompt",
		group = "Act",
		help = "Holds the prompt on the player's client through ProximityPrompt's own input methods.",
		params = { TARGET, PLAYER, p("moveThere", "boolean", "Move the character next to it first", false, true) },
	},
	clickGui = {
		label = "Click an on-screen button",
		group = "Act",
		help = "Sends a simulated mouse click at the button.",
		params = { p("target", "path", "Path under PlayerGui, such as Menu.PlayButton", true), PLAYER, TIMEOUT },
	},
	key = {
		label = "Press a key",
		group = "Act",
		help = "Sends a simulated key press to the player's client.",
		params = { p("key", "string", "KeyCode name, such as E", true), p("hold", "number", "Seconds to hold", false, 0.1), PLAYER },
	},
	moveTo = {
		label = "Walk to an object",
		group = "Act",
		help = "Walks the character with Humanoid:MoveTo. It does not path around obstacles.",
		params = { TARGET, PLAYER, p("timeout", "number", "Seconds allowed", false, 15) },
	},
	teleport = { label = "Move a player instantly", group = "Act", help = "Places the character next to the object.", params = { TARGET, PLAYER } },
	respawn = { label = "Respawn a player", group = "Act", help = "Reloads the character and waits for it.", params = { PLAYER } },
	checkpoint = {
		label = "Start from a checkpoint",
		group = "Set up",
		help = "Runs the setup code registered for the checkpoint.",
		params = { p("id", "string", "Checkpoint name", true) },
	},
	setAttribute = {
		label = "Set an attribute",
		group = "Set up",
		help = "Changes game state for this session only.",
		params = { TARGET, p("name", "string", "Attribute name", true), p("value", "any", "New value", true) },
	},
	setProperty = {
		label = "Set a property",
		group = "Set up",
		help = "Changes game state for this session only.",
		params = { TARGET, p("name", "string", "Property name", true), p("value", "any", "New value", true) },
	},
	log = { label = "Write a note", group = "Other", help = "Adds a line to the test's log.", params = { p("text", "string", "What to write", true) } },
} :: { [string]: Step }

StepSchema.GROUPS = { "Set up", "Act", "Wait", "Check", "Custom", "Other" }
StepSchema.TYPES = { string = true, number = true, boolean = true, path = true, any = true }

function StepSchema.validateDefinition(name: any, definition: any): string?
	if type(name) ~= "string" or not string.match(name, "^%a[%w_]*$") then
		return "An action name must start with a letter and use only letters, digits and underscores."
	elseif type(definition) ~= "table" or type(definition.run) ~= "function" then
		return `Action "{name}" needs a run function.`
	elseif definition.params ~= nil and type(definition.params) ~= "table" then
		return `Action "{name}" has params that are not a list.`
	end
	for index, param in definition.params or {} do
		if type(param) ~= "table" or type(param.name) ~= "string" or not StepSchema.TYPES[param.type] then
			return `Action "{name}", param {index} needs a name and a type (string, number, boolean, path or any).`
		end
	end
	return nil
end

return StepSchema
