-- Shared by the demo's test files. Files in a folder called "Support" are not
-- treated as tests.
local Game = game:GetService("ServerScriptService").Game

local Setup = {}
Setup.Doors = require(Game.Doors)
Setup.Inventory = require(Game.Inventory)
Setup.Objectives = require(Game.Objectives)
Setup.Story = require(Game.Story)
Setup.Village = require(Game.Village)

-- Returns the game to its opening state.
function Setup.reset()
	Setup.Doors.setOpen(false)
	Setup.Story.go("Arrival")
	Setup.Objectives.reset()
end

return Setup
