# Feasibility report

What Roblox Studio makes possible, checked against Roblox's documentation in December 2026 and tried in Studio on Windows.

**Ratings:** *Direct* means a documented feature does it. *Workaround* means documented features are combined to do it. *Needs your help* means the game must tell 3MD PlayCheck something. *Experimental* means it works but is less certain. *Not possible* means Roblox provides no way.

| Feature | Rating | How |
|---|---|---|
| Start and end server and one-player sessions | Direct | [StudioTestService](https://create.roblox.com/docs/reference/engine/classes/StudioTestService) `ExecuteRunModeAsync`, `ExecutePlayModeAsync`, `EndTest` |
| Start sessions with 2 to 8 players | Direct | `ExecuteMultiplayerTestAsync` |
| Pass arguments in and results out | Direct | `GetTestArgs`, `EndTest` |
| Run a test in a session without editing the place | Workaround | Plugins also load inside Run and Play sessions. Multiplayer needs a temporary object. |
| Disconnect a player | Direct | `LeaveTest`, in multiplayer sessions |
| Add a player midway | Not included | Studio has a method for it. 3MD PlayCheck does not use it yet. |
| Key presses and mouse clicks | Direct | Studio's virtual input. Keyboard and mouse only here. |
| Touch gestures, gamepad, VR | Not included | See the [roadmap](../ROADMAP.md) |
| Proximity prompts | Direct | `ProximityPrompt:InputHoldBegin` and `InputHoldEnd` on the client |
| Walking | Direct | `Humanoid:MoveTo`, in a straight line |
| Whether a route exists | Direct | `PathfindingService` |
| Objectives, scenes, custom inventory | Needs your help | Adapters |
| Start in the middle of a story | Needs your help | Checkpoints |
| Judge visuals, sound, writing or fun | Not possible | Needs a person |
| Server and client errors with stack traces | Direct | `ScriptContext.Error`, `LogService` |
| Open a script at a line | Direct | `ScriptEditorService:OpenScriptDocumentAsync` |
| Memory, instances, physics, network | Direct | `Stats` |
| Frame time | Direct | `RunService`. Left out for background windows, which barely draw. |
| Performance on a phone or console | Not possible in Studio | Test on the device |
| Save results between Studio sessions | Direct | Plugin settings, compressed |
| Write files to disk | Not possible for a plugin | Copy the text, save it in the place, or use the local companion |
| Read the current Git commit | Not possible for a plugin | The companion adds it |
| Run gameplay tests on GitHub's hosted runners | Not possible | They do not have Studio |
| Record a playtest and replay it exactly | Not possible | Physics and timing differ on every run |
| Turn prompts, button presses and state changes into steps | Experimental | The Pro recorder. Movement and camera are not recorded. |
| Test real purchases | Not possible, on purpose | Studio simulates them |

## What we learned by trying

- Studio discards plugin settings whose key contains a dot, without an error.
- Background client windows in a multiplayer session hardly draw and can take seconds to answer.
- `EndTest` fails if a result contains an Instance. 3MD PlayCheck sends plain data, and has a fallback so the session ends anyway.
- A script stopped by Studio for running too long takes everything on its call stack with it.
- A client script can start before the objects beside it have arrived.

## Other tools

3MD PlayCheck does not replace these, and several work well beside it.

| Tool | Good at | What 3MD PlayCheck adds |
|---|---|---|
| [TestService](https://create.roblox.com/docs/reference/engine/classes/TestService) | Built-in test scripts | Planned sessions, player actions, history, comparison, an interface |
| [Studio's MCP server](https://create.roblox.com/docs/studio/mcp) and [Assistant playtesting](https://devforum.roblox.com/t/studio-beta-studio-assistant-mcp-playtest-agent/4566767) | An AI explores the game and reports | The same steps every time, no AI needed, results you can compare |
| Jest-Lua, TestEZ | Unit tests for modules | Whole-game behaviour. Keep using them for module logic. |

Roblox's own pages on [testing modes](https://create.roblox.com/docs/studio/testing-modes), [StudioTestService](https://devforum.roblox.com/t/introducing-studiotestservice/4116257) and the [newer testing APIs](https://devforum.roblox.com/t/new-studio-testing-apis-and-assistant-improvements/4657854) are the sources for this report.
