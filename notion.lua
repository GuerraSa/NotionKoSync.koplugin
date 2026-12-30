local M = {}

local function request(method, url, payload, api_key)
    local json = require("json")
    local https = require("ssl.https")
    local ltn12 = require("ltn12")
    local response_body = {}
    local req_body = payload and json.encode(payload) or ""
    local headers = {
        ["Authorization"] = "Bearer " .. api_key,
        ["Notion-Version"] = "2022-06-28",
        ["Content-Type"] = "application/json",
        ["Content-Length"] = tostring(#req_body)
    }
    local res, code = https.request({
        url = url, method = method, headers = headers,
        source = ltn12.source.string(req_body),
        sink = ltn12.sink.table(response_body)
    })
    if not res then return "Network Error", 500 end
    return table.concat(response_body), tonumber(code) or 500
end

-- NEW: fetch_books now takes a 'search_title' parameter
function M.fetch_books(api_key, books_db_id, search_title)
    local json = require("json")
    local payload = {
        filter = {
            property = "Name", -- Ensure your Title property in the Books DB is named "Name"
            rich_text = {
                contains = search_title
            }
        }
    }
    
    local res, code = request("POST", "https://api.notion.com/v1/databases/" .. books_db_id .. "/query", payload, api_key)
    if code ~= 200 then return false, "Fetch failed (Code " .. code .. ")" end
    
    local data = json.decode(res)
    local books = {}
    for _, page in ipairs(data.results or {}) do
        local title = "Untitled"
        for k, v in pairs(page.properties) do
            if v.type == "title" and v.title[1] then title = v.title[1].text.content end
        end
        table.insert(books, { id = page.id, title = title })
    end
    return true, books
end

function M.create_book(api_key, books_db_id, title)
    local json = require("json")
    local payload = { parent = { database_id = books_db_id }, properties = { ["Name"] = { title = {{ text = { content = title } }} } } }
    local res, code = request("POST", "https://api.notion.com/v1/pages", payload, api_key)
    if code == 200 then return true, json.decode(res).id end
    return false, "Create failed"
end

function M.fetch_reading_logs(api_key, reading_list_db_id, book_id)
    local json = require("json")
    local payload = {
        filter = { property = "Title", relation = { contains = book_id } },
        sorts = { { timestamp = "last_edited_time", direction = "descending" } }
    }
    local res, code = request("POST", "https://api.notion.com/v1/databases/" .. reading_list_db_id .. "/query", payload, api_key)
    if code ~= 200 then return false, "Log fetch failed" end
    local data = json.decode(res)
    local logs = {}
    for _, page in ipairs(data.results or {}) do
        local title = "Log Entry"
        for k, v in pairs(page.properties) do
            if v.type == "title" and v.title[1] then title = v.title[1].text.content end
        end
        table.insert(logs, { id = page.id, title = title })
    end
    return true, logs
end

function M.create_reading_log(api_key, reading_list_db_id, book_id, log_title)
    local json = require("json")
    local payload = {
        parent = { database_id = reading_list_db_id },
        properties = {
            ["Name"] = { title = {{ text = { content = log_title } }} },
            ["Title"] = { relation = {{ id = book_id }} }
        }
    }
    local res, code = request("POST", "https://api.notion.com/v1/pages", payload, api_key)
    if code == 200 then return true, json.decode(res).id end
    return false, "Log create failed"
end

function M.update_progress(api_key, log_id, current_page, total_pages)
    local utc_now = os.time(os.date("!*t"))
    local vancouver_time = utc_now - (8 * 3600) 
    local time_str = os.date("%Y-%m-%dT%H:%M:%S", vancouver_time)
    
    local payload = { 
        properties = { 
            ["Current Page"] = current_page and { number = current_page },
            ["Total Pages"] = total_pages and { number = total_pages },
            ["Last Synced"] = { date = { start = time_str } }
        } 
    }
    local _, code = request("PATCH", "https://api.notion.com/v1/pages/" .. log_id, payload, api_key)
    return code == 200
end

local function check_array(items)
    assert(type(items) == "table")
    local count = 0
    for key in pairs(items) do
        count = count + 1
        assert(type(key) == "number" and key >= 1 and key <= #items and key % 1 == 0)
    end
    assert(count == #items)
end

local function read_highlight_page(body, existing)
    local data = require("json").decode(body)
    assert(type(data.has_more) == "boolean")
    check_array(data.results)
    for _, page in ipairs(data.results) do
        local title = page.properties.Annotation.title
        check_array(title)
        local parts = {}
        for i, piece in ipairs(title) do
            local content = piece.plain_text or piece.text.content
            assert(type(content) == "string")
            parts[i] = content
        end
        existing[table.concat(parts)] = true
    end
    return data
end

local function fetch_existing_highlights(api_key, highlights_db_id, relation_id)
    local existing, seen = {}, {}
    local url = "https://api.notion.com/v1/databases/" .. highlights_db_id .. "/query"
    local filter = { property = "Book", relation = { contains = relation_id } }
    local cursor
    while true do
        local payload = { filter = filter, start_cursor = cursor }
        local res, code = request("POST", url, payload, api_key)
        if code ~= 200 then return nil, "Highlight fetch failed (Code " .. code .. ")" end
        local ok, data = pcall(read_highlight_page, res, existing)
        if not ok then return nil, "Could not read existing highlights" end
        if not data.has_more then return existing end
        cursor = data.next_cursor
        if type(cursor) ~= "string" or not cursor:find("%S") or seen[cursor] then
            return nil, "Invalid cursor while fetching highlights"
        end
        seen[cursor] = true
    end
end

function M.sync(annotations, api_key, highlights_db_id, relation_id)
    local synced, skipped, failed, failed_texts = 0, 0, 0, {}
    local existing, err = fetch_existing_highlights(api_key, highlights_db_id, relation_id)
    if not existing then return false, err .. "\nSynced 0. Skipped 0. Failed 0" end
    for _, ann in ipairs(annotations) do
        if ann.text and ann.text ~= "" then
            local txt = string.sub(ann.text, 1, 1999)
            if not existing[txt] then
                local payload = {
                    parent = { database_id = highlights_db_id },
                    properties = {
                        ["Annotation"] = { title = {{ text = { content = txt } }} },
                        ["Book"] = { relation = {{ id = relation_id }} }
                    }
                }
                local raw_p = ann.page or ann.pagenum or (ann.pos0 and ann.pos0.page)
                if type(raw_p) == "string" then raw_p = tonumber(raw_p:match("^%d+$")) end
                if type(raw_p) == "number" and raw_p >= 0 and raw_p % 1 == 0 then
                    payload.properties["Page"] = { number = raw_p }
                end
                local _, code = request("POST", "https://api.notion.com/v1/pages", payload, api_key)
                if code == 200 then
                    existing[txt] = true
                    failed_texts[txt] = nil -- the same passage again: it is in Notion now
                    synced = synced + 1
                else
                    failed_texts[txt] = true
                end
            else skipped = skipped + 1 end
        end
    end
    for _ in pairs(failed_texts) do failed = failed + 1 end
    return failed == 0, string.format("Synced %d. Skipped %d. Failed %d", synced, skipped, failed)
end

return M