-- Builds `t`, the object every test receives.
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")

local Assertions = require("../core/Assertions")
local Resolve = require("./Resolve")
local Runner = require("../core/Runner")
local Scenario = require("../core/Scenario")
local Util = require("../core/Util")

local Context = {}
Context.__index = Context

-- First stack level outside 3MD PlayCheck itself: the line in the test file.
local function callSite(): string?
	for level = 3, 40 do
		local source, line = debug.info(level, "sl")
		if not source then
			return nil
		elseif source ~= "[C]" and not string.find(source, "PlayCheckRuntime", 1, true) then
			return `{source}:{line}`
		end
	end
	return nil
end

-- shared: { registry, collector, bridge, config }
-- Studio slows down windows in the background, so clients get time to answer.
local CLIENT_LIMIT = 20

function Context.new(test: any, record: any, shared: any)
	local self: any = setmetatable({
		name = test.name,
		suite = test.suite,
		id = test.id,
		random = Random.new(shared.config.seed), -- the same sequence on every run
		_record = record,
		_shared = shared,
		_test = test,
	}, Context)
	local env = {
		clock = os.clock,
		wait = task.wait,
		resolve = function(path) return Resolve.find(path) end,
		runtimeErrors = function() return shared.collector:errorsSince(record.errorMark or 0) end,
	}
	local function sink(fatal: boolean)
		return function(name: string, result: any, label: string?)
			record.assertions += 1
			if result.pass then return end
			self:_fail({
				assertion = name,
				message = label or `{result.subject or "Value"}: expected {result.expected}, got {result.actual}`,
				expected = result.expected,
				actual = result.actual,
				subject = result.subject,
				detail = result.detail,
			}, fatal)
		end
	end
	self.check = Assertions.checker(shared.registry.assertions, env, sink(false))
	self.require = Assertions.checker(shared.registry.assertions, env, sink(true))
	return self
end

function Context:_fail(failure: any, fatal: boolean)
	local record = self._record
	failure.kind = failure.kind or "assertion"
	failure.source = callSite()
	failure.context = "server"
	failure.fatal = fatal
	failure.elapsed = os.clock() - record.startedAt
	failure.step = record.step
	if record.status == "passed" then record.status = "failed" end
	if #record.failures < 50 then table.insert(record.failures, failure) end
	if fatal then error(Runner.STOP, 0) end
end

local function misconfigured(message: string): never error(Runner.configurationError(message), 0) end

-- Control -----------------------------------------------------------------
function Context:log(text: any)
	local logs = self._record.logs
	if #logs < Runner.MAX_LOGS then table.insert(logs, string.format("%.2fs  %s", os.clock() - self._record.startedAt, tostring(text))) end
end

function Context:skip(reason: string?) error(Runner.skipSignal(reason), 0) end

function Context:fail(message: string) self:_fail({ message = message }, true) end

function Context:cleanup(callback: () -> ()) table.insert(self._record.cleanups, callback) end

-- Destroys the instance after the test. Returns it for chaining.
function Context:track(instance: Instance): Instance
	self:cleanup(function() instance:Destroy() end)
	return instance
end

function Context:find(path: any): Instance? return Resolve.find(path) end

function Context:get(path: any): Instance
	local instance = Resolve.find(path)
	if not instance then
		self:_fail({ message = `{tostring(path)} should exist`, expected = "to exist", actual = "not found", subject = tostring(path) }, true)
	end
	return instance :: Instance
end

-- Waits for predicate() to return something truthy and returns that value.
function Context:waitFor(label: string, predicate: () -> any, timeout: number?): any
	local limit = timeout or 5
	local deadline = os.clock() + limit
	self._record.waitingFor = `waiting for {label}`
	while true do
		local value = predicate()
		if value then
			self._record.waitingFor = nil
			return value
		elseif os.clock() >= deadline then
			self:_fail({ message = `Timed out waiting for {label}`, expected = `{label} within {limit} s`, actual = "did not happen" }, true)
		end
		task.wait()
	end
end

-- Sets a property or attribute and puts the old value back after the test.
function Context:setProperty(target: any, name: string, value: any)
	local instance = self:get(target) :: any
	local old = instance[name]
	if typeof(old) == "EnumItem" and type(value) == "string" then value = (old.EnumType :: any)[value] end
	instance[name] = value
	self:cleanup(function() instance[name] = old end)
end

function Context:setAttribute(target: any, name: string, value: any)
	local instance = self:get(target)
	local old = instance:GetAttribute(name)
	instance:SetAttribute(name, value)
	self:cleanup(function() instance:SetAttribute(name, old) end)
end

