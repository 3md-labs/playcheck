# Getting started

You need Roblox Studio and a place you can edit. This takes about five minutes.

## 1. Open 3MD PlayCheck

Install the plugin as described in the [README](../README.md#install), open a place, and press **3MD PlayCheck** in the Plugins tab. The window can be docked anywhere and works in a narrow side panel.

## 2. Add a starter file

Open **Create** and press **Add** beside **Required objects**. 3MD PlayCheck adds one ModuleScript, `ServerStorage.PlayCheckTests.SmokeTests`, and opens it. The first time, Studio may ask whether 3MD PlayCheck may manage scripts. It needs that to add files you ask for and to run tests: choose **Allow**, then press the button again. Undo removes the file.

Change `Workspace.Baseplate` to something your game cannot work without.

## 3. Run it

Go to **Tests** and press **Run all tests**. Studio enters Run mode, 3MD PlayCheck runs the tests, and Studio returns to editing by itself. Do not edit the place while this happens.

A progress window shows the current test and has a **Stop this run** button. In a session with a player it appears in Studio's **Server** view. Studio's own Stop button also works.

## 4. Read the result

**Results** opens when the run ends. Select a test to see what was expected, what happened, and where. **Open test file** goes to the line.

| Status | Meaning |
|---|---|
| Passed | Every check held. |
| Failed | A check did not hold. Something in the game, or the check, is wrong. |
| Errored | The test itself broke or was set up wrongly. |
| Timed out | The test did not finish within its time limit. |
| Skipped | The test was marked to skip. |
| Canceled | The run was stopped first. |

A passed test marked **flaky** failed first and passed on a retry.

## 5. Make it part of your work

Give a run a name in **Settings**, **Version label**, such as `1.4`. After your next change, run again: **Dashboard** and **History** show what changed.

## Next

- [Writing tests](writing-tests.md) covers players, prompts, objectives and multiplayer.
- The demo place, `examples/demo`, has a working test for each of these.
- [Limitations](limitations.md) explains what automated tests cannot tell you.

## Removing 3MD PlayCheck

**Settings**, **Remove 3MD PlayCheck from this place** deletes its folders from the place after asking. To remove the plugin, delete its file from the Plugins folder or use Studio's **Manage Plugins**.
