-- Runs on each simulated player's client during a 3MD PlayCheck session. It is
-- created by the server runtime and never exists in the saved place.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local StudioTestService = game:GetService("StudioTestService")
local UserInputService = game:GetService("UserInputService")

local container = script.Parent
-- This script can start before its neighbours have replicated.
for _, name in { "Util", "Collector", "Metrics", "Resolve" } do
	container:WaitForChild(name)
end
local Collector = require("./Collector")
local Metrics = require("./Metrics")
local Resolve = require("./Resolve")
local Util = require("./Util")

local call = container:WaitForChild("Call") :: RemoteFunction
local notify = container:WaitForChild("Notify") :: RemoteEvent
local player = Players.LocalPlayer
local options = container:GetAttributes()

local collector = Collector.new("client", nil)
collector.onEntry = function(entry)
	if entry.level == "error" then notify:FireServer("error", entry.message, entry.trace, entry.script) end
end
collector:start(options.CollectWarnings == true)

local metrics = Metrics.new(true)
if options.CollectPerformance then metrics:start() end

local virtual: any = nil
local function input(): any
	if not virtual then
		virtual = UserInputService:CreateVirtualInput()
		virtual.ScreenInsets = Enum.ScreenInsets.None
	end
	return virtual
end

local function find(path: any): Instance
	local instance = Resolve.find(path, player)
	if not instance then error(`"{tostring(path)}" was not found on the client`, 0) end
	return instance :: Instance
end

-- Buttons are addressed inside PlayerGui, with or without the "$gui" prefix.
local function findGui(path: any): Instance?
	if type(path) == "string" and string.sub(path, 1, 1) ~= "$" then
		local separator = if string.find(path, "/", 1, true) then "/" else "."
		return Resolve.find("$gui" .. separator .. path, player)
	end
	return Resolve.find(path, player)
end

local function visible(gui: GuiObject): boolean
	local current: Instance? = gui
	while current and not current:IsA("LayerCollector") do
		if current:IsA("GuiObject") and not current.Visible then return false end
		current = current.Parent
	end
	return current ~= nil and (current :: LayerCollector).Enabled and gui.AbsoluteSize.X > 0 and gui.AbsoluteSize.Y > 0
end

local operations = {}

function operations.ping() return true end

function operations.exists(path) return Resolve.find(path, player) ~= nil end

function operations.read(path, name) return Util.sanitize((find(path) :: any)[name]) end

function operations.attribute(path, name) return find(path):GetAttribute(name) end

function operations.guiVisible(path)
	local gui = findGui(path)
	return gui ~= nil and gui:IsA("GuiObject") and visible(gui)
end

function operations.click(path, timeout)
	local deadline = os.clock() + (timeout or 5)
	local gui: Instance?
	repeat
		gui = findGui(path)
		if gui and gui:IsA("GuiObject") and visible(gui) then break end
		task.wait()
	until os.clock() > deadline
	if not gui then
		error(`The button "{tostring(path)}" was not found in PlayerGui`, 0)
	elseif not gui:IsA("GuiObject") or not visible(gui) then
		error(`"{tostring(path)}" is not visible on screen`, 0)
	end
	local screen = gui:FindFirstAncestorWhichIsA("LayerCollector")
	local offset = Vector2.zero
	if screen and screen:IsA("ScreenGui") then
		-- AbsolutePosition starts below the top bar; the input position starts at the very top.
		offset = GuiService:GetGuiInset()
	end
	local center = gui.AbsolutePosition + gui.AbsoluteSize / 2 + offset
	local device = input()
	device:SendMousePosition(center)
	task.wait()
	device:SendMouseButton(center, Enum.UserInputType.MouseButton1, true)
	task.wait(0.05)
	device:SendMouseButton(center, Enum.UserInputType.MouseButton1, false)
	task.wait()
	return true
end

function operations.key(name, hold)
	local ok, code = pcall(function() return (Enum.KeyCode :: any)[name] end)
	if not ok then error(`"{tostring(name)}" is not a KeyCode name`, 0) end
	local device = input()
	device:SendKey(true, code)
	task.wait(hold or 0.1)
	device:SendKey(false, code)
	task.wait()
	return true
end

function operations.prompt(path)
	local instance = find(path)
	local prompt = if instance:IsA("ProximityPrompt") then instance else instance:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		error(`"{tostring(path)}" has no ProximityPrompt`, 0)
	elseif not (prompt :: ProximityPrompt).Enabled then
		error(`The prompt at "{tostring(path)}" is disabled`, 0)
	end
	local target = prompt :: ProximityPrompt
	target:InputHoldBegin()
	task.wait(target.HoldDuration + 0.05)
	target:InputHoldEnd()
	return true
end

-- Runs a function from a ModuleScript the project replicates to clients.
function operations.run(path, name, ...)
	local module = find(path)
	if not module:IsA("ModuleScript") then error(`"{tostring(path)}" is not a ModuleScript`, 0) end
	local result = (require(module) :: any)[name](...)
	return Util.sanitize(result)
end

function operations.leave()
	task.delay(0.1, function()
		if StudioTestService:CanLeaveTest() then StudioTestService:LeaveTest() end
	end)
	return StudioTestService:CanLeaveTest()
end

function operations.collect()
	metrics:stop()
	return { entries = collector:export(), metrics = metrics:export("client", Util.percentile) }
end

call.OnClientInvoke = function(operation, ...)
	local handler = operations[operation]
	if not handler then return false, `Unknown client operation {tostring(operation)}` end
	local arguments = table.pack(...)
	local result: any
	local ok, err = pcall(function() result = handler(table.unpack(arguments, 1, arguments.n)) end)
	return ok, if ok then result else tostring(err)
end

if not game:IsLoaded() then game.Loaded:Wait() end
notify:FireServer("ready")
