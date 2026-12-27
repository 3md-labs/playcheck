-- Checks that use one simulated player.
local Setup = require("./Support/Setup")

return function(pc)
	pc.suite("Player", { tags = { "gameplay" } }, function(suite)
		suite:beforeEach(Setup.reset)

		suite:test("spawns alive at the spawn point", function(t)
			local character = t:character()
			t.check.greaterThan(character.Humanoid.Health, 0)
			t.check.lessThan((character:GetPivot().Position - workspace.Demo.Spawn.Position).Magnitude, 20)
		end)

		suite:test("comes back after dying", function(t)
			local character = t:character()
			character.Humanoid.Health = 0
			t.check.eventually(function() return t:player().Character ~= character end, 12, "A new character should appear")
			t:character()
		end, { timeout = 30 })

		suite:test("walks onto the checkpoint", function(t)
			t:setAttribute("Workspace.Demo.Checkpoint", "Reached", false)
			Setup.Doors.setOpen(true)
			t:respawn()
			t:teleport(1, Vector3.new(0, 1, 2))
			t:moveTo(1, "Workspace.Demo.Checkpoint")
			t.check.becomes(function() return workspace.Demo.Checkpoint:GetAttribute("Reached") end, true, 3)
		end)

		suite:test("opens the door with its prompt", function(t)
			t:prompt("Workspace.Demo.Door")
			t.check.attribute("Workspace.Demo.Door", "Open", true)
			t:expectScene("HideAndSeek")
		end)

		suite:test("presses the Start button on screen", function(t)
			t.require.isTrue(t:client():guiVisible("DemoGui.StartButton"), "Start should be visible")
			t:clickGui("DemoGui.StartButton")
			t.check.becomes(function() return t:player():GetAttribute("Started") end, true, 3, "The server should hear about the click")
			t.check.isFalse(t:client():guiVisible("DemoGui.StartButton"), "Start should disappear")
		end)

		suite:test("sees the objective text", function(t)
			t.check.becomes(function() return t:client():read("$gui.DemoGui.Objective", "Text") end, "Open the door", 3)
		end)

		suite:test("jumps when Space is pressed", function(t)
			local character = t:character()
			t:waitFor("the character to land", function() return character.Humanoid.FloorMaterial ~= Enum.Material.Air end)
			local jumped = false
			local connection = character.Humanoid.StateChanged:Connect(
				function(_, new) jumped = jumped or new == Enum.HumanoidStateType.Jumping or new == Enum.HumanoidStateType.Freefall end
			)
			t:cleanup(function() connection:Disconnect() end)
			local floor = character:GetPivot().Y
			t:key("Space", 1, 0.2)
			t.check.eventually(function() return jumped or character:GetPivot().Y > floor + 1 end, 2, "The character should leave the ground")
		end)
	end)

	pc.suite("Keeper", { tags = { "npc" } }, function(suite)
		suite:test("greets, advises and finishes", function(t)
			t:expectNpc("Workspace.Demo.Keeper")
			task.spawn(function() t:prompt("Workspace.Demo.Keeper") end)
			t.check.transitions(function() return Setup.Village.dialogue end, { "greeting", "advice", "done" }, 6)
		end)
	end)
end
