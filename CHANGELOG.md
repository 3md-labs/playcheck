# Changelog

This project uses [semantic versioning](https://semver.org). Before 1.0, minor versions may change the test API.

## 0.9.1 (28 December 2026)

- Fixed the first run after installing from the Creator Store. Studio asked for permission to manage scripts after the session had started, and the session then stayed open without running any tests. 3MD PlayCheck now asks before it starts.
- A session whose tests cannot start now ends by itself and says why.

## 0.9.0 (28 December 2026)

First public beta, tested on Windows.

- Server, one-player and multiplayer test sessions, started and ended automatically.
- Suites, tests, categories, hooks, retries, flaky detection, timeouts, isolation and cancelling.
- 30 assertions, scenarios in Luau and JSON with 22 steps, adapters, checkpoints and extensions.
- Prompts, key presses, mouse clicks, walking, respawning and disconnecting.
- Script error and performance collection with limits and presets.
- History, comparison with the run before, JSON import, and JSON, Markdown and HTML export.
- Starter files, a demo place, and an optional companion that writes reports to disk.
