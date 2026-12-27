# What has been tested

Version 0.9.0, 27 December 2026, on Windows 11 with Studio 0.751.0.7511605. **Nothing has been tested on macOS.** Only one developer computer has been used so far.

## Results

- **Outside Studio:** 47 unit tests of the engine and reports passed, and 5 of the companion.
- **In Studio:** the demo's 28 tests ran in about 57 seconds over three sessions (server, one player, two players). 22 passed. The suite "Expected problems" gave its planned 2 failures, 2 errors, 1 timeout and 1 skip, and one test was correctly marked flaky.
- **Size:** 1,000 small tests ran in under 16 seconds.

## By feature

"Studio" means it was run in Studio through the real plugin. "Looked at" means a person or an assistant viewed it on screen.

| Feature | Unit tests | Studio | Notes |
|---|---|---|---|
| Finding tests, and problems in files | Yes | Yes | Syntax mistakes, errors, files that never finish loading, wrong contents, duplicate names |
| Server and one-player sessions | Planning | Yes | |
| Multiplayer | Planning | Yes, 2 players | 3 to 8 players: not tried |
| Timeouts, retries, flaky, cleanup | Yes | Yes | Includes a script that never yields and a cleanup that never ends |
| Cancelling | Yes | Yes | The Stop button, and Studio's own Stop |
| Assertions | Yes | Many | Not every assertion was used in Studio |
| Prompts, keys, mouse clicks, walking, respawn, leaving | No | Yes | |
| Adapters, checkpoints, scenarios, extensions | Yes | Yes | |
| Script errors and warnings, server and client | No | Yes | |
| Performance numbers and limits | Limits | Yes | |
| Hiding secrets and usernames | Yes | Usernames | |
| History after restarting the plugin | No | Yes | |
| Comparison | Yes | Yes | Checked by breaking the demo on purpose |
| JSON, Markdown, HTML export | Yes | Yes | |
| JSON import | Yes | Reading and refusing files | Choosing a file in Studio's dialog: not tried |
| Saving a report in the place | No | Yes | |
| Removing PlayCheck, and undo | No | Yes | |
| Starter files | No | 6 of 7 | "Objectives, story and inventory" was not run as it is |
| Every page, wide; main pages, narrow | No | Looked at | |
| Companion | Yes | **No** | Tested with Node only. Sending from Studio has not been confirmed. |
| Installing `PlayCheck.rbxm` in the Plugins folder | No | **No** | The same source was tested as a debug plugin. |
| Screen readers, light theme | No | No | The interface is dark only |

To repeat it, follow [Contributing](../CONTRIBUTING.md#test-in-studio).
