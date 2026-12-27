-- Fast checks that need no player.
local Setup = require("./Support/Setup")

return function(pc)
	pc.suite("World", { mode = "server", tags = { "smoke" } }, function(suite)
		suite:test("every required object exists", function(t)
			for _, path in { "Workspace.Demo.Door", "Workspace.Demo.Checkpoint", "Workspace.Demo.Keeper", "Workspace.Demo.HidingPlaces.Wardrobe" } do
				t.check.exists(path)
			end
			t.check.hasTag("Workspace.Demo.Door", "Door")
			t.check.isA("Workspace.Demo.Spawn", "SpawnLocation")
		end)

		suite:test(
			"the Keeper can be reached from the spawn",
			function(t) t.check.isTrue(t:hasPath("Workspace.Demo.Spawn", "Workspace.Demo.Keeper"), "A route should exist") end
		)

		suite:test("the door blocks the way until it opens", function(t)
			t:cleanup(Setup.reset)
			t.check.property("Workspace.Demo.Door", "CanCollide", true)
			Setup.Doors.setOpen(true)
			t.check.property("Workspace.Demo.Door", "CanCollide", false)
			t.check.attribute("Workspace.Demo.Door", "Open", true)
		end)

		suite:test("changing scene announces it", function(t)
			t:cleanup(Setup.reset)
			t.check.firesWhen(Setup.Story.changed, function() Setup.Story.go("Bedtime") end, 2)
			t:expectObjective("Sleep")
		end)
	end)
end
