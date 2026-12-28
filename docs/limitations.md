# Limitations

## What 3MD PlayCheck cannot tell you

A passing run means the conditions in your tests held, in Studio, on your computer. It does not mean the game is free of bugs. 3MD PlayCheck does not judge how the game looks, sounds, reads or feels, and it does not find problems you have not written a check for. Keep playing your game.

## Studio is not a player's device

- Frame rate and memory are measured in Studio, whose own memory is included. Use them to compare your own runs, not to predict a phone or console.
- Simulated players are on your computer, so real network delay is not represented unless you set it in Studio's network simulation.
- Client windows in the background hardly draw. 3MD PlayCheck leaves out frame and draw numbers it cannot trust, and gives clients up to 20 seconds to answer.

- Every simulated player is another Studio window and needs memory. Two and three players have been tested; four to eight have not. On a 16 GB computer, close other projects first.

## Simulated input

- 3MD PlayCheck simulates keys and mouse clicks. It does not simulate touch gestures, gamepads, voice or VR.
- `t:prompt` uses the prompt's own input methods. It does not check that the player could see the prompt.
- `t:moveTo` walks in a straight line. `t:hasPath` asks Roblox pathfinding whether a route exists.
- Buttons must be visible on screen to be clicked. ClickDetectors and dragging have no built-in step; write an adapter or call your own code.

## Your game's own systems

Objectives, scenes, animations driven by your own state, and custom inventories need an adapter. 3MD PlayCheck does not guess.

## Studio behaviour

- Only one test session can run at a time, and Studio cannot be edited meanwhile.
- A multiplayer run opens a window for each player and takes the longest. For a few seconds the open place contains a temporary `PlayCheckRuntime` object, which 3MD PlayCheck then removes. If Studio crashes at that moment, 3MD PlayCheck removes it the next time it starts.
- During a session with a player, the progress window appears in Studio's Server view.
- A script that loops forever without waiting freezes the session until Studio stops it, after about ten seconds by default. 3MD PlayCheck then reports the test as errored and continues.
- Studio's Roblox-provided services behave as they do in any Studio playtest: purchases are simulated, and data stores are available only if you turn on API access.

## Reports

- Secret hiding catches common patterns such as tokens, cookies and webhook links. It cannot catch everything. Read a report before you share it.
- Real usernames in messages are replaced with `Player1`, `Player2` and so on. A username you type into a test name or file name is kept.
- History is kept in Studio's settings on one computer. Export reports you need to keep.

## Platforms

Tested on Windows 11. It uses only documented Studio features and should work on macOS, but nobody has checked that yet.
