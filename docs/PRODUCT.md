# NotionKoSync

## What it is

A plugin for KOReader (the e-book reader app) that sends a book's highlights and reading progress to Notion. Books, reading sessions and highlights are separate Notion databases, so reading a book again starts a new session without a second copy of the book.

## Who uses it

- The owner, on their e-reader. The repo is public, so others can install it with their own Notion databases.

## In scope

- Started by hand from KOReader's Tools menu, for the open book.
- Find the book in Notion by its title, then the owner picks it or creates it; the same for the reading session. The choice is remembered per book and can be reset.
- Send the current page, total pages and time of the sync to the session.
- Send highlights that aren't in Notion yet, linked to the book.

## Out of scope (for now)

Things an agent must not build without asking, even if they seem useful.

- Syncing from Notion back to the e-reader.
- Changing or deleting highlights already in Notion.
- Automatic sync in the background.
- Services other than Notion.
