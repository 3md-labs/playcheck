-- Wires the plugin together. The Pro edition calls start with extra features.
local RunService = game:GetService("RunService")

local Config = require("../core/Config")
local Engine = require("./Engine")
local Project = require("./Project")
local Running = require("../ui/Running")
local Session = require("./Session")
local Shell = require("../ui/Shell")
local Status = require("../core/Status")
local Store = require("./Store")
local Templates = require("./Templates")

local App = {}

App.pages = {
	require("../ui/pages/Dashboard"),
	require("../ui/pages/Tests"),
	require("../ui/pages/Create"),
	require("../ui/pages/Results"),
	require("../ui/pages/Performance"),
	require("../ui/pages/History"),
	require("../ui/pages/Extensions"),
	require("../ui/pages/Settings"),
	require("../ui/pages/Pro"),
}

local function when(iso: string?): string
	local ok, moment = pcall(DateTime.fromIsoDate, iso)
	return if ok and moment then moment:FormatLocalTime("D MMM, HH:mm", "en-us") else "Unknown time"
end

local function thousands(value: number): string
	local whole, rest = string.match(tostring(value), "^(%-?%d+)(.*)$")
	if not whole then return tostring(value) end
	return (string.gsub(string.reverse((string.gsub(string.reverse(whole), "(%d%d%d)", "%1,"))), "^,", "")) .. rest
end

local function window(plugin: Plugin, features: any, open: boolean): any
	local id = features.id or "PlayCheck"
	local widget = plugin:CreateDockWidgetPluginGuiAsync(id, DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Float, open, open, 860, 640, 320, 300)) :: any
	widget.Name = id
	widget.Title = features.name or "3MD PlayCheck"
	widget.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	if open then widget.Enabled = true end
	return widget
end

-- features: { id?, name?, addons?, pages?(App) -> pages, ready?(context) }
function App.start(plugin: Plugin, root: Instance, features: any)
	local addons = features.addons or {}
	-- Joins the 3MD PlayCheck session this copy of the plugin is running in, if any.
	local function join(existing: any)
		local session = Session.current()
		-- When two editions are installed, only the one that started the session joins it.
		if session and (session.edition or "PlayCheck") == (features.id or "PlayCheck") then
			local ok, runtime = pcall(Session.inject, root, addons)
			if not ok then
				Session.fail(session, `The tests could not be added to the session: {tostring(runtime)}. {Session.PERMISSION}`)
				return
			end
			if existing then existing.Enabled = true end
			Running.show(existing or window(plugin, features, true), runtime, session)
		elseif existing then
			existing:Destroy()
		end
	end
	if RunService:IsRunning() then
		join(nil)
		return
	end

	local store = Store.new(plugin, Project.identify())
	local engine = Engine.new(root, store, addons)
	engine.edition = features.id or "PlayCheck"
	local context: any =
		{ plugin = plugin, store = store, engine = engine, ui = {}, name = features.name or "3MD PlayCheck", when = when, number = thousands, wide = true }

	function context.go(page: string)
		store.page = page
		context.ui.exporting = nil
		store:changed()
	end
	function context.run(ids: any) task.spawn(engine.run, engine, ids) end
	function context.scan() task.spawn(engine.scan, engine) end
	function context.runFailed(report: any)
		local ids = {}
		for _, test in report.tests do
			if Status.isBad(test.status) then ids[test.id] = true end
		end
		context.run(ids)
	end
	function context.openSource(reference: string)
		if not Project.openSource(plugin, reference) then store:notify(`Could not open {reference}. It may have been moved or renamed.`, "warn") end
	end
	function context.openInstance(module: any)
		pcall(function() game:GetService("ScriptEditorService"):OpenScriptDocumentAsync(module) end)
	end
	function context.importReport()
		task.spawn(function()
			local ok, file = pcall(function() return game:GetService("StudioService"):PromptImportFileAsync({ "json" }) end)
			if not ok then
				store:notify(`Studio could not open the file: {tostring(file)}`, "bad")
			elseif file then
				local problem = store:importReport(file:GetBinaryContents())
				store:notify(problem or "The report was added to your history.", if problem then "bad" else "good")
			end
		end)
	end
	function context.select(path: string)
		if not Project.select(path) then store:notify(`{path} is not in the open place. It may only exist while the game runs.`, "warn") end
	end
	function context.addTemplate(id: string)
		local allowed, reason = Session.mayAddScripts()
		if not allowed then
			store:notify(reason, "warn")
			return
		end
		for _, template in Templates.list do
			if template.id == id then
				local ok, result = Project.addModule(template.folder, template.file, template.source)
				if ok then
					context.openInstance(result)
					store:notify(`Added {result:GetFullName()}. Edit it to fit your game, then run your tests.`, "good")
				else
					store:notify(`Studio did not allow the file to be added: {result}`, "bad")
				end
			end
		end
	end

	App.store, App.engine, App.context = store, engine, context
	local widget = window(plugin, features, false)
	local toolbar = plugin:CreateToolbar(features.name or "3MD PlayCheck")
	local button = toolbar:CreateButton(features.id or "PlayCheck", "Run automated tests for this game", Config.ICON, features.name or "3MD PlayCheck")
	button.ClickableWhenViewportHidden = true
	button:SetActive(widget.Enabled)
	button.Click:Connect(function() widget.Enabled = not widget.Enabled end)
	widget:GetPropertyChangedSignal("Enabled"):Connect(function() button:SetActive(widget.Enabled) end)
	local run = plugin:CreatePluginAction(
		`{features.id or "PlayCheck"}_RunAll`,
		`{features.name or "3MD PlayCheck"}: run all tests`,
		"Runs every 3MD PlayCheck test in this place",
		"",
		true
	)
	run.Triggered:Connect(function()
		widget.Enabled = true
		context.run(nil)
	end)
	local shell = Shell.new(widget, context, if features.pages then features.pages(App) else App.pages)
	App.widget, App.shell = widget, shell
	if features.ready then features.ready(context) end
	local unloaded = false
	-- Studio sometimes loads plugins into a session a moment before it counts as
	-- running. This copy then looks like the editor's, so it keeps watching and
	-- joins late. In the editor itself the wait never ends, and costs nothing.
	task.spawn(function()
		local started = os.clock()
		local cleaned = false
		while not unloaded do
			if RunService:IsRunning() then
				shell:destroy()
				join(widget)
				return
			end
			-- Not at once: a session that is still starting needs its runtime.
			if not cleaned and os.clock() - started > 10 and not engine.busy then
				cleaned = true
				Session.cleanUp()
			end
			task.wait(0.2)
		end
	end)
	plugin.Unloading:Connect(function()
		unloaded = true
		shell:destroy()
		Session.cleanUp()
	end)
end

return App
