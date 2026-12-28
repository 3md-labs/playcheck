-- Runs one 3MD PlayCheck session on the server and returns its results.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local Actions = require("./Actions")
local ClientBridge = require("./ClientBridge")
local Collector = require("./Collector")
local Context = require("./Context")
local Metrics = require("./Metrics")
local MockStore = require("./MockStore")
local Registry = require("../core/Registry")
local Runner = require("../core/Runner")
local Util = require("../core/Util")

local Server = {}

Server.TESTS_FOLDER = "PlayCheckTests"
Server.EXTENSIONS_FOLDER = "PlayCheckExtensions"
Server.TEST_TAG = "PlayCheckTest"
local REQUIRE_LIMIT = 10

local finished: { any } = {}
local infrastructure: { any } = {}
local session: any = nil
local playerNames: { [string]: string } = {}
local active: any = nil -- the collected state used by partial()

local function problem(message: string) table.insert(infrastructure, { message = message }) end

-- Modules inside a "Support" folder, or whose name starts with "_", are helpers.
local function isTestModule(module: Instance, root: Instance): boolean
	local current: Instance? = module
	while current and current ~= root do
		if string.sub(current.Name, 1, 1) == "_" or current.Name == "Support" or (current ~= module and current:IsA("ModuleScript")) then return false end
		current = current.Parent
	end
	return true
end

function Server.findModules(): ({ ModuleScript }, { ModuleScript })
	local tests, extensions, seen = {}, {}, {}
	local root = ServerStorage:FindFirstChild(Server.TESTS_FOLDER)
	if root then
		for _, item in root:GetDescendants() do
			if item:IsA("ModuleScript") and isTestModule(item, root) then
				seen[item] = true
				table.insert(tests, item)
			end
		end
	end
	for _, item in CollectionService:GetTagged(Server.TEST_TAG) do
		if item:IsA("ModuleScript") and not seen[item] then table.insert(tests, item) end
	end
	local folder = ServerStorage:FindFirstChild(Server.EXTENSIONS_FOLDER)
	for _, item in if folder then folder:GetChildren() else {} do
		if item:IsA("ModuleScript") then table.insert(extensions, item) end
	end
	local function byName(a: Instance, b: Instance) return a:GetFullName() < b:GetFullName() end
	table.sort(tests, byName)
	table.sort(extensions, byName)
	return tests, extensions
end

local function load(module: ModuleScript, use: (any) -> (), registry: any, collector: any?)
	registry.file = module:GetFullName()
	local done, ok, value = false, false, nil :: any
	local mark = if collector then collector:mark() else nil
	local thread = task.defer(function()
		ok, value = pcall(require, module)
		done = true
	end)
	local deadline = os.clock() + REQUIRE_LIMIT
	while not done and os.clock() < deadline do
		task.wait()
	end
	if not done then
		pcall(task.cancel, thread)
		registry:problem(`The file did not finish loading within {REQUIRE_LIMIT} s.`)
	elseif not ok then
		-- require only says that something failed; the reason is in the log.
		task.wait()
		local reasons = {}
		for _, entry in if collector then collector:errorsSince(mark) else {} do
			table.insert(reasons, entry.message)
		end
		registry:problem(
			`The file could not be loaded: {if #reasons > 0
				then table.concat(reasons, "; ")
				else "usually a syntax mistake. Open it to see the line Studio underlines, or look in Output"}`
		)
	else
		use(value)
	end
end

function Server.buildRegistry(collector: any?): any
	local registry = Registry.new()
	registry:api().mockStore = MockStore.new
	local tests, extensions = Server.findModules()
	for _, module in extensions do
		load(module, function(value) registry:loadExtension(value) end, registry, collector)
	end
	for _, module in tests do
		load(module, function(value) registry:loadModule(module:GetFullName(), value) end, registry, collector)
	end
	return registry
end

-- Applies limits and marks what went over them.
local function judge(metrics: { any }, thresholds: any, name: string): { any }
	local limits = {
		clientFps = { "minClientFps", false },
		frameMsP95 = { "maxFrameMsP95", true },
		clientMemoryMb = { "maxClientMemoryMb", true },
		serverHeartbeatMsP95 = { "maxServerHeartbeatMsP95", true },
		loadSeconds = { "maxLoadSeconds", true },
	} :: { [string]: any }
	for _, metric in metrics do
		metric.session = name
		local rule = limits[metric.id]
		local limit = rule and thresholds[rule[1]]
		if limit then
			metric.limit = limit
			metric.exceeded = if rule[2] then metric.value > limit else metric.value < limit
		end
	end
	return metrics
end

local function package(performance: { any }?): any
	local registry = active and active.registry
	return Util.anonymize({
		playcheck = 1,
		sessionId = session.sessionId,
		tests = finished,
		infrastructure = infrastructure,
		runtimeErrors = if active then active.collector:export() else {},
		performance = performance or {},
		problems = if registry then registry.problems else {},
	}, playerNames)
end

-- Whatever is known so far; used when the watchdog has to end the session.
function Server.partial(): any
	local result = package()
	local done = {}
	for _, test in finished do
		done[test.id] = true
	end
	for _, id in session.tests or {} do
		if not done[id] then
			local test = active and active.registry and active.registry.byId[id]
			table.insert(result.tests, {
				id = id,
				suite = if test then test.suite else "?",
				name = if test then test.name else id,
				tags = if test then test.tags else {},
				mode = session.mode,
				players = session.players,
				status = "canceled",
				duration = 0,
				attempts = 0,
				flaky = false,
				assertions = 0,
				failures = {},
				logs = {},
				runtimeErrors = {},
			})
		end
	end
	return result
