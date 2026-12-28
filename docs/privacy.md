# Privacy and permissions

## What 3MD PlayCheck stores

- **On your computer, in Studio's plugin settings:** your 3MD PlayCheck settings, the list of tests, and past reports for each place.
- **In your place, only when you ask:** test files, extensions and report copies in three folders in ServerStorage.

A report contains test names, file paths, object names, error messages, performance numbers, the place name and ID, and Studio's version. Real usernames in messages are replaced with `Player1` and so on. Text that looks like a password, token, cookie or webhook is hidden, unless you turn that off. No pattern catches every secret, so read a report before you share it.

## What 3MD PlayCheck sends

Nothing, unless you press **Send to companion**. That sends the report you are looking at to `localhost`, which is your own computer. It has no analytics, no account and no server of ours. The code is open: `RequestAsync` appears once, in `src/plugin/Exporter.luau`.

## Permissions Studio may ask for

| Permission | Why |
|---|---|
| Script injection | To add starter files you choose, and to place the test runtime in a session. |
| HTTP requests to localhost | Only for the optional companion. You can refuse it. |

## What 3MD PlayCheck changes

- Starter files and saved reports are single undo steps.
- In server and one-player sessions the runtime exists only inside the session. Studio discards it when the session ends.
- For a multiplayer launch, a temporary object is added to the open place for about four seconds and then removed.

## Your players

3MD PlayCheck does not run in live games and never sees your players. Tests run whatever your game does, so if your scripts write to live data stores in Studio, a test can too. [Saved data](writing-tests.md#saved-data) explains how to avoid that.
