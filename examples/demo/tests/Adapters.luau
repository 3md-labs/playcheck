-- Tells 3MD PlayCheck how to read this game. Tests and scenarios then use the same
-- words for objectives and scenes, whatever the game's own code looks like.
local Setup = require("./Support/Setup")

return function(pc)
	pc.adapter("objectives", { active = Setup.Objectives.active, isComplete = Setup.Objectives.isComplete })
	pc.adapter("story", { scene = Setup.Story.scene })
	pc.adapter("inventory", { has = Setup.Inventory.has })

	pc.checkpoint("HideAndSeek", function(t)
		Setup.reset()
		Setup.Doors.setOpen(true)
		Setup.Objectives.complete("OpenTheDoor")
		Setup.Story.go("HideAndSeek")
		t:cleanup(Setup.reset)
	end)
end
