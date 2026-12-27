-- Samples documented Stats values. Every number carries its source and basis:
--   measured: read from the engine or timed directly
--   derived: calculated from measured values
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local Metrics = {}
Metrics.__index = Metrics

local MAX_SAMPLES = 6000

function Metrics.new(isClient: boolean)
	return setmetatable({ isClient = isClient, frames = {}, slow = {}, connections = {}, memoryPeak = 0, sampled = 0 }, Metrics)
end

local function read(name: string): number?
	local ok, value = pcall(function() return (Stats :: any)[name] end)
	return if ok and type(value) == "number" then value else nil
end

local SLOW = { "InstanceCount", "PhysicsStepTimeMs", "DataSendKbps", "DataReceiveKbps", "SceneDrawcallCount", "SceneTriangleCount" }

function Metrics:start()
	local signal = if self.isClient then RunService.RenderStepped else RunService.Heartbeat
	local settle = 30 -- ignore the first frames while Studio is still loading
	table.insert(
		self.connections,
		signal:Connect(function(delta)
			if settle > 0 then
				settle -= 1
				return
			end
			if #self.frames < MAX_SAMPLES then table.insert(self.frames, delta) end
			self.sampled += delta
			if self.sampled >= 0.5 then
				self.sampled = 0
				self:_sample()
			end
		end)
	)
	self:_sample()
end

function Metrics:_sample()
	local ok, memory = pcall(Stats.GetTotalMemoryUsageMb, Stats)
	if ok then self.memoryPeak = math.max(self.memoryPeak, memory) end
	for _, name in SLOW do
		local value = read(name)
		if value then
			local entry = self.slow[name] or { sum = 0, count = 0, peak = 0 }
			entry.sum += value
			entry.count += 1
			entry.peak = math.max(entry.peak, value)
			self.slow[name] = entry
		end
	end
end

function Metrics:stop()
	for _, connection in self.connections do
		connection:Disconnect()
	end
	table.clear(self.connections)
end

function Metrics:export(context: string, percentile: ({ number }, number) -> number): { any }
	local list = {}
	local function add(id, label, value, unit, source, basis)
		table.insert(list, {
			id = id,
			label = label,
			value = if unit == "" then math.round(value) else math.round(value * 100) / 100,
			unit = unit,
			source = source,
			basis = basis,
			context = context,
		})
	end
	local frames = self.frames
	if #frames >= 30 then
		local sum = 0
		for _, delta in frames do
			sum += delta
		end
		if self.isClient then
			add("clientFps", "Average frames per second", #frames / sum, "fps", "RunService.RenderStepped", "derived")
			add("frameMsP95", "Frame time, 95th percentile", percentile(frames, 0.95) * 1000, "ms", "RunService.RenderStepped", "measured")
		else
			add("serverHeartbeatMsP95", "Server step interval, 95th percentile", percentile(frames, 0.95) * 1000, "ms", "RunService.Heartbeat", "measured")
		end
	end
	if self.memoryPeak > 0 then
		add(if self.isClient then "clientMemoryMb" else "serverMemoryMb", "Peak memory", self.memoryPeak, "MB", "Stats:GetTotalMemoryUsageMb", "measured")
	end
	local function average(name, id, label, unit)
		local entry = self.slow[name]
		if entry then add(id, label, entry.sum / entry.count, unit, `Stats.{name}`, "measured") end
	end
	average("InstanceCount", "instances", "Instances", "")
	average("PhysicsStepTimeMs", "physicsMs", "Physics step", "ms")
	if self.isClient then
		average("DataReceiveKbps", "receiveKbps", "Data received", "KB/s")
		-- A client window in the background hardly draws, so its numbers would mislead.
		if #frames >= 30 then
			average("SceneDrawcallCount", "drawCalls", "Draw calls", "")
			average("SceneTriangleCount", "triangles", "Triangles drawn", "")
		end
	else
		average("DataSendKbps", "sendKbps", "Data sent", "KB/s")
	end
	return list
end

return Metrics
