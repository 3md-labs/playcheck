# Troubleshooting and FAQ

## Problems

**No tests are found.** Test files must be ModuleScripts in `ServerStorage.PlayCheckTests`. Look at the configuration problems on the Tests page: a file with a mistake is listed there with the reason. Files in a `Support` folder and names that start with `_` are left out on purpose.

**"Stop the current playtest first."** 3MD PlayCheck starts its own sessions. Stop the one that is running.

**"This test needs a player."** The test uses `t:player()`, `t:prompt()` or similar in `server` mode. Give it `mode = "play"`.

**"This test needs the … adapter."** Tell 3MD PlayCheck how to read that part of your game. See [adapters](writing-tests.md#teaching-playcheck-about-your-game).

**A prompt did not trigger.** Check that the prompt is enabled, that nothing in your game moves the player away, and that `RequiresLineOfSight` is not blocked by a wall. 3MD PlayCheck places the character about four studs from the object.

**A button is "not visible on screen".** 3MD PlayCheck checks `Visible` on every parent, `Enabled` on the ScreenGui, and the size. Wait for your menu to open, or raise the step's `timeout`.

**Players were not ready in time.** Several clients starting on a busy computer can take a while. Close other programs, use fewer players, and run again.

**The session opens but nothing happens for a minute.** Press Stop in Studio and run again, then report it with your Studio version. This was fixed for a known cause in 0.9.0.

**A test passes alone but fails with others.** An earlier test left something changed. Use `t:setProperty`, `t:setAttribute`, `t:track` and `t:cleanup`, or set `isolate = true`.

**The companion cannot be reached.** Start it, check that the port matches Settings, turn on HTTP requests for the experience, and paste the token again: it changes each time the companion starts.

**Studio asked for permission to manage scripts.** This happens once, when the plugin comes from the Creator Store. 3MD PlayCheck needs it to add starter files and to put its runtime into a test session. Choose **Allow**, then press the button again. If you refused it before, change it in **Plugins**, **Manage Plugins**. Without it, tests cannot start.

## Questions

**Does 3MD PlayCheck run in my published game?** No. The plugin does not exist there. If you publish test files in ServerStorage they are carried along but nothing runs them, and players cannot see them.

**Does it use AI?** No.

**Does it send anything anywhere?** Only if you press **Send to companion**, and then only to your own computer. See [privacy](privacy.md).

**How is this different from Roblox's TestService?** TestService runs test scripts in a session you start. 3MD PlayCheck uses the same Studio foundations and adds planned sessions, player input, waiting checks, scenarios, history, comparison and a window to work in.

**How is it different from Roblox's Assistant playtesting?** The Assistant decides what to try. 3MD PlayCheck runs the same written steps every time and compares the results. They work well together.

**Can it run without Studio?** No. See [continuous integration](integration.md#continuous-integration).

**Is it made by Roblox?** No. 3MD PlayCheck is made by 3M Direct Labs and is not affiliated with or endorsed by Roblox.
