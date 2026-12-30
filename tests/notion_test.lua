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
    return { code = 200, body = { results = { ... }, has_more = false } }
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
eq(message, "Synced 1. Skipped 1. Failed 0", "sync: message")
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
eq(message, "Synced 0. Skipped 2. Failed 0", "second sync: message")
eq(#sent, 1, "second sync: requests")

-- Highlights: a long one is stored cut to 1999, and still recognized
reply(rows(row("hl-1", "Annotation", string.rep("a", 1999))))
_, message = notion.sync({ { text = string.rep("a", 2500), page = 1 } }, "test-key", "highlights-db", "book-1")
eq(message, "Synced 0. Skipped 1. Failed 0", "long highlight: message")
eq(#sent, 1, "long highlight: requests")

-- Highlights: one with no page is sent without Page
reply(rows(), { code = 200 })
_, message = notion.sync({ { text = "No page" } }, "test-key", "highlights-db", "book-1")
eq(message, "Synced 1. Skipped 0. Failed 0", "no page: message")
eq(#sent, 2, "no page: requests")
eq(sent[2].body.properties["Annotation"].title[1].text.content, "No page", "no page: Annotation")
eq(sent[2].body.properties["Page"], nil, "no page: Page")

-- The matching row is beyond the first 100.
local first = rows()
for i = 1, 100 do
    first.body.results[i] = row(i, "Annotation", "Item " .. i)
end
first.body.has_more, first.body.next_cursor = true, "more"
local function sync(items)
    return notion.sync(items, "test-key", "highlights-db", "book-1")
end
reply(first, rows(row(101, "Annotation", "Later")))
ok, message = sync({ { text = "Later" }, { text = "Item 1" } })
eq(ok, true, "paginated sync")
eq(message, "Synced 0. Skipped 2. Failed 0", "both pages")
eq(#sent, 2, "queries only")
asked(2, "POST", "databases/highlights-db/query", "next page")
eq(sent[1].body.start_cursor, nil, "first cursor")
eq(sent[2].body.start_cursor, "more", "next cursor")
eq(sent[2].body.filter.property, "Book", "next filter")
eq(sent[2].body.filter.relation.contains, "book-1", "next book")

local function unreadable(...)
    reply(...)
    local success, reason = sync({ { text = "New" } })
    eq(success, false, "unreadable highlights")
    eq(type(reason) == "string" and #reason > 0, true, "fetch error message")
    eq(#sent, select("#", ...), "query count")
    for i = 1, #sent do
        asked(i, "POST", "databases/highlights-db/query", "no creation")
    end
end
unreadable({ offline = true })
unreadable(first, { code = 500 })
unreadable({ code = 200, body = { has_more = false } })
unreadable({ code = 200, body = { results = {}, has_more = true } })
unreadable(first, first)
unreadable({ code = 200, body = { results = { unexpected = true }, has_more = false } })
unreadable(rows(row(1, "Wrong", "Missing annotation")))

local split = row(1, "Annotation", "Two ")
split.properties.Annotation.title[2] = { plain_text = "parts" }
reply(rows(split))
_, message = sync({ { text = "Two parts" } })
eq(message, "Synced 0. Skipped 1. Failed 0", "split title")

local repeated = { { text = "Same", page = 1 }, { text = "Same", page = 2 } }
reply(rows(), { code = 200 })
_, message = sync(repeated)
eq(message, "Synced 1. Skipped 1. Failed 0", "repeated text")
eq(#sent, 2, "one creation")
reply(rows(), { code = 400 }, { code = 200 })
ok, message = sync(repeated)
eq(ok, true, "a retry that worked is no failure")
eq(message, "Synced 1. Skipped 0. Failed 0", "failed creation can be retried")
reply(rows(), { code = 400 }, { code = 400 })
ok, message = sync(repeated)
eq(ok, false, "failed passage reported")
eq(message, "Synced 0. Skipped 0. Failed 1", "one passage is one failure")

print("notion.lua: all offline tests passed")
local function widget(_, value) return value end
local shown
package.loaded["ui/widget/container/widgetcontainer"] = { extend = widget }
package.loaded["ui/widget/menu"] = { new = widget }
package.loaded["ui/widget/infomessage"] = { new = widget }
package.loaded["ui/uimanager"] = {
    show = function(_, item) shown = item end,
    scheduleIn = function(_, delay, callback) callback() end,
}
package.loaded.gettext = function(text) return text end
package.loaded.util = { partialMD5 = function() return "fake" end, trim = function(s) return s end }
package.loaded.config = { api_key = "test-key", books_db_id = "books-db",
    reading_list_db_id = "logs-db", highlights_db_id = "highlights-db" }
package.loaded.notion = notion
local settings = {}
package.loaded["frontend/docsettings"] = { open = function() return settings end }
local plugin = dofile("main.lua")

local function checkResult(expected, ...)
    reply(...)
    local items = { { text = "Old" }, { text = "New" }, { text = "More" } }
    plugin:executeFinalSync(package.loaded.config, notion, "book-1", "log-1", items, 2, 10)
    eq(shown.text, expected, "final sync message")
    eq(#answers, 0, "all expected requests made")
end

local success, failure = { code = 200 }, { code = 400 }
local old = rows(row("hl-1", "Annotation", "Old"))
checkResult("Synced 2. Skipped 1. Failed 0", success, old, success, success)
checkResult("Synced 1. Skipped 1. Failed 1", success, old, failure, success)
checkResult("Progress update failed.\nSynced 2. Skipped 1. Failed 0", failure, old, success, success)
checkResult("Progress update failed.\nSynced 0. Skipped 0. Failed 3",
    { offline = true }, rows(), failure, failure, failure)
checkResult("Progress update failed.\nHighlight fetch failed (Code 400)\nSynced 0. Skipped 0. Failed 0",
    failure, failure)
checkResult("Could not read existing highlights\nSynced 0. Skipped 0. Failed 0", success, success)

local function checkPages(name, percent, total, paging, expected, choice)
    settings.readSetting = function(_, key)
        if key == "percent_finished" then return percent end
        if key == "annotations" then return { { text = "Example" } } end
    end
    plugin.ui = { paging = paging, document = {
        file = "sample.pdf", getPageCount = function() return total end,
        getProps = function() return { title = "Sample" } end,
    } }
    G_reader_settings = {
        readSetting = function(_, key)
            if not choice then return key:match("not_book") and "book-1" or "log-1" end
        end,
        saveSetting = function() end,
    }
    local ok = { code = 200 }
    if choice then
        reply(rows(row("book-1", "Name", "Sample")), rows(row("log-1", "Name", "Session")), ok, rows(), ok)
        if choice == 1 then
            table.insert(answers, 2, { code = 200, body = { id = "book-1" } })
            table.insert(answers, 4, { code = 200, body = { id = "log-1" } })
        end
    else
        reply(ok, rows(), ok)
    end
    plugin:runSync()
    if choice then
        shown.item_table[choice].callback()
        shown.item_table[choice].callback()
    end
    asked(#sent - 2, "PATCH", "pages/log-1", name)
    local props = sent[#sent - 2].body.properties
    eq(type(props["Last Synced"].date.start), "string", name)
    local function checkField(field, value)
        local property = props[field]
        if value == nil then eq(property, nil, name .. field)
        else eq(property.number, value, name .. field) end
        eq(shown.text:find(field, 1, true) ~= nil, value == nil, name .. " warning " .. field)
    end
    checkField("Current Page", expected)
    checkField("Total Pages", total)
    eq(shown.text:match("^Synced 1. Skipped 0. Failed 0") ~= nil, true, name)
end

checkPages("unknown current", nil, 100, {}, nil)
checkPages("unknown total", 0.5, nil, { current_page = 8 }, 8)
checkPages("create both", nil, nil, nil, nil, 1)
checkPages("link both", nil, nil, nil, nil, 2)
checkPages("zero", 0, 0, { current_page = 8 }, 0)
checkPages("round", 0.57, 100, nil, 57)
checkPages("first page", 0.001, 100, nil, 1)

local function checkHighlight(page, expected)
    reply(rows(), { code = 200 })
    notion.sync({ { text = "Example", page = page } }, "test-key", "highlights-db", "book-1")
    local property = sent[2].body.properties.Page
    if expected == nil then eq(property, nil, tostring(page))
    else eq(property.number, expected, tostring(page)) end
end
checkHighlight("/body/DocFragment[12]/p[3].4", nil)
checkHighlight(1.5, nil)
checkHighlight("42", 42)
checkHighlight(0, 0)

print("All offline tests passed")
