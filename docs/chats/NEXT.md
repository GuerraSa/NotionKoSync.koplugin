# Start here

Last updated: 2026-12-29. **Where we are:** Page sync now preserves unknown fields and reports omissions. Offline tests cover both menus and saved links.
Highlight sync now checks every result page and skips repeated text within a sync. Device verification is pending.

**Next:**

1. Do the next unchecked `TODO.md` item and report progress updates and highlight creations that fail.

How we got here, newest first: `docs/chats/history.md`, and each chat's report in `docs/chats/`.

## Waiting on the owner

1. Check page numbers and omission warnings on the e-reader: no computer check runs the plugin inside KOReader.

## Due

Nothing.

## Known problems

- `scripts/checks.sh` fetches its Lua parser and its Lua runner (Fengari) with `npx`, so the first run needs Node and a network connection.
- Saved percentages can lag behind the open book (Phase 2).
