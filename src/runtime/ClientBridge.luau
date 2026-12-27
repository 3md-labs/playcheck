-- Server side of the link to each simulated client. InvokeClient never returns
-- if the client leaves, so every call here has its own time limit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClientBridge = {}
ClientBridge.__index = ClientBridge

function ClientBridge.new(folder: Folder, collector: any, config: any)
	local call = Instance.new("RemoteFunction")
	call.Name = "Call"
	call.Parent = folder
	local notify = Instance.new("RemoteEvent")
	notify.Name = "Notify"
	notify.Parent = folder
	folder:SetAttribute("CollectWarnings", config.collectWarnings)
	folder:SetAttribute("CollectPerformance", config.collectPerformance)

	local self = setmetatable({ call = call, ready = {}, joined = {}, started = os.clock(), load = {} }, ClientBridge)
	Players.PlayerAdded:Connect(function(player) self.joined[player] = os.clock() end)
	notify.OnServerEvent:Connect(function(player, kind, message, trace, source)
		if kind == "ready" then
			self.ready[player] = true
			self.load[player.Name] = os.clock() - (self.joined[player] or self.started)
		elseif kind == "error" and type(message) == "string" then
			collector:add("error", message, trace, source, `client {player.Name}`)
		end
	end)
	local agent = folder:FindFirstChild("Agent") :: Script
	agent.Enabled = true
	folder.Parent = ReplicatedStorage
	return self
end

function ClientBridge:invoke(player: Player, limit: number, operation: string, ...: any): (boolean, any)
	local arguments = table.pack(...)
	local done, ok, result = false, false, nil :: any
	local thread = task.spawn(function()
		local called, first, second = pcall(self.call.InvokeClient, self.call, player, operation, table.unpack(arguments, 1, arguments.n))
		if called then
			ok, result = first, second
		else
			ok, result = false, tostring(first)
		end
		done = true
	end)
	local deadline = os.clock() + limit
	while not done do
		if player.Parent == nil then
			pcall(task.cancel, thread)
			return false, `{player.Name} left the session`
		elseif os.clock() > deadline then
			pcall(task.cancel, thread)
			return false, `{player.Name}'s client did not answer within {limit} s`
		end
		task.wait()
	end
	return ok, result
end

function ClientBridge:waitReady(count: number, limit: number): (boolean, number)
	local deadline = os.clock() + limit
	local ready = 0
	while os.clock() < deadline do
		ready = 0
		for player in self.ready do
			if player.Parent then
				ready += 1
			end
		end
		if ready >= count then return true, ready end
		task.wait(0.05)
	end
	return false, ready
end

return ClientBridge
