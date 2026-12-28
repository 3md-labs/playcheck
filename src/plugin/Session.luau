-- Launches Studio test sessions and puts the 3MD PlayCheck runtime inside them.
-- In Run and Play sessions the copy of the plugin inside the session adds the
-- runtime, so the open place is never edited. Multiplayer sessions run in
-- separate Studio processes, so the runtime is added to the open place for the
-- few seconds the launch takes and then removed.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StudioTestService = game:GetService("StudioTestService")

local Session = {}

Session.RUNTIME_NAME = "PlayCheckRuntime"
Session.PERMISSION =
	"3MD PlayCheck needs permission to manage scripts. Choose Allow in Studio's window, then try again. If no window opened, allow it in Plugins > Manage Plugins."
local TEMPORARY_TAG = "PlayCheckTemporary"

local function asScript(module: ModuleScript, name: string, context: Enum.RunContext): Script
	local result = Instance.new("Script")
	result.Name = name
	result.RunContext = context
	result.Enabled = false
	result.Source = module.Source
	return result
end

-- `root` holds this plugin's source folders. `addons` are extra runtime folders.
function Session.buildRuntime(root: Instance, addons: { Instance }?): Folder
	local source = root:FindFirstChild("runtime") :: Instance
	local folder = Instance.new("Folder")
	folder.Name = Session.RUNTIME_NAME
	root:FindFirstChild("core"):Clone().Parent = folder
	local runtime = Instance.new("Folder")
	runtime.Name = "runtime"
	runtime.Parent = folder
	for _, item in source:GetChildren() do
		if item.Name ~= "Bootstrap" and item.Name ~= "Agent" then item:Clone().Parent = runtime end
	end
	local client = Instance.new("Folder")
	client.Name = "PlayCheckClient"
	client.Parent = folder
	asScript(source:FindFirstChild("Agent") :: ModuleScript, "Agent", Enum.RunContext.Client).Parent = client
	for _, name in { "Collector", "Metrics", "Resolve" } do
		source:FindFirstChild(name):Clone().Parent = client
	end
	root:FindFirstChild("core"):FindFirstChild("Util"):Clone().Parent = client
	for _, addon in addons or {} do
		addon:Clone().Parent = folder
	end
	local bootstrap = asScript(source:FindFirstChild("Bootstrap") :: ModuleScript, "Bootstrap", Enum.RunContext.Legacy)
	bootstrap.Parent = folder
	return folder
end

function Session.start(folder: Folder)
	(folder:FindFirstChild("Bootstrap") :: Script).Enabled = true
	folder.Parent = ServerScriptService
end

-- The arguments of the 3MD PlayCheck session this code is running in, if any.
function Session.current(): any
	if not RunService:IsRunning() or not RunService:IsServer() then return nil end
	local ok, args = pcall(StudioTestService.GetTestArgs, StudioTestService)
	return if ok and type(args) == "table" and args.playcheck == 1 then args else nil
end

function Session.inject(root: Instance, addons: { Instance }?): Folder
	local existing = ServerScriptService:FindFirstChild(Session.RUNTIME_NAME)
	if existing then return existing :: Folder end
	local folder = Session.buildRuntime(root, addons)
	Session.start(folder)
	return folder
end

-- A plugin from the Creator Store may add scripts only after the user agrees.
-- Studio refuses the first attempt while it asks, so this tries it with an empty
-- script in the open place, before a session starts, and removes it at once.
local allowed = false
function Session.mayAddScripts(): (boolean, string?)
	if allowed then return true, nil end
	local probe = Instance.new("Script")
	probe.Name = "PlayCheckPermission"
	probe.Enabled = false
	allowed = pcall(function() probe.Parent = ServerStorage end)
	pcall(probe.Destroy, probe)
	if allowed then return true, nil end
	return false, Session.PERMISSION
end

-- Ends a session whose tests could not start, so that it does not stay open.
function Session.fail(args: any, message: string)
	local result = { playcheck = 1, sessionId = args.sessionId, tests = {}, infrastructure = { { message = message } } }
	pcall(StudioTestService.EndTest, StudioTestService, result)
end

-- Removes anything a crashed multiplayer launch might have left behind.
function Session.cleanUp(): number
	local count = 0
	for _, item in CollectionService:GetTagged(TEMPORARY_TAG) do
		item:Destroy()
		count += 1
	end
	return count
end

function Session.available(): (boolean, string?)
	if RunService:IsRunning() then return false, "Stop the current playtest first." end
	local ok, active = pcall(function() return StudioTestService.EditModeActive end)
	if ok and not active then return false, "Stop the current playtest first." end
	return true, nil
end

-- Starts a session and waits for it. Returns (result, problem). Both are nil
-- when the session was stopped by hand.
function Session.launch(root: Instance, args: any, addons: { Instance }?): (any, string?)
	local ready, reason = Session.available()
	if not ready then return nil, reason end
	local temporary: Folder? = nil
	local function remove()
		if temporary then
			temporary:Destroy()
			temporary = nil
		end
	end
	local ok, result = pcall(function()
		if args.mode == "server" then
			return StudioTestService:ExecuteRunModeAsync(args)
		elseif args.mode == "play" then
			return StudioTestService:ExecutePlayModeAsync(args)
		end
		Session.cleanUp()
		temporary = Session.buildRuntime(root, addons)
		CollectionService:AddTag(temporary, TEMPORARY_TAG)
		Session.start(temporary :: Folder)
		task.delay(4, remove)
		return StudioTestService:ExecuteMultiplayerTestAsync(args.players, args)
	end)
	remove()
	if not ok then
		return nil, `Studio could not start the session: {tostring(result)}`
	elseif result == nil then
		return nil, nil
	elseif type(result) ~= "table" or result.playcheck ~= 1 or result.sessionId ~= args.sessionId then
		return nil, "The session was ended by something other than 3MD PlayCheck, so its results are unknown."
	end
	return result, nil
end

return Session
