# Start here

Last updated: 2026-12-29. **Where we are:** the plugin has been unchanged since March 2026. The project template was added on 2026-12-24, and offline tests for `notion.lua` on 2026-12-28 (DECISIONS #14); no plugin code changed.

**Next:**

1. Do the first `TODO.md` item: books with more than 100 highlights get duplicates.

How we got here, newest first: `docs/chats/history.md`, and each chat's report in `docs/chats/`.

## Waiting on the owner

1. Try fixes on the e-reader before relying on them: no computer check runs the plugin inside KOReader.

## Due

Nothing.

## Known problems

- `notion.lua` has offline tests, but `main.lua` is only parsed, so a pass doesn't prove that a sync works on the device.
- `scripts/checks.sh` fetches its Lua parser and its Lua runner (Fengari) with `npx`, so the first run needs Node and a network connection.
- A Notion database set up from the README has `Progress` where the code writes `Current Page`, so the page number doesn't arrive and nothing says so (`TODO.md`).
