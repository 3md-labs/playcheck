# Getting started

You need Roblox Studio and a place you can edit. This takes about five minutes.

## 1. Open PlayCheck

Install the plugin as described in the [README](../README.md#install), open a place, and press **PlayCheck** in the Plugins tab. The window can be docked anywhere and works in a narrow side panel.

## 2. Add a starter file

Open **Create** and press **Add** beside **Required objects**. PlayCheck adds one ModuleScript, `ServerStorage.PlayCheckTests.SmokeTests`, and opens it. Studio may ask whether PlayCheck may edit scripts; it needs that only to add files you ask for. Undo removes the file.

Change `Workspace.Baseplate` to something your game cannot work without.

## 3. Run it

Go to **Tests** and press **Run all tests**. Studio enters Run mode, PlayCheck runs the tests, and Studio returns to editing by itself. Do not edit the place while this happens.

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

## Removing PlayCheck

**Settings**, **Remove PlayCheck from this place** deletes its folders from the place after asking. To remove the plugin, delete its file from the Plugins folder or use Studio's **Manage Plugins**.
