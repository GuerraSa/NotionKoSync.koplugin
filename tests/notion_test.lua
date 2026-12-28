-- Offline tests for notion.lua. Never calls Notion: ssl.https is fake.
-- Run it with scripts/checks.sh. A failure is an uncaught error; Fengari exits 0 on one unless run through -e.
local values = {} -- the fake json hands out a string per table and looks it up again
local json = {
    encode = function(v) values[#values + 1] = v; return "json" .. #values end,
    decode = function(s) return values[tonumber(s:match("^json(%d+)$"))] end,
}
local answers, sent -- answers: what Notion replies, in order; sent: what the plugin asked
package.loaded["json"] = json
package.loaded["ltn12"] = {
    source = { string = function(s) return function() return s end end },
    sink = { table = function(t) return function(chunk) t[#t + 1] = chunk; return 1 end end },
}
package.loaded["ssl.https"] = { request = function(req)
    sent[#sent + 1] = { method = req.method, url = req.url, headers = req.headers, body = json.decode(req.source()) }
    local answer = table.remove(answers, 1)
    if not answer then error("unexpected request: " .. req.method .. " " .. req.url) end
    if answer.offline then return nil, "connection refused" end
    req.sink(json.encode(answer.body or {}))
    return 1, answer.code
end }
local notion = dofile("notion.lua")

local API = "https://api.notion.com/v1/"

local function eq(got, want, what)
    if got ~= want then
        error(what .. ": got " .. tostring(got) .. ", want " .. tostring(want), 2)
    end
end

local function reply(...)
    answers, sent = { ... }, {}
end

local function asked(n, method, path, what)
    eq(sent[n].method, method, what .. ": method")
    eq(sent[n].url, API .. path, what .. ": url")
    eq(sent[n].headers["Authorization"], "Bearer test-key", what .. ": key")
end

-- A row as Notion returns it, with its title in the property `name`. No title: the title is empty.
local function row(id, name, title)
    return { id = id, properties = {
        [name] = { type = "title", title = { title and { text = { content = title } } } },
        ["Other"] = { type = "number", number = 1 },
    } }
end

local function rows(...)
    return { code = 200, body = { results = { ... } } }
end

-- Books: fetch_books
reply(rows(row("book-1", "Name", "Made-up Book"), row("book-2", "Name")))
local ok, books = notion.fetch_books("test-key", "books-db", "Made-up")
eq(ok, true, "fetch_books")
eq(#sent, 1, "fetch_books: requests")
asked(1, "POST", "databases/books-db/query", "fetch_books")
eq(sent[1].body.filter.property, "Name", "fetch_books: filter property")
eq(sent[1].body.filter.rich_text.contains, "Made-up", "fetch_books: search title")
eq(#books, 2, "fetch_books: books")
eq(books[1].id, "book-1", "fetch_books: first id")
eq(books[1].title, "Made-up Book", "fetch_books: first title")
eq(books[2].id, "book-2", "fetch_books: second id")
eq(books[2].title, "Untitled", "fetch_books: empty title")

reply({ code = 400 })
eq(notion.fetch_books("test-key", "books-db", "Made-up"), false, "fetch_books refused")
eq(#sent, 1, "fetch_books refused: requests")

reply({ offline = true })
eq(notion.fetch_books("test-key", "books-db", "Made-up"), false, "fetch_books offline")
eq(#sent, 1, "fetch_books offline: requests")

-- Books: create_book
reply({ code = 200, body = { id = "book-3" } })
local created, book_id = notion.create_book("test-key", "books-db", "New Book")
eq(created, true, "create_book")
eq(book_id, "book-3", "create_book: id")
eq(#sent, 1, "create_book: requests")
asked(1, "POST", "pages", "create_book")
eq(sent[1].body.parent.database_id, "books-db", "create_book: database")
eq(sent[1].body.properties["Name"].title[1].text.content, "New Book", "create_book: Name")

reply({ code = 400 })
eq(notion.create_book("test-key", "books-db", "New Book"), false, "create_book refused")
eq(#sent, 1, "create_book refused: requests")

-- Sessions: fetch_reading_logs
reply(rows(row("log-1", "Name", "First read"), row("log-2", "Name", "Second read")))
local logs_ok, logs = notion.fetch_reading_logs("test-key", "logs-db", "book-1")
eq(logs_ok, true, "fetch_reading_logs")
eq(#sent, 1, "fetch_reading_logs: requests")
asked(1, "POST", "databases/logs-db/query", "fetch_reading_logs")
eq(sent[1].body.filter.property, "Title", "fetch_reading_logs: filter property")
eq(sent[1].body.filter.relation.contains, "book-1", "fetch_reading_logs: book")
eq(#logs, 2, "fetch_reading_logs: logs")
eq(logs[1].id, "log-1", "fetch_reading_logs: first id")
eq(logs[1].title, "First read", "fetch_reading_logs: first title")
eq(logs[2].id, "log-2", "fetch_reading_logs: second id")
eq(logs[2].title, "Second read", "fetch_reading_logs: second title")

reply({ code = 400 })
eq(notion.fetch_reading_logs("test-key", "logs-db", "book-1"), false, "fetch_reading_logs refused")
eq(#sent, 1, "fetch_reading_logs refused: requests")

-- Sessions: create_reading_log
reply({ code = 200, body = { id = "log-3" } })
local log_ok, log_id = notion.create_reading_log("test-key", "logs-db", "book-1", "Third read")
eq(log_ok, true, "create_reading_log")
eq(log_id, "log-3", "create_reading_log: id")
eq(#sent, 1, "create_reading_log: requests")
asked(1, "POST", "pages", "create_reading_log")
eq(sent[1].body.parent.database_id, "logs-db", "create_reading_log: database")
eq(sent[1].body.properties["Name"].title[1].text.content, "Third read", "create_reading_log: Name")
eq(sent[1].body.properties["Title"].relation[1].id, "book-1", "create_reading_log: Title")

reply({ code = 400 })
eq(notion.create_reading_log("test-key", "logs-db", "book-1", "Third read"), false, "create_reading_log refused")
eq(#sent, 1, "create_reading_log refused: requests")

-- Progress: update_progress
reply({ code = 200 })
notion.update_progress("test-key", "log-1", 42, 300)
eq(#sent, 1, "update_progress: requests")
asked(1, "PATCH", "pages/log-1", "update_progress")
local progress = sent[1].body.properties
eq(progress["Current Page"].number, 42, "update_progress: Current Page")
eq(progress["Total Pages"].number, 300, "update_progress: Total Pages")
local synced_at = progress["Last Synced"].date.start
if not synced_at:match("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d") then
    error("update_progress: Last Synced is " .. synced_at)
end

-- Highlights: only the new one is sent. Empty ones are neither sent nor counted.
local annotations = { { text = "Old", page = 3 }, { text = "New", page = 12 }, { text = "", page = 13 }, { page = 14 } }
reply(rows(row("hl-1", "Annotation", "Old")), { code = 200 })
local _, message = notion.sync(annotations, "test-key", "highlights-db", "book-1")
eq(message, "Synced 1. Skipped 1", "sync: message")
eq(#sent, 2, "sync: requests")
asked(1, "POST", "databases/highlights-db/query", "sync: query")
eq(sent[1].body.filter.property, "Book", "sync: filter property")
eq(sent[1].body.filter.relation.contains, "book-1", "sync: filter book")
asked(2, "POST", "pages", "sync: create")
eq(sent[2].body.parent.database_id, "highlights-db", "sync: database")
eq(sent[2].body.properties["Annotation"].title[1].text.content, "New", "sync: Annotation")
eq(sent[2].body.properties["Book"].relation[1].id, "book-1", "sync: Book")
eq(sent[2].body.properties["Page"].number, 12, "sync: Page")

-- Highlights: a second sync sends nothing
reply(rows(row("hl-1", "Annotation", "Old"), row("hl-2", "Annotation", "New")))
_, message = notion.sync(annotations, "test-key", "highlights-db", "book-1")
eq(message, "Synced 0. Skipped 2", "second sync: message")
eq(#sent, 1, "second sync: requests")

-- Highlights: a long one is stored cut to 1999, and still recognized
reply(rows(row("hl-1", "Annotation", string.rep("a", 1999))))
_, message = notion.sync({ { text = string.rep("a", 2500), page = 1 } }, "test-key", "highlights-db", "book-1")
eq(message, "Synced 0. Skipped 1", "long highlight: message")
eq(#sent, 1, "long highlight: requests")

-- Highlights: one with no page is sent without Page
reply(rows(), { code = 200 })
_, message = notion.sync({ { text = "No page" } }, "test-key", "highlights-db", "book-1")
eq(message, "Synced 1. Skipped 0", "no page: message")
eq(#sent, 2, "no page: requests")
eq(sent[2].body.properties["Annotation"].title[1].text.content, "No page", "no page: Annotation")
eq(sent[2].body.properties["Page"], nil, "no page: Page")

print("notion.lua: all offline tests passed")
