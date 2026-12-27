-- Starts the demo's small game systems.
local Players = game:GetService("Players")

local Doors = require("@self/Doors")
local Objectives = require("@self/Objectives")
local Plates = require("@self/Plates")
local Story = require("@self/Story")
local Village = require("@self/Village")

Doors.start()
Plates.start()
Village.start()
Story.start()

Players.PlayerAdded:Connect(Objectives.show)
for _, player in Players:GetPlayers() do
	Objectives.show(player)
end
