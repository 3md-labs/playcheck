# What has been tested

Version 0.9.1, 28 December 2026, on Windows 11 with Studio 0.751.0.7511605. **Nothing has been tested on macOS.** Only one developer computer has been used so far.

## Results

- **Outside Studio:** 47 unit tests of the engine and reports passed, and 5 of the companion.
- **In Studio:** `PlayCheck.rbxm` was installed in the Plugins folder, and `PlayCheckDemo.rbxl` was opened from the build. Its 28 tests ran in about a minute over three sessions (server, one player, two players). 22 passed. The suite "Expected problems" gave its planned 2 failures, 2 errors, 1 timeout and 1 skip, and one test was correctly marked flaky. The 0.9.0 build was run this way twice and the 0.9.1 build once from a file and once from the Creator Store, with the same result every time.
- **One thing to know:** in one of the 0.9.0 runs, a player's window did not answer within 15 seconds when it was asked for its measurements. 3MD PlayCheck reported it and carried on. The computer had almost no free memory at that moment. It did not happen in the other run.
- **Size:** 1,000 small tests ran in under 16 seconds.

## By feature

"Studio" means it was run in Studio through the real plugin. "Looked at" means a person or an assistant viewed it on screen.

| Feature | Unit tests | Studio | Notes |
|---|---|---|---|
| Finding tests, and problems in files | Yes | Yes | Syntax mistakes, errors, files that never finish loading, wrong contents, duplicate names |
| Server and one-player sessions | Planning | Yes | |
| Multiplayer | Planning | Yes, 2 and 3 players | **4 to 8 players: not tested.** Three players used nearly all of a 16 GB computer that also had two other projects open. |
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
| JSON import | Yes | Yes | Through Studio's file dialog, and refusing damaged files |
| Saving a report in the place | No | Yes | |
| Removing 3MD PlayCheck, and undo | No | Yes | |
| Starter files | No | 6 of 7 | "Objectives, story and inventory" was not run as it is |
| Every page, wide; main pages, narrow | No | Looked at | |
| Companion | Yes | Yes | JSON, Markdown and HTML sent from Studio and saved. A missing token was refused. |
| Installing `PlayCheck.rbxm` in the Plugins folder | No | Yes | Also with 3MD PlayCheck Pro installed beside it |
| Joining a session that Studio starts late | No | Yes | Also with a build that forces this case in every session |
| The GitHub workflow | Yes | No | Unit tests, code checks and a build pass on GitHub, and the build is identical to the one tested in Studio. GitHub has no Studio, so gameplay tests do not run there. |
| Installing from the Creator Store | No | Yes, 0.9.0 and 0.9.1 | Installing, and updating from 0.9.0. The demo gave its normal result with both. |
| No permission to manage scripts | No | Yes | Refused in Studio, then allowed in Manage Plugins. Studio's own question has not been seen with 0.9.1, because Studio remembers the answer on this computer. |
| Screen readers, light theme | No | No | The interface is dark only |

## Found while testing, and fixed

- **Fixed in 0.9.1:** a copy from the Creator Store needs permission to manage scripts. Studio asked for it after the session had started, and the session then stayed open without running tests.
- The built demo place had every part at the same spot, so 8 more tests failed. The build now refuses such a file.
- Studio sometimes loads plugins before a session counts as running. 3MD PlayCheck then never started its tests, and the session stayed open.
- The companion could not be reached: Studio blocks `127.0.0.1` but allows `localhost`.
- A run with a failed session said "0 tests need attention". It now says how many tests did not run.

To repeat it, follow [Contributing](../CONTRIBUTING.md#test-in-studio).
