# Security

## Reporting a problem

Use **Report a vulnerability** on this repository's **Security** tab, which is private. Do not open a public issue. Say what happens, how to reproduce it, and which version you use. Never include a real cookie, password or key.

We will confirm that we received it, tell you what we decide, and credit you if you wish. Only the latest release receives fixes.

## What 3MD PlayCheck promises

- It never downloads or runs code from the internet.
- It makes no network request except to `localhost`, and only when you press **Send to companion**.
- It never asks for a password, cookie or API key.
- Project code runs only inside test sessions, not with plugin permissions in your open place.
- It does nothing in a published game.

A way to break any of these is a vulnerability, and we want to hear about it.

## What it cannot protect you from

Test files and extensions are code. They can do anything a server script can do in a Studio session, including reaching live data stores if you have turned on API access. Read what you add.

## The companion

`scripts/companion.mjs` listens on `127.0.0.1` only. It needs the token it prints, refuses requests from web pages, limits size, and writes only files whose names start with `playcheck-` into one folder.
