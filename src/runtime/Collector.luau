-- Collects script errors and warnings from one data model (server or client).
local LogService = game:GetService("LogService")
local ScriptContext = game:GetService("ScriptContext")

local Collector = {}
Collector.__index = Collector

local LIMIT = 300

function Collector.new(context: string, onEntry: ((any) -> ())?)
	local self = setmetatable({
		context = context,
		entries = {},
		byKey = {},
		dropped = 0,
		sequence = 0,
		started = os.clock(),
		connections = {},
		onEntry = onEntry,
	}, Collector)
	return self
end

-- `ours` marks messages 3MD PlayCheck itself printed.
local function ours(text: string): boolean return string.find(text, "PlayCheckRuntime", 1, true) ~= nil or string.sub(text, 1, 15) == "[3MD PlayCheck]" end

function Collector:add(level: string, message: string, trace: string?, script: string?, context: string?)
	if ours(message) or (trace and trace ~= "" and ours(trace) and not string.find(trace, "\n", 1, true)) then return end
	self.sequence += 1
	local where = context or self.context
	local key = `{where}|{level}|{message}`
	local entry = self.byKey[key]
	if entry then
		entry.count += 1
		entry.last = self.sequence
		if not entry.trace and trace then
			entry.trace, entry.script = trace, script
		end
		return
	end
	if #self.entries >= LIMIT then
		self.dropped += 1
		return
	end
	entry = {
		level = level,
		message = string.sub(message, 1, 2000),
		trace = if trace and trace ~= "" then string.sub(trace, 1, 4000) else nil,
		script = script,
		context = where,
		count = 1,
		last = self.sequence,
		elapsed = os.clock() - self.started,
	}
	self.byKey[key] = entry
	table.insert(self.entries, entry)
	if self.onEntry then self.onEntry(entry) end
end

function Collector:start(collectWarnings: boolean)
	-- Messages logged before 3MD PlayCheck arrived, for example by start-up scripts.
	for _, item in LogService:GetLogHistory() do
		if item.messageType == Enum.MessageType.MessageError then
			self:add("error", item.message)
		elseif item.messageType == Enum.MessageType.MessageWarning and collectWarnings then
			self:add("warning", item.message)
		end
	end
	table.insert(
		self.connections,
		ScriptContext.Error:Connect(function(message, trace, source)
			local name = nil
			if source then
				local ok, full = pcall(source.GetFullName, source)
				name = if ok then full else nil
			end
			self:add("error", message, trace, name)
		end)
	)
	if collectWarnings then
		table.insert(
			self.connections,
			LogService.MessageOut:Connect(function(message, kind)
				if kind == Enum.MessageType.MessageWarning then self:add("warning", message) end
			end)
		)
	end
end

function Collector:mark(): number return self.sequence end

function Collector:errorsSince(mark: number): { any }
	local found = {}
	for _, entry in self.entries do
		if entry.level == "error" and entry.last > mark then
			table.insert(found, {
				message = entry.message,
				trace = entry.trace,
				script = entry.script,
				context = entry.context,
				elapsed = entry.elapsed,
			})
		end
	end
	return found
end

function Collector:export(): { any }
	local list = {}
	for _, entry in self.entries do
		table.insert(list, {
			level = entry.level,
			message = entry.message,
			trace = entry.trace,
			script = entry.script,
			context = entry.context,
			count = entry.count,
			elapsed = entry.elapsed,
		})
	end
	return list
end

function Collector:stop()
	for _, connection in self.connections do
		connection:Disconnect()
	end
	table.clear(self.connections)
end

return Collector
