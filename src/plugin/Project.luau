-- Everything 3MD PlayCheck reads from, or adds to, the open place in edit mode.
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local Selection = game:GetService("Selection")
local ServerStorage = game:GetService("ServerStorage")

local Project = {}

Project.TESTS = "PlayCheckTests"
Project.EXTENSIONS = "PlayCheckExtensions"
Project.REPORTS = "PlayCheckReports"
local FOLDERS = { Project.TESTS, Project.EXTENSIONS, Project.REPORTS }

function Project.identify(): { id: string, name: string }
	if game.PlaceId ~= 0 then return { id = `{game.GameId}_{game.PlaceId}`, name = game.Name } end
	return { id = "local_" .. string.gsub(game.Name, "[^%w]", "_"), name = game.Name }
end

-- Only looks in 3MD PlayCheck's own folders and at tagged modules; never at the
-- whole place.
function Project.testModules(): { ModuleScript }
	local found = {}
	for _, name in { Project.TESTS, Project.EXTENSIONS } do
		local folder = ServerStorage:FindFirstChild(name)
		for _, item in if folder then folder:GetDescendants() else {} do
			if item:IsA("ModuleScript") then table.insert(found, item) end
		end
	end
	for _, item in CollectionService:GetTagged("PlayCheckTest") do
		if item:IsA("ModuleScript") and not table.find(found, item) then table.insert(found, item) end
	end
	return found
end

local function source(module: ModuleScript): string
	local ok, text = pcall(ScriptEditorService.GetEditorSource, ScriptEditorService, module)
	return if ok then text else module.Source
end

-- Changes whenever a test file changes, so stale lists are noticed.
function Project.fingerprint(): string
	local parts = {}
	for _, module in Project.testModules() do
		local text = source(module)
		local hash = 5381
		for index = 1, #text do
			hash = (hash * 33 + string.byte(text, index)) % 4294967296
		end
		table.insert(parts, `{module:GetFullName()}:{#text}:{hash}`)
	end
	table.sort(parts)
	return table.concat(parts, "\n")
end

-- Every change to the place is one undo step.
function Project.change<T>(name: string, callback: () -> T): (boolean, T | string)
	local recording = ChangeHistoryService:TryBeginRecording(name)
	local ok, result = pcall(callback)
	if recording then
		ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	end
	return ok, result
end

local function folder(name: string): Instance
	local existing = ServerStorage:FindFirstChild(name)
	if existing then return existing end
	local created = Instance.new("Folder")
	created.Name = name
	created.Parent = ServerStorage
	return created
end

function Project.addModule(folderName: string, name: string, text: string): (boolean, any)
	return Project.change(`3MD PlayCheck: add {name}`, function()
		local parent = folder(folderName)
		local unique, number = name, 1
		while parent:FindFirstChild(unique) do
			number += 1
			unique = `{name}{number}`
		end
		local module = Instance.new("ModuleScript")
		module.Name = unique
		module.Source = text
		module.Parent = parent
		return module
	end)
end

function Project.setSource(module: ModuleScript, text: string): (boolean, any)
	return Project.change(`3MD PlayCheck: update {module.Name}`, function()
		ScriptEditorService:UpdateSourceAsync(module, function() return text end)
		return module
	end)
end

-- What 3MD PlayCheck has added to this place, for the Settings page.
function Project.installed(): { Instance }
	local list = {}
	for _, name in FOLDERS do
		local item = ServerStorage:FindFirstChild(name)
		if item then table.insert(list, item) end
	end
	return list
end

function Project.removeAll(): (boolean, any)
	return Project.change("3MD PlayCheck: remove from place", function()
		local count = 0
		for _, item in Project.installed() do
			item.Parent = nil -- not Destroy, so Undo can bring it back
			count += 1
		end
		return count
	end)
end

local function find(path: string): Instance?
	local current: Instance? = game
	for _, name in string.split(path, ".") do
		current = current and (current :: Instance):FindFirstChild(name)
	end
	return current
end

-- Opens "Path.To.Script:12" in the script editor. Returns false if it is gone.
function Project.openSource(plugin: Plugin, reference: string): boolean
	local path, line = string.match(reference, "^(.-):(%d+)")
	local item = find(path or reference)
	if not item or not item:IsA("LuaSourceContainer") then return false end
	-- OpenScript is the only call that also accepts a line number.
	local ok = pcall(function() plugin:OpenScript(item, tonumber(line) or 1) end)
	if not ok then ok = pcall(ScriptEditorService.OpenScriptDocumentAsync, ScriptEditorService, item) end
	return ok
end

function Project.select(path: string): boolean
	local item = find((string.gsub(path, "@.*$", "")))
	if not item then return false end
	Selection:Set({ item })
	return true
end

return Project
