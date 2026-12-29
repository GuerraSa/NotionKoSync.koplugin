# Roadmap

Phases in order. Build only what the current phase needs. Tick an item when it's merged, with a sub-bullet saying when and where (pull request, DECISIONS numbers).

## Before the template (done)
- [x] First version: highlights and progress to Notion, 2026-03-06
- [x] Renamed to Notion KoReader Sync, 2026-03-06
- [x] Settings in `config.lua`, with placeholders in the repo, 2026-03-06
- [x] The page number goes to the Notion property "Current Page", 2026-03-06
- [x] README with the features, Notion setup and installation, 2026-03-07

## Phase 0 — Set up (2026-12-24)
- [x] `scripts/checks.sh` runs the project's checks (for now it only proves that each Lua file parses)
- [x] The ruleset on `main` (`scripts/setup-github.sh`, DECISIONS #2)
- [x] The `adopt-template` branch is merged

**Done when:** the branch is merged after a review and a passing `checks` run.

## Phase 1 — First tests
- [x] Tests for `notion.lua` that run off the e-reader, with a fake `ssl.https` and no network: books, sessions, progress, and which highlights are sent or skipped
  - 2026-12-29, #4: `tests/notion_test.lua` (DECISIONS #14)
- [x] `scripts/checks.sh` runs them, locally and on GitHub

**Done when:** `scripts/checks.sh` fails if a highlight already in Notion is sent again.

## Phase 2 — Sync what is on the screen now
- [ ] Find out on a device whether highlights and pages since the last save are missed: `main.lua` reads both from the book's saved settings file, not from the open book (`extractAnnotations` and `runSync`)
- [ ] If so, read them from the open book

**Done when:** a highlight made just before pressing Sync reaches Notion, with the right page, on a real device.
