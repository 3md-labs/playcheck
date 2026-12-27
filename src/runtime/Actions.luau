-- How each built-in scenario step runs. Their inputs are in core/StepSchema.
local Assertions = require("../core/Assertions")
local Resolve = require("./Resolve")

local Actions = {}

function Actions.exists(t, step)
	t.require.eventually(function() return Resolve.find(step.target) ~= nil end, step.timeout, `{step.target} should exist`)
end

function Actions.notExists(t, step)
	t.require.eventually(function() return Resolve.find(step.target) == nil end, step.timeout, `{step.target} should not exist`)
end

function Actions.property(t, step)
	local instance = t:waitFor(step.target, function() return Resolve.find(step.target) end, step.timeout)
	local deadline = os.clock() + step.timeout
	while os.clock() < deadline and not Assertions.matchesValue(instance[step.name], step.equals) do
		task.wait()
	end
	t.require.property(instance, step.name, step.equals, `{step.target}.{step.name} should be {tostring(step.equals)}`)
end

function Actions.attribute(t, step)
	local instance = t:waitFor(step.target, function() return Resolve.find(step.target) end, step.timeout)
	t.require.becomes(
		function() return instance:GetAttribute(step.name) end,
		step.equals,
		step.timeout,
		`Attribute {step.name} on {step.target} should be {tostring(step.equals)}`
	)
end

function Actions.tag(t, step) t.require.hasTag(step.target, step.name, `{step.target} should have the tag "{step.name}"`) end

function Actions.objective(t, step) t:expectObjective(step.id, step.timeout) end
function Actions.objectiveComplete(t, step) t:expectObjectiveComplete(step.id, step.timeout) end
function Actions.scene(t, step) t:expectScene(step.id, step.timeout) end
function Actions.hasItem(t, step) t:expectItem(step.item, step.player, step.timeout) end
function Actions.noRuntimeErrors(t) t.require.noRuntimeErrors("No game script should have errored") end

function Actions.event(t, step)
	local instance = t:get(step.target)
	local signal
	if instance:IsA("BindableEvent") then
		signal = instance.Event
	elseif instance:IsA("RemoteEvent") or instance:IsA("UnreliableRemoteEvent") then
		signal = instance.OnServerEvent
	else
		t:fail(`{step.target} is a {instance.ClassName}; this step needs a BindableEvent or RemoteEvent`)
	end
	t.require.fires(signal, step.timeout, `{step.target} should fire`)
end

function Actions.wait(_, step) task.wait(step.seconds) end
function Actions.prompt(t, step) t:prompt(step.target, step.player, { moveThere = step.moveThere }) end
function Actions.clickGui(t, step) t:clickGui(step.target, step.player, step.timeout) end
function Actions.key(t, step) t:key(step.key, step.player, step.hold) end
function Actions.moveTo(t, step) t:moveTo(step.player, step.target, step.timeout) end
function Actions.teleport(t, step) t:teleport(step.player, step.target) end
function Actions.respawn(t, step) t:respawn(step.player) end
function Actions.checkpoint(t, step) t:checkpoint(step.id) end
function Actions.setAttribute(t, step) t:setAttribute(step.target, step.name, step.value) end
function Actions.setProperty(t, step) t:setProperty(step.target, step.name, step.value) end
function Actions.log(t, step) t:log(step.text) end

return Actions