end

function Server.run(args: any, folder: Folder): any
	session = args
	local config = args.config
	local collector = Collector.new("server")
	collector:start(config.collectWarnings)
	active = { collector = collector }

	local function progress(data: any) folder:SetAttribute("Progress", HttpService:JSONEncode(data)) end

	if args.kind == "discover" then
		local registry = Server.buildRegistry(collector)
		collector:stop()
		local description = Util.sanitize(registry:describe(), -6)
		description.playcheck = 1
		description.sessionId = args.sessionId
		return description
	end

	progress({ phase = "starting", done = 0, total = #args.tests })
	local metrics = Metrics.new(false)
	if config.collectPerformance then metrics:start() end

	-- Everyone who was here, including players who leave before the end.
	local function remember(player: Player)
		local index = 1
		for _ in playerNames do
			index += 1
		end
		if not playerNames[player.Name] then playerNames[player.Name] = `Player{index}` end
	end
	for _, player in Players:GetPlayers() do
		remember(player)
	end
	Players.PlayerAdded:Connect(remember)

	-- Clients -----------------------------------------------------------------
	local clientFolder = folder:FindFirstChild("PlayCheckClient") :: Folder
	local bridge = ClientBridge.new(clientFolder, collector, config)
	if args.players > 0 then
		local limit = 30 + 10 * args.players
		local allReady, count = bridge:waitReady(args.players, limit)
		if not allReady then
			problem(`Only {count} of {args.players} players were ready within {limit} s.`)
			local result = Server.partial()
			result.performance = {}
			return result
		end
	end

	-- Tests -------------------------------------------------------------------
	local registry = Server.buildRegistry(collector)
	active.registry = registry
	local tests = {}
	for _, id in args.tests do
		local test = registry.byId[id]
		if test then
			table.insert(tests, test)
		else
			problem(`The test "{id}" was not found. It may have been renamed; scan for tests again.`)
		end
	end
	local shared = { registry = registry, collector = collector, bridge = bridge, config = config, actions = Actions }
	local runner = Runner.new({
		-- Studio stops a runaway script by killing its whole call stack. Deferring
		-- gives each test a stack of its own, so the runner survives.
		scheduler = { clock = os.clock, wait = task.wait, spawn = task.defer, cancel = task.cancel },
		config = config,
		errorMark = function() return collector:mark() end,
		errorsSince = function(mark)
			task.wait() -- errors from other scripts arrive one resumption later
			return collector:errorsSince(mark)
		end,
		makeContext = function(test, record) return Context.new(test, record, shared) end,
		onEvent = function(name, data)
			if name == "testStarted" then
				progress({ phase = "running", current = data.id, done = #finished, total = data.total, failed = active.failed or 0 })
			elseif name == "testFinished" then
				local result = Util.sanitize(data.result, -2)
				result.duration = math.round(result.duration * 1000) / 1000
				table.insert(finished, result)
				if result.status == "failed" or result.status == "errored" or result.status == "timedOut" then active.failed = (active.failed or 0) + 1 end
				progress({ phase = "running", current = data.result.id, done = #finished, total = data.total, failed = active.failed or 0 })
			elseif name == "suiteProblem" then
				problem(`{data.suite}: {data.message}`)
			end
		end,
	})
	local function checkCancel()
		if folder:GetAttribute("Cancel") then runner.canceled = true end
	end
	folder:GetAttributeChangedSignal("Cancel"):Connect(checkCancel)
	checkCancel()
	runner:run(tests, registry.suites)

	-- Wrap up -------------------------------------------------------------------
	progress({ phase = "finishing", done = #finished, total = #args.tests })
	metrics:stop()
	local label = if args.mode == "multiplayer" then `multiplayer ({args.players})` else args.mode
	local performance = {}
	if config.collectPerformance then performance = metrics:export("server", Util.percentile) end
	for _, player in Players:GetPlayers() do
		local ok, data = bridge:invoke(player, 15, "collect")
		if ok and type(data) == "table" then
			for _, entry in data.entries do
				-- Client errors already arrived live; only warnings are added here.
				if entry.level == "warning" then
					for _ = 1, math.min(entry.count, 1000) do
						collector:add("warning", entry.message, entry.trace, entry.script, `client {player.Name}`)
					end
				end
			end
			if config.collectPerformance then
				for _, metric in data.metrics do
					metric.context = `client {player.Name}`
					table.insert(performance, metric)
				end
			end
		else
			problem(`Could not collect data from {player.Name}: {tostring(data)}`)
		end
		if config.collectPerformance and bridge.load[player.Name] then
			table.insert(performance, {
				id = "loadSeconds",
				label = "Time until the client was ready",
				value = math.round(bridge.load[player.Name] * 100) / 100,
				unit = "s",
				source = "Server clock, from joining to 3MD PlayCheck's client script starting",
				basis = "measured",
				context = `client {player.Name}`,
			})
		end
	end
	collector:stop()
	local result = package(judge(performance, config.thresholds, label))
	result.canceled = runner.canceled
	result.description = Util.sanitize(registry:describe(), -6)
	return result
end

return Server