-- Players -----------------------------------------------------------------
function Context:player(which: any): Player
	if typeof(which) == "Instance" then return which end
	local list = self:players()
	local player = list[which or 1]
	if not player then
		if #list == 0 then misconfigured(`This test needs a player. Give it mode = "play" or mode = "multiplayer".`) end
		misconfigured(`This test asked for player {tostring(which)}, but the session has {#list}. Set players = {tostring(which)}.`)
	end
	return player
end

function Context:players(): { Player }
	local list = Players:GetPlayers()
	table.sort(list, function(a, b) return a.Name < b.Name end)
	return list
end

-- Waits for a living, fully spawned character.
function Context:character(which: any, timeout: number?): Model
	local player = self:player(which)
	return self:waitFor(`{player.Name}'s character`, function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character and character.Parent and humanoid and humanoid.Health > 0 and character:FindFirstChild("HumanoidRootPart") then return character end
		return nil
	end, timeout or 15)
end

function Context:respawn(which: any): Model
	local player = self:player(which)
	local old = player.Character
	player:LoadCharacterAsync()
	self:waitFor(`{player.Name} to respawn`, function() return player.Character ~= nil and player.Character ~= old end, 15)
	return self:character(player)
end

function Context:teleport(which: any, target: any)
	local character = self:character(which)
	local position = Resolve.position(target, self:player(which))
	if not position then
		self:_fail({
			message = `Cannot move the player to {tostring(target)}`,
			expected = "an object with a position",
			actual = "not found",
			subject = tostring(target),
		}, true)
	end
	-- Beside the object rather than inside it.
	character:PivotTo(CFrame.new((position :: Vector3) + Vector3.new(0, 3, 4)))
	task.wait(0.1)
end

-- Walks in a straight line with Humanoid:MoveTo.
function Context:moveTo(which: any, target: any, timeout: number?)
	local player = self:player(which)
	local character = self:character(player)
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	local position = Resolve.position(target, player)
	if not position then
		self:_fail(
			{ message = `Cannot walk to {tostring(target)}`, expected = "an object with a position", actual = "not found", subject = tostring(target) },
			true
		)
	end
	local goal = position :: Vector3
	local nextOrder = 0
	self:waitFor(`{player.Name} to reach {tostring(target)}`, function()
		if os.clock() >= nextOrder then -- MoveTo gives up after 8 seconds by itself
			nextOrder = os.clock() + 4
			humanoid:MoveTo(goal)
		end
		local offset = root.Position - goal
		return Vector2.new(offset.X, offset.Z).Magnitude < 4
	end, timeout or 15)
end

-- True when Roblox pathfinding can find a route between the two places.
function Context:hasPath(from: any, to: any, agent: any?): boolean
	local a, b = Resolve.position(from), Resolve.position(to)
	if not a or not b then return false end
	local path = PathfindingService:CreatePath(agent)
	path:ComputeAsync(a, b)
	return path.Status == Enum.PathStatus.Success
end

-- Player input --------------------------------------------------------------
function Context:_client(which: any, limit: number, operation: string, ...: any): any
	local player = self:player(which)
	local ok, result = self._shared.bridge:invoke(player, limit, operation, ...)
	if not ok then
		self:_fail({ message = tostring(result), expected = "the client action to succeed", actual = tostring(result), subject = player.Name }, true)
	end
	return result
end

-- Holds a ProximityPrompt from the player's client and confirms on the server
-- that it triggered for that player.
function Context:prompt(target: any, which: any, options: any?)
	local player = self:player(which)
	local instance = self:get(target)
	local prompt = if instance:IsA("ProximityPrompt") then instance else instance:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		self:_fail(
			{ message = `{tostring(target)} should have a ProximityPrompt`, expected = "a ProximityPrompt", actual = "none", subject = tostring(target) },
			true
		)
	end
	local found = prompt :: ProximityPrompt
	if not (options and options.moveThere == false) then self:teleport(player, found) end
	local triggered = false
	local connection = found.Triggered:Connect(function(by) triggered = triggered or by == player end)
	local ok, problem = self._shared.bridge:invoke(player, found.HoldDuration + 10, "prompt", found)
	local deadline = os.clock() + 2
	while ok and not triggered and os.clock() < deadline do
		task.wait()
	end
	connection:Disconnect()
	if not triggered then
		self:_fail({
			message = `The prompt "{found.ActionText}" did not trigger for {player.Name}`,
			expected = "Triggered fires on the server",
			actual = if ok then "it did not fire" else tostring(problem),
			subject = found:GetFullName(),
		}, true)
	end
	self:log(`Triggered the prompt at {found:GetFullName()} through ProximityPrompt:InputHoldBegin on {player.Name}'s client`)
end

function Context:clickGui(path: string, which: any, timeout: number?)
	self:_client(which, (timeout or 5) + 5, "click", path, timeout)
	self:log(`Sent a simulated mouse click to {path}`)
end

