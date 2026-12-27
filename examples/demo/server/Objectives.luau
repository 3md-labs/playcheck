-- Tracks which objective is active and which are complete.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Objectives = {}

local TEXT = {
	OpenTheDoor = "Open the door",
	FindTheChildren = "Find both children",
	Sleep = "Put the children to bed",
}

local current = "OpenTheDoor"
local complete: { [string]: boolean } = {}

function Objectives.show(player: Player) ReplicatedStorage.DemoRemotes.ShowObjective:FireClient(player, TEXT[current] or "") end

function Objectives.set(id: string)
	assert(TEXT[id], `Unknown objective {id}`)
	current = id
	for _, player in Players:GetPlayers() do
		Objectives.show(player)
	end
end

function Objectives.complete(id: string) complete[id] = true end

function Objectives.active(): string return current end

function Objectives.isComplete(id: string): boolean return complete[id] == true end

function Objectives.reset()
	table.clear(complete)
	Objectives.set("OpenTheDoor")
end

return Objectives
