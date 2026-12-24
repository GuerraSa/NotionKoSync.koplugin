# Start here

Last updated: 2026-12-24. **Where we are:** the plugin has been unchanged since March 2026. The project template was added on branch `adopt-template`; no plugin code changed.

**Next:**

1. Review and merge the `adopt-template` branch.
2. Do the first `TODO.md` item: books with more than 100 highlights get duplicates.
3. Phase 1 in `docs/ROADMAP.md`: first tests.

How we got here, newest first: `docs/chats/history.md`, and each chat's report in `docs/chats/`.

## Waiting on the owner

1. After the merge, run `scripts/setup-github.sh` so `main` takes pull requests only (DECISIONS #2).
2. Try fixes on the e-reader before relying on them: no computer check runs the plugin inside KOReader.

## Due

Nothing.

## Known problems

- There are no tests: `scripts/checks.sh` only proves that each Lua file parses, so a pass says nothing about whether a sync works.
- `scripts/checks.sh` fetches its Lua parser with `npx`, so the first run needs Node and a network connection.
- A Notion database set up from the README has `Progress` where the code writes `Current Page`, so the page number doesn't arrive and nothing says so (`TODO.md`).
