# History

What was merged or built, one paragraph each, newest first: pull request, DECISIONS numbers, and how it was checked. `NEXT.md` stays short by moving its finished items here.

**Plugin metadata file (2026-12-30):** `_meta..lua` is now `_meta.lua`, the name KOReader looks for, and its `name` is `notionkosync`, as in `main.lua`. Not tried on a device.

**First offline tests (2026-12-29, #4):** `tests/notion_test.lua` checks what `notion.lua` asks Notion for books, sessions, progress and highlights, with a fake network (DECISIONS #14). `scripts/checks.sh` runs it with Fengari. No plugin code changed. Checked by changing a property name and the length limit in `notion.lua`: the test failed each time.

**The project template, added to an existing project (2026-12-24, #1):** AGENTS.md, the agents, the docs, TODO.md, `scripts/checks.sh` and `checks.yml` (DECISIONS #1 to #9). No GitLab or own-runner files. Checked with `scripts/checks.sh`, which here only parses the files.

**Before the template (2026-03-06 to 2026-03-07):** the first version, the rename, `config.lua` with placeholders and the change from `Progress` to `Current Page` on the first day; a longer README on the second. See `git log`.
