-- Plugin state, settings and saved history. Everything stays on this computer,
-- in Studio's own plugin settings.
local EncodingService = game:GetService("EncodingService")

local Config = require("../core/Config")
local Json = require("../core/Json")
local Report = require("../core/Report")
local Util = require("../core/Util")

local Store = {}
Store.__index = Store

function Store.new(storage: any, project: { id: string, name: string })
	local self = setmetatable({
		storage = storage,
		project = project,
		listeners = {},
		pending = false,
		catalog = nil,
		stale = false,
		running = nil,
		notice = nil,
		reports = {},
		viewing = nil,
		selected = {},
		page = "Dashboard",
	}, Store)
	self.config, self.configProblems = Config.resolve(self:_read("config"))
	self.catalog = self:_read("catalog")
	for _, report in self:_read("history") or {} do
		if Report.validate(report) == nil then table.insert(self.reports, report) end
	end
	self.viewing = self.reports[1]
	self.welcomed = storage:GetSetting("PlayCheck_welcomed") == true
	return self
end

function Store:_key(name: string): string return `PlayCheck_{name}_{self.project.id}` end

-- Studio drops settings whose key contains a dot, and is known to mishandle
-- values with quotes, backslashes or line
-- breaks. Hence the plain keys and the compressed Base64.
local function pack(value: any): string
	local compressed = EncodingService:CompressBuffer(buffer.fromstring(Json.encode(value)), Enum.CompressionAlgorithm.Zstd, 3)
	return buffer.tostring(EncodingService:Base64Encode(compressed))
end

local function unpack(text: string): any
	local compressed = EncodingService:Base64Decode(buffer.fromstring(text))
	return Json.decode(buffer.tostring(EncodingService:DecompressBuffer(compressed, Enum.CompressionAlgorithm.Zstd)))
end

function Store:_read(name: string): any
	local ok, value = pcall(function()
		local text = self.storage:GetSetting(self:_key(name))
		return if type(text) == "string" then unpack(text) else nil
	end)
	return if ok and type(value) == "table" then value else nil
end

function Store:_write(name: string, value: any)
	local ok, problem = pcall(function()
		local text = pack(value)
		self.storage:SetSetting(self:_key(name), text)
		if self.storage:GetSetting(self:_key(name)) ~= text then error("Studio did not keep the saved value", 0) end
	end)
	if not ok then self:notify(`Could not save {name}: {problem}`, "bad") end
end

function Store:onChange(callback: () -> ()): () -> ()
	self.listeners[callback] = true
	return function() self.listeners[callback] = nil end
end

-- Several changes in one step cause a single redraw.
function Store:changed()
	if self.pending then return end
	self.pending = true
	task.defer(function()
		self.pending = false
		for callback in table.clone(self.listeners) do
			callback()
		end
	end)
end

function Store:notify(text: string?, tone: string?)
	self.notice = if text then { text = text, tone = tone or "info" } else nil
	self:changed()
end

function Store:setConfig(changes: { [string]: any })
	local merged = Util.copy(self.config)
	for key, value in changes do
		merged[key] = value
	end
	local config, problems = Config.resolve(merged)
	if #problems > 0 then
		-- Keep what was there; a typing mistake should not reset a setting.
		self:notify((string.gsub(problems[1], "; the default was used", "; it was not changed")), "bad")
		return
	end
	self.config = config
	self:_write("config", config)
	self:trim()
	self:changed()
end

function Store:setCatalog(catalog: any)
	self.catalog = catalog
	self.stale = false
	local present = {}
	for _, test in catalog.tests do
		present[test.id] = true
	end
	for id in self.selected do
		if not present[id] then self.selected[id] = nil end
	end
	self:_write("catalog", catalog)
	self:changed()
end

function Store:trim()
	while #self.reports > self.config.historyLimit do
		table.remove(self.reports)
	end
	self:_write("history", self.reports)
end

function Store:addReport(report: any)
	table.insert(self.reports, 1, Report.compact(report))
	self.viewing = report -- the full version, until Studio closes
	self:trim()
	self:changed()
end

-- Adds a report exported from another computer or edition. Returns a problem or nil.
function Store:importReport(text: string): string?
	local ok, report = pcall(Json.decode, text)
	if not ok then return "This file is not valid JSON." end
	local problem = Report.validate(report)
	if problem then return problem end
	Report.normalize(report)
	for _, existing in self.reports do
		if existing.runId == report.runId then return "This run is already in your history." end
	end
	table.insert(self.reports, Report.compact(report))
	table.sort(self.reports, function(a, b) return tostring(a.startedAt) > tostring(b.startedAt) end)
	self:trim()
	self:changed()
	return nil
end

function Store:removeReport(runId: string)
	for index, report in self.reports do
		if report.runId == runId then
			table.remove(self.reports, index)
			break
		end
	end
	if self.viewing and self.viewing.runId == runId then self.viewing = self.reports[1] end
	self:trim()
	self:changed()
end

function Store:labelReport(runId: string, label: string)
	for _, report in self.reports do
		if report.runId == runId then report.label = label end
	end
	if self.viewing and self.viewing.runId == runId then self.viewing.label = label end
	self:_write("history", self.reports)
	self:changed()
end

-- The run before the given one, skipping runs that produced nothing.
function Store:previousOf(runId: string): any
	local found = false
	for _, report in self.reports do
		if found and report.summary.passed + report.summary.failed + report.summary.errored + report.summary.timedOut > 0 then return report end
		found = found or report.runId == runId
	end
	return nil
end

-- The latest known result for each test, across saved runs.
function Store:latestResults(): { [string]: any }
	local latest = {}
	for _, report in self.reports do
		for _, test in report.tests do
			latest[test.id] = latest[test.id] or test
		end
	end
	return latest
end

function Store:setWelcomed()
	self.welcomed = true
	pcall(self.storage.SetSetting, self.storage, "PlayCheck_welcomed", true)
	self:changed()
end

return Store