function Context:key(key: any, which: any, hold: number?)
	local name = if typeof(key) == "EnumItem" then key.Name else key
	self:_client(which, (hold or 0) + 5, "key", name, hold)
	self:log(`Sent a simulated {name} key press`)
end

-- Reads client-only state: exists, read, attribute, guiVisible, run, leave.
function Context:client(which: any): any
	local context = self
	local player = self:player(which)
	local api = {}
	function api:exists(path) return context:_client(player, CLIENT_LIMIT, "exists", path) end
	function api:read(path, property) return context:_client(player, CLIENT_LIMIT, "read", path, property) end
	function api:attribute(path, name) return context:_client(player, CLIENT_LIMIT, "attribute", path, name) end
	function api:guiVisible(path) return context:_client(player, CLIENT_LIMIT, "guiVisible", path) end
	function api:run(module, name, ...) return context:_client(player, 20, "run", module, name, ...) end
	function api:leave()
		local ok, canLeave = context._shared.bridge:invoke(player, CLIENT_LIMIT, "leave")
		if player.Parent == nil then
			return -- it left before the answer arrived
		elseif ok and canLeave ~= true then
			misconfigured(`Players can only leave a multiplayer test. Give this test mode = "multiplayer".`)
		end
		context:waitFor(`{player.Name} to leave`, function() return player.Parent == nil end, 15)
	end
	return api
end

-- Project adapters ------------------------------------------------------------
function Context:adapter(name: string, method: string?): any
	local adapter = self._shared.registry.adapters[name]
	if not adapter then
		misconfigured(`This test needs the "{name}" adapter. Register it with pc.adapter("{name}", \{ ... }) so 3MD PlayCheck knows how to read your game.`)
	elseif method and type(adapter[method]) ~= "function" then
		misconfigured(`The "{name}" adapter needs a {method} function.`)
	end
	return adapter
end

function Context:checkpoint(id: string)
	local setup = self._shared.registry.checkpoints[id]
	if not setup then misconfigured(`There is no checkpoint called "{id}". Register it with pc.checkpoint("{id}", function(t) ... end).`) end
	self:log(`Starting from checkpoint "{id}"`)
	setup(self)
end

function Context:expectObjective(id: string, timeout: number?)
	local adapter = self:adapter("objectives", "active")
	return self.require.becomes(function() return adapter.active() end, id, timeout, `Active objective should be "{id}"`)
end

function Context:expectObjectiveComplete(id: string, timeout: number?)
	local adapter = self:adapter("objectives", "isComplete")
	return self.require.becomes(function() return adapter.isComplete(id) == true end, true, timeout, `Objective "{id}" should be complete`)
end

function Context:expectScene(id: string, timeout: number?)
	local adapter = self:adapter("story", "scene")
	return self.require.becomes(function() return adapter.scene() end, id, timeout, `Current scene should be "{id}"`)
end

function Context:hasItem(item: string, which: any): boolean
	local player = self:player(which)
	local adapter = self._shared.registry.adapters.inventory
	if adapter then return self:adapter("inventory", "has").has(player, item) == true end
	local backpack = player:FindFirstChildOfClass("Backpack")
	return (backpack ~= nil and backpack:FindFirstChild(item) ~= nil) or (player.Character ~= nil and player.Character:FindFirstChild(item) ~= nil)
end

function Context:expectItem(item: string, which: any, timeout: number?)
	local player = self:player(which)
	return self.require.becomes(function() return self:hasItem(item, player) end, true, timeout, `{player.Name} should have "{item}"`)
end

-- Checks that a character model is present and usable.
function Context:expectNpc(target: any): Model
	local model = self:get(target)
	local humanoid = model:FindFirstChildWhichIsA("Humanoid") or model:FindFirstChildWhichIsA("AnimationController")
	self.require.notNil(humanoid, `{tostring(target)} should have a Humanoid or AnimationController`)
	if humanoid and humanoid:IsA("Humanoid") then self.require.greaterThan(humanoid.Health, 0, `{tostring(target)} should be alive`) end
	return model :: Model
end

-- Scenarios ---------------------------------------------------------------------
function Context:runSteps(steps: { any })
	local actions = self._shared.registry.actions
	local builtin = self._shared.actions
	for index, step in steps do
		local definition = actions[step.action]
		local run = definition and definition.run or builtin[step.action]
		if not run then misconfigured(`Step {index} uses "{step.action}", which this version cannot run.`) end
		local text = Scenario.describeStep(step, actions)
		self._record.step = index
		self._record.waitingFor = `step {index}, {text}`
		self:log(`Step {index}. {text}`)
		local settings = {}
		for _, param in definition.params or {} do
			settings[param.name] = if step[param.name] ~= nil then step[param.name] else param.default
		end
		run(self, settings)
	end
	self._record.step = nil
	self._record.waitingFor = nil
end

Context.describe = Util.describe
return Context
