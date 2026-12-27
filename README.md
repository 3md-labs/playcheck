![PlayCheck](assets/brand/banner.png)

# PlayCheck

Automated tests and playtest scenarios for Roblox Studio. Write a check once, then run it after every change: on the server, with a simulated player, or with several players at the same time.

**Build confidently. Test automatically. Ship better games.**

![The results page showing a failed check with its expected and actual values](assets/screenshots/results.png)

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

## Install

Version 0.9.0 is a beta for Windows and is not on the Creator Store yet. macOS is untested.

1. Build `PlayCheck.rbxm` with `node scripts/build.mjs`, or download it from this repository's releases page once one is published.
2. In Studio, open **Plugins**, then **Plugins Folder**, and put the file there.
3. Restart Studio and press **PlayCheck** in the Plugins tab.

To try it on a finished example, open `build/PlayCheckDemo.rbxl` and press **Run all tests**. Five of its tests fail on purpose so you can see what each problem looks like.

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

Nothing, until you press a button that says it will. Tests live in `ServerStorage`, which players cannot see, and nothing runs in a live game. **Settings** lists everything PlayCheck has added and can remove it. PlayCheck does not send your code, results or player information anywhere. [Privacy](docs/privacy.md) has the details.

## Documentation

| Start here | Reference | Project |
|---|---|---|
| [Getting started](docs/getting-started.md) | [Test API](docs/reference/api.md) | [Architecture](ARCHITECTURE.md) |
| [Writing tests](docs/writing-tests.md) | [Assertions and steps](docs/reference/generated.md) | [Feasibility report](docs/feasibility.md) |
| [Rojo, Git, CI and AI tools](docs/integration.md) | [Settings](docs/reference/configuration.md) | [What has been tested](docs/testing-status.md) |
| [Extensions](docs/extensions.md) | [Report format](docs/reference/report-format.md) | [Roadmap](ROADMAP.md) |
| [Troubleshooting and FAQ](docs/troubleshooting.md) | [Limitations](docs/limitations.md) | [Free and Pro](docs/free-and-pro.md) |

## Contributing

Bug reports, documentation fixes, assertions and extensions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

PlayCheck is made by 3M Direct Labs. It is not affiliated with or endorsed by Roblox. Roblox and Roblox Studio are trademarks of Roblox Corporation.
