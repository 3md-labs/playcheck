# Writing tests

## Where tests live

Any ModuleScript in `ServerStorage.PlayCheckTests`, at any depth, is a test file. So is a ModuleScript with the CollectionService tag `PlayCheckTest`, wherever it is. Two exceptions let you keep helper code beside your tests: modules inside a folder named `Support`, and modules whose name starts with `_`.

A test file returns a function, a scenario, or a list of scenarios.

```luau
return function(pc)
	pc.suite("Shop", { mode = "play", tags = { "gameplay" } }, function(suite)
		suite:beforeEach(function(t)
			t:setAttribute("Workspace.Shop", "Stock", 5)
		end)

		suite:test("buying lowers the stock", { timeout = 10 }, function(t)
			t:prompt("Workspace.Shop.Counter")
			t.check.attribute("Workspace.Shop", "Stock", 4)
		end)
	end)
end
```

## Choosing a mode

| Mode | What starts | Use it for |
|---|---|---|
| `server` | A server with no players. The fastest. | Objects, modules, saved data, pathfinding |
| `play` | A server and one player. The default. | Interaction, health, objectives, on-screen buttons |
| `multiplayer` | A server and 2 to 8 players in separate windows. Slowest. More than 3 is untested. | Anything between players, and players leaving |

3MD PlayCheck groups tests by mode and player count so that it starts as few sessions as possible. Tests in the same session share the world, so each test should put back what it changes. `t:setProperty`, `t:setAttribute`, `t:track` and `t:cleanup` do that for you. If a test cannot clean up after itself, give it `isolate = true` for a session of its own.

## Checks

`t.check` records a failure and carries on. `t.require` records it and stops the test. Both have the same [assertions](reference/generated.md#assertions). They are called with a dot, and every one takes an optional label at the end.

```luau
return function(pc)
	pc.suite("Vault", { mode = "server" }, function(suite)
		suite:test("starts locked", function(t)
			local vault = t:get("Workspace.Vault") -- stops the test if it is missing
			t.check.attribute(vault, "Locked", true)
			t.check.property("Workspace.Vault.Door", "CanCollide", true, "The door should be solid")
		end)
	end)
end
```

## Wait for things, not for time

Games answer a moment later. Use a check that keeps looking instead of `task.wait`.

```luau
return function(pc)
	pc.suite("Lift", { mode = "server" }, function(suite)
		suite:test("goes up and comes back", function(t)
			local lift = t:get("Workspace.Lift")
			lift:SetAttribute("Called", true)
			t.check.transitions(function()
				return lift:GetAttribute("State")
			end, { "Rising", "Top", "Falling", "Bottom" }, 20)
		end)
	end)
end
```

`eventually` waits for true, `becomes` for a value, `transitions` for values in order, and `fires` or `firesWhen` for an event.

## Acting as a player

| Call | How it works |
|---|---|
| `t:prompt(target)` | Moves the character beside the prompt, holds it on the client with `ProximityPrompt:InputHoldBegin`, and confirms on the server that it triggered. |
| `t:clickGui("Menu.Play")` | Sends a simulated mouse click at a visible button under PlayerGui. |
| `t:key("E")` | Sends a simulated key press. |
| `t:moveTo(1, target)` | Walks in a straight line with `Humanoid:MoveTo`. |
| `t:teleport(1, target)` | Places the character beside the target. |
| `t:respawn()` | Reloads the character and waits for it. |

A mouse click or key press goes through Studio's virtual input, so your own input code receives it. Moving and teleporting are done by the server and do not test your controls.

## Teaching 3MD PlayCheck about your game

3MD PlayCheck cannot know what an objective is in your game. An adapter tells it, once.

```luau
return function(pc)
	pc.adapter("objectives", {
		active = function() return workspace:GetAttribute("Objective") end,
		isComplete = function(id) return workspace:GetAttribute("Done_" .. id) == true end,
	})
	pc.adapter("story", { scene = function() return workspace:GetAttribute("Scene") end })

	pc.checkpoint("Chapter2", function(t)
		t:setAttribute("Workspace", "Scene", "Chapter2")
	end)
end
```

Now `t:expectObjective("FindKey")`, `t:expectScene("Chapter2")` and `t:checkpoint("Chapter2")` work, and so do the matching scenario steps. A checkpoint lets you test the end of a story without playing the beginning.

## Several players

```luau
return function(pc)
	pc.suite("Trading", { mode = "multiplayer", players = 2 }, function(suite)
		suite:test("the other player sees the offer", function(t)
			t:clickGui("Trade.Offer", 1)
			t.check.becomes(function()
				return t:client(2):guiVisible("Trade.Incoming")
			end, true, 10)
		end)
	end)
end
```

Players are numbered by name order: `Player1`, `Player2` and so on. `t:client(n)` reads what one client sees, and `t:client(2):leave()` disconnects a player.

## Saved data

Never let a test touch real player data. `pc.mockStore()` gives you an in-memory object with the main DataStore methods. Pass it to your save code instead of the real store.

```luau
return function(pc)
	pc.suite("Saving", { mode = "server" }, function(suite)
		suite:test("a failed save is not lost", function(t)
			local store = pc.mockStore({ coins = 5 })
			store:failNext("SetAsync")
			t.check.throws(function()
				store:SetAsync("coins", 9)
			end, "502")
			t.check.equal(store:GetAsync("coins"), 5)
		end)
	end)
end
```

If your scripts call DataStoreService directly, turn off **Enable Studio Access to API Services** while testing, or test a copy of the place that has its own data.

## Scenarios

A scenario is data, so it can be reviewed, compared and edited without reading code. See [every step](reference/generated.md#scenario-steps).

- `target` is a path such as `Workspace.Door.Prompt`. Use `/` instead of `.` if a name contains a dot. `$player`, `$character` and `$gui` stand for the player's objects.
- `mode` is `play` unless you set it.
- Any step may carry a `note`, which 3MD PlayCheck ignores.

## Good habits

- Name tests after behaviour: "the gate closes when a player leaves".
- One behaviour per test.
- Do not hide a flaky test behind retries. Find what it is really waiting for.
- A test that has never failed might not check anything. Break the game on purpose once.
