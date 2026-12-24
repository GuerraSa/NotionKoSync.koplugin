# TODO

Small open items: bugs and requests that aren't in a phase of `docs/ROADMAP.md` yet, most important first. `aihub workflow --auto` does the first unchecked one, so each is a task an agent can finish alone: a short line, with where in the code and "Done when:" indented below it. What waits on the owner goes in `docs/chats/NEXT.md` instead.

- [ ] Stop sending highlights twice for books with more than 100
  Where: notion.lua:108-120. `fetch_existing_highlights` reads only the first page of Notion's answer (100 rows at most), and returns an empty list when the request fails. Highlights past the first 100, or all of them after a failed request, look new and are added again on the next sync. Read in the code, not reproduced.
  Done when: it follows `has_more` and `next_cursor` to the end, `M.sync` sends nothing when the list can't be read, and a test with a fake `request` covers both.
- [ ] Say so when the sync fails
  Where: notion.lua:93-106 and 141-146, main.lua:153-157. The result of the progress update is thrown away, and highlights Notion refuses are not counted. With a wrong property name the reader sees "Synced 0. Skipped 0" or no hint at all.
  Done when: the last message says when the progress update failed and how many highlights failed.
- [ ] Make the README's Notion setup match the code
  Where: README.md, "Notion Database Setup". The code writes the page to `Current Page` (notion.lua:100), but the README says `Progress`, so a database made from the README refuses the update. The highlights database is called optional and not described, but every sync uses it, with `Annotation` (title), `Book` (relation) and `Page` (number) (notion.lua:108-139). The README also names a `NotionSync.koplugin` folder that isn't in the repo.
  Done when: every property the code uses is in the README with its type, no other is, and the folder name is right.
- [ ] Rename `_meta..lua` to `_meta.lua`
  Where: _meta..lua (two dots). KOReader looks for `_meta.lua` in a plugin's folder, so this file is never read and the plugin's full name and description aren't used. Its `name` (`NotionKoSync`) also differs from the one in main.lua:9 (`notionkosync`), which starts to matter once the file is read. Nothing in this repo loads the file by its present name. Not tried on a device.
  Done when: the file is `_meta.lua`, both names are `notionkosync`, and `scripts/checks.sh` passes.
- [ ] Send the sync time with its time zone
  Where: notion.lua:94-96. The time is always UTC minus 8 hours, sent without a zone. It is wrong for anyone elsewhere, and one hour off in summer where clocks change.
  Done when: `Last Synced` is sent as UTC with a `Z`, with a test for the format.
- [ ] Cut long highlights without breaking a letter
  Where: notion.lua:127. `string.sub` cuts at 1999 bytes, not letters. In a longer highlight with accents or curly quotes the cut can fall inside one, which leaves invalid text for Notion. Read in the code, not reproduced.
  Done when: the cut falls between letters, with a test that has a two-byte letter at the limit.
