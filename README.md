![3MD PlayCheck](assets/brand/banner.png)

# 3MD PlayCheck

Automated tests and playtest scenarios for Roblox Studio. Write a check once, then run it after every change: on the server, with a simulated player, or with several players at the same time.

**Build confidently. Test automatically. Ship better games.**

![A run in the demo place: the tests play the game, one objective is stuck, and the result shows what was expected](assets/media/workflow.gif)

## What it does

- Starts real Studio test sessions by itself: server only, one player, or several (tested with up to three, allowed up to eight).
- Presses keys, clicks buttons, holds proximity prompts, walks, respawns and disconnects players.
- Checks objects, properties, attributes, events, objectives, story scenes and inventory.
- Tells you what was expected, what happened, and which line to open.
- Collects script errors and warnings from the server and every client.
- Records frame time, memory and network numbers, with limits you choose.
- Remembers past runs and shows what broke, what got fixed and what got slower.
- Exports JSON, Markdown and HTML reports.

It is free, MIT licensed and has no limits on tests, runs or exports.

## See it working

Every picture here comes from a real run in the demo place. For the failures, we changed the demo's scripts on purpose.

| A failed check | What changed since the last run |
|---|---|
| ![A failed test with its expected and actual values](assets/screenshots/results.png) | ![A comparison listing one newly failing test](assets/screenshots/compare.png) |
| **A script error, and the line it came from** | **All your tests in one list** |
| ![A script error with its script and line number](assets/screenshots/errors.png) | ![The list of tests with their last results](assets/screenshots/tests.png) |

Tests can use several players at once. Here the gate opens only while both stand on a plate:

![Two simulated players step onto two plates and the gate opens](assets/media/multiplayer.gif)

## Install

This is the first public beta. It has been tested on Windows only; macOS is untested.

1. Get [3MD PlayCheck on the Creator Store](https://create.roblox.com/store/asset/135088094893480/3MD-PlayCheck). It is free.
2. In Studio, press **3MD PlayCheck** in the Plugins tab.
3. The first time you run tests, Studio may ask whether the plugin may manage scripts. Choose **Allow**, then run them again.

You can also download `PlayCheck.rbxm` from the [releases](https://github.com/3md-labs/playcheck/releases) and put it in Studio's **Plugins Folder**, or build it with `node scripts/build.mjs`. Use only one copy at a time.

To try it on a finished example, download `PlayCheckDemo.rbxl` from the [releases](https://github.com/3md-labs/playcheck/releases), open it in Studio and press **Run all tests**. Five of its tests fail on purpose so you can see what each problem looks like.

## A first test

Put this ModuleScript in `ServerStorage.PlayCheckTests`, or let the **Create** page add a starter file for you.

```luau
return function(pc)
	pc.suite("Door", { mode = "play" }, function(suite)
		suite:test("opens when used", function(t)
			t:prompt("Workspace.Door")
			t.check.becomes(function()
				return workspace.Door:GetAttribute("Open")
			end, true, 5, "The door should open")
		end)
	end)
end
```

Prefer not to write code? A scenario is a list of steps, in Luau or JSON:

```json
{
  "playcheckScenario": 1,
  "name": "The door opens",
  "steps": [
    { "action": "prompt", "target": "Workspace.Door" },
    { "action": "attribute", "target": "Workspace.Door", "name": "Open", "equals": true }
  ]
}
```

## What it adds to your game

Nothing, until you press a button that says it will. Tests live in `ServerStorage`, which players cannot see, and nothing runs in a live game. **Settings** lists everything 3MD PlayCheck has added and can remove it. 3MD PlayCheck does not send your code, results or player information anywhere. [Privacy](docs/privacy.md) has the details.

## Documentation

| Start here | Reference | Project |
|---|---|---|
| [Getting started](docs/getting-started.md) | [Test API](docs/reference/api.md) | [Architecture](ARCHITECTURE.md) |
| [Writing tests](docs/writing-tests.md) | [Assertions and steps](docs/reference/generated.md) | [Feasibility report](docs/feasibility.md) |
| [Rojo, Git, CI and AI tools](docs/integration.md) | [Settings](docs/reference/configuration.md) | [What has been tested](docs/testing-status.md) |
| [Extensions](docs/extensions.md) | [Report format](docs/reference/report-format.md) | [Roadmap](ROADMAP.md) |
| [Troubleshooting and FAQ](docs/troubleshooting.md) | [Limitations](docs/limitations.md) | [Free and Pro](docs/free-and-pro.md) |

## Contributing

Bug reports, documentation fixes, assertions and extensions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Issues marked [good first issue](https://github.com/3md-labs/playcheck/labels/good%20first%20issue) are a good place to start, and [Discussions](https://github.com/3md-labs/playcheck/discussions) is the place for questions.

3MD PlayCheck is made by 3M Direct Labs. It is not affiliated with or endorsed by Roblox. Roblox and Roblox Studio are trademarks of Roblox Corporation.
