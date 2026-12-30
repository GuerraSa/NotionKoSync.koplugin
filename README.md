# KOReader Notion Sync

A KOReader plugin that synchronizes your book highlights and reading progress directly to Notion. 

Unlike basic sync tools, this plugin supports a **relational database structure**, separating your permanent book library from your individual reading sessions. This allows you to track re-reads, page progress, and timestamps without cluttering your core library data.

## Features
* **Book search** uses the title or filename to find possible matches. Choose an existing book and reading session or create new ones. The plugin remembers your choices.
* **Relational Tracking:** Links highlights to a core `Books` database while logging page progress to a specific `Reading List` session.
* **Granular Progress Syncing:** Estimates the current page from the saved percentage and page count, rounded to the nearest page. If that isn't possible, it uses KOReader's current page when available. Sync sends known values, including zero, and tells you which fields it left unchanged.
* **Last Synced** records the sync time as UTC-08:00, but sends no time zone. In summer it can be an hour off.
* **Sync results** count highlights sent, duplicates skipped and failed uploads. A failed progress update is shown separately. If existing highlights cannot be read, the message shows the error and no highlights are sent.
* **Highlight sync** skips exact text matches for the same book, including repeats in the current sync. Identical passages on different pages count as one highlight.

## Notion Database Setup

Give your Notion integration access to all three required databases. Use these exact property names and types.

| Database | Required properties |
|---|---|
| Books | `Name` (title) |
| Reading List | `Name` (title), `Title` (relation to Books), `Current Page` and `Total Pages` (numbers), `Last Synced` (date) |
| Highlights | `Annotation` (title), `Book` (relation to Books), `Page` (number) |

Highlights sync without the `Page` number when KOReader supplies a text position instead of a page number.

## Installation

1. Download and extract the repository or clone it.
2. Connect your e-reader via USB.
3. Copy the folder containing `main.lua` into KOReader's plugins directory (`.adds/koreader/plugins/` on Kobo). Name the copied folder `notionkosync.koplugin`. When you update, first save your filled-in `config.lua`, then put it back after copying. Delete an older `NotionSync.koplugin` folder: with both there, KOReader can load the old files.
4. On the device, open the supplied `notionkosync.koplugin/config.lua`. Replace the placeholders inside the quotes with your Notion integration key (`api_key`) and the three database IDs (`books_db_id`, `reading_list_db_id`, `highlights_db_id`). Save the file. Never fill it in inside a git clone or commit it: git tracks this file, so `.gitignore` does not protect your key.
5. Restart KOReader.

## How this repo works

- `AGENTS.md`: the rules for coding agents (`CLAUDE.md` points to it).
- `docs/`: what the project is (`PRODUCT.md`), the plan (`ROADMAP.md`), past choices (`DECISIONS.md`) and where things stand (`chats/NEXT.md`).
- `TODO.md`: small open tasks, most important first.
- `scripts/checks.sh`: run it before every commit. It checks that each Lua file parses and runs the offline tests of `notion.lua` and the sync flow in `main.lua` (`tests/`). Nothing runs inside KOReader.
