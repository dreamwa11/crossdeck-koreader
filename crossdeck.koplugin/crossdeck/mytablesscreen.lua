--[[--
The Oracle's screens for My tables, as CrossDeck draws them: the oracle on My
tables (the last roll in a card, then every table by its file, a tap away),
the list of oracles (which one to use, and which show at all), and what needs
a look in the table files.
--]]--

local Folder = require("crossdeck/folder")
local MyTables = require("crossdeck/mytables")
local UI = require("crossdeck/ui")
local UIManager = require("ui/uimanager")

local Screens = {}

--- The folder the tables are in.
function Screens.dir() return Folder.inHome("tables") end

--- Reads every table in the folder.
function Screens.read()
    local lib = MyTables.newLibrary()
    local dir = Screens.dir()
    for i, name in ipairs(Folder.files(dir, MyTables.EXAMPLE_NAME, MyTables.EXAMPLE)) do
        -- One more than fit, so the library can say that there are too many.
        if i > MyTables.MAX_FILES + 1 then break end
        MyTables.scan(lib, name, Folder.read(dir .. "/" .. name, MyTables.FILE_BYTES + 1))
    end
    return lib
end

-- ---- the oracle on My tables -----------------------------------------------------

-- The last roll: its table, the first sentence as large as leaves room for the
-- rest, the rest, and the dice.
local PAIRS = {
    { UI.DISPLAY, UI.BUTTON }, { UI.DISPLAY, UI.TILE }, { UI.UI, UI.BUTTON }, { UI.UI, UI.TILE },
    { UI.BUTTON, UI.BUTTON }, { UI.BUTTON, UI.TILE }, { UI.TILE, UI.TILE },
}

local function rollCard(c, x, y, w, h, last, anyTables)
    c:fill(x, y, w, h, UI.WHITE, 14)
    c:stroke(x, y, w, h, 2, UI.BLACK, 14)
    local ix, iw = x + 16, w - 32
    if not last then
        local words = anyTables and "Tap a table to roll on it." or "Put .txt files in " .. Screens.dir() .. "."
        local th = c:para(ix, 0, iw, nil, words, UI.UI, { align = "center", bold = true, measure = true })
        c:para(ix, y + (h - th) / 2, iw, nil, words, UI.UI, { align = "center", bold = true })
        return
    end
    local t, b = MyTables.title(last), MyTables.body(last)
    c:text(ix, y + 10, iw, 22, last.table, UI.TILE, { align = "left", color = UI.GREY })
    local top = y + 34
    local room = y + h - 34 - top
    local function height(text, size, bold)
        return text == "" and 0 or c:para(ix, 0, iw, nil, text, size, { bold = bold, measure = true })
    end
    local whole = (b ~= "" and last.text ~= "") and last.text or t
    -- The first pair of sizes that shows it all; the smallest, cut, if none do.
    local ts, bs = UI.TILE, UI.TILE
    for _, pair in ipairs(PAIRS) do
        -- The largest is for a line, not for a paragraph.
        if pair[1] ~= UI.DISPLAY or c:textWidth(t, UI.DISPLAY) <= iw then
            -- In one size there is no first sentence to set apart: all of it runs on.
            local need = pair[1] == pair[2] and height(whole, pair[1])
                or height(t, pair[1], true) + height(b, pair[2])
            if need <= room then
                ts, bs = pair[1], pair[2]
                break
            end
        end
    end
    if ts == bs then
        c:para(ix, top, iw, room, whole, ts)
    else
        local th = height(t, ts, true)
        c:para(ix, top, iw, room, t, ts, { bold = true })
        if b ~= "" then c:para(ix, top + th, iw, room - th, b, bs) end
    end
    c:text(ix, y + h - 30, iw, 22, MyTables.meta(last), UI.TILE, { align = "left", color = UI.GREY, regular = true })
end

local ROW, STEP, FILE_ROW = 44, 51, 24

-- Lays the tables out by file, a heading over each file's and again at the top
-- of a page. Returns the pages, each a list of { kind, index, y }, and the
-- page with table `last` on it.
local function layTables(lib, top, bottom, last)
    local pages, page, lastPage = {}, {}, 1
    local y, file = top, nil
    local function put(kind, index, h)
        table.insert(page, { kind = kind, index = index, y = y })
        y = y + h
    end
    if lib.problems > 0 then put("look", 0, STEP) end
    for i, t in ipairs(lib.table) do
        if y + (t.file ~= file and FILE_ROW or 0) + ROW > bottom then
            table.insert(pages, page)
            page, y, file = {}, top, nil
        end
        if t.file ~= file then
            file = t.file
            put("file", file, FILE_ROW)
        end
        if i == last then lastPage = #pages + 1 end
        put("table", i, STEP)
    end
    table.insert(pages, page)
    return pages, lastPage
end

--- Draws the oracle on My tables. `s` is the Oracle's screen, with its
-- library, its page (nil for the one with the table rolled last) and what the
-- keys do.
function Screens.draw(s, c)
    local lib, o, rolls = s.library, s.state.options, s.state.rolls
    local m, W = UI.MARGIN, c.W
    local cw = W - 2 * m
    UI.header(c, "ORACLE", nil, { "MY TABLES", function() s:openOracles() end })
    local last = MyTables.find(lib, o.file, o.table)
    local barY = UI.bottomBar(c, "LOG", function() s:openLog() end, "AGAIN", function() s:again() end, last ~= nil)
    local cardTop = UI.HEADER_H + 12
    local cardH = 150 + 22 * math.max(0, math.min(1, (c.H - 640) / 160))
    rollCard(c, m, cardTop, cw, cardH, rolls[#rolls], #lib.table > 0)
    local top = cardTop + cardH + 10
    -- The whole height when one page holds them, else room for the pager.
    local pages, lastPage = layTables(lib, top, barY - 4, last)
    s.pages = 1
    local shown = 1
    if #pages > 1 then
        local pagerY = barY - 48
        pages, lastPage = layTables(lib, top, pagerY - 3, last)
        shown = math.max(1, math.min(s.tablePage or lastPage, #pages))
        s.pages = #pages
        UI.key(c, m, pagerY, 60, 42, "<", false, function() s:turnPage(-1) end)
        c:text(m + 68, pagerY, cw - 136, 42, "PAGE " .. shown .. " OF " .. #pages, UI.BUTTON)
        UI.key(c, W - m - 60, pagerY, 60, 42, ">", false, function() s:turnPage(1) end)
    end
    s.shownPage = shown
    for _, item in ipairs(pages[shown]) do
        if item.kind == "file" then
            UI.label(c, item.y, MyTables.shownFile(lib.file[item.index]))
        else
            local on, left, right = false, nil, ">"
            if item.kind == "table" then
                local t = lib.table[item.index]
                on, left, right = item.index == last, t.name, MyTables.dieName(t)
            else
                left = lib.problems == 1 and "1 thing to check in your files"
                    or lib.problems .. " things to check in your files"
            end
            local ink = on and UI.WHITE or UI.BLACK
            c:fill(m, item.y, cw, ROW, on and UI.BLACK or UI.WHITE, 10)
            c:stroke(m, item.y, cw, ROW, 2, UI.BLACK, 10)
            local rw = c:textWidth(right, UI.BUTTON) + 2
            c:text(W - m - 14 - rw, item.y, rw, ROW, right, UI.BUTTON, { color = ink })
            local room = cw - 28 - rw - 12
            c:text(m + 14, item.y, room, ROW, left, c:fit(left, room, { UI.BUTTON, UI.TILE }),
                { align = "left", color = ink })
            c:hot(m, item.y, cw, ROW, function()
                if item.kind == "table" then s:rollOn(item.index) else s:openCheck() end
            end)
            if not last and not c.defaultFocus and item.kind == "table" then
                c.defaultFocus = { x = m, y = item.y }
            end
        end
    end
end

-- ---- the list of oracles -----------------------------------------------------------

local NAMES = {
    { "Fantasy", "Ironsworn and Delve" }, { "Sci-Fi", "Starforged" }, { "Mystery", "Small-town mystery" },
    { "One Page Solo Engine", "A whole GM on one page" }, { "Recluse", "White die against black die" },
    { "Mythic GME 2e", "Fate Chart, chaos, scenes, events" }, { "My tables" },
}

local function many(n, word) return n .. " " .. word .. (n == 1 and "" or "s") end

local Oracles = UI.Canvas:extend{ name = "crossdeck_oracles" }
Screens.Oracles = Oracles

function Oracles:draw(c)
    local s, o = self.parent, self.state.options
    local m, W = UI.MARGIN, c.W
    UI.header(c, "ORACLES")
    local barY = UI.bottomBar(c, "LOG", function()
        UIManager:close(self)
        s:openLog()
    end, "DONE", function() self:onClose() end, true)
    local gap, keyW = 6, 80
    local top, note = UI.HEADER_H + 10, 66
    local count = #NAMES
    local h = math.min(72, (barY - note - top - (count - 1) * gap) / count)
    local now = s:current()
    for i, name in ipairs(NAMES) do
        local y = top + (i - 1) * (h + gap)
        local w = W - 2 * m - keyW - 8
        local sub = name[2] or many(#s.library.table, "table") .. " in " .. many(#s.library.file, "file")
        c:fill(m, y, w, h, UI.WHITE, 10)
        c:stroke(m, y, w, h, i == now and 4 or 2, UI.BLACK, 10)
        c:text(m + 16, y + h * 0.06, w - 32, h * 0.52, name[1], UI.UI, { align = "left" })
        c:text(m + 16, y + h * 0.56, w - 32, h * 0.36, sub, UI.TILE, { align = "left", regular = true })
        c:hot(m, y, w, h, function()
            s:pickOracle(i)
            self:onClose()
        end)
        local on = MyTables.shows(o, i)
        UI.key(c, W - m - keyW, y, keyW, h, on and "ON" or "OFF", on, function()
            if s:showOracle(i) then self:refresh() end
        end)
        if i == now then c.defaultFocus = { x = m, y = y } end
    end
    local noteY = top + count * (h + gap)
    c:para(m, noteY, W - 2 * m, barY - 4 - noteY,
        "Tap a name to use it. OFF takes it out of the oracle; its log stays. One stays on.\n"
        .. "My tables are the .txt files in " .. Screens.dir(), UI.TILE)
end

function Oracles:onClosed() self.parent:refresh() end

-- ---- what needs a look in the files --------------------------------------------------

local HEAD_H, ENTRY_GAP = 28, 14

local Check = UI.Canvas:extend{ name = "crossdeck_check_files", page = 0 }
Screens.Check = Check

local function problemEntry(c, lib, p, y, draw)
    local m, w = UI.MARGIN, c.W - 2 * UI.MARGIN
    if draw then
        local line = MyTables.where(lib, p)
        c:text(m, y, w, HEAD_H, line, c:fit(line, w, { UI.BUTTON, UI.TILE }), { align = "left" })
    end
    return HEAD_H + c:para(m, y + HEAD_H, w, nil, MyTables.explain(p), UI.TILE, { measure = not draw }) + ENTRY_GAP
end

--- Splits `count` entries into pages: the first entry of each. height(i) is
-- an entry's.
function Screens.paginate(count, room, height)
    local starts, used = {}, room
    for i = 1, count do
        local h = height(i)
        if used + h > room then
            table.insert(starts, i)
            used = 0
        end
        used = used + h
    end
    return starts
end

function Check:draw(c)
    local lib = self.library
    local m, w = UI.MARGIN, c.W - 2 * UI.MARGIN
    local footY = c.H - UI.BAR_H - 12 - 32
    local top = UI.HEADER_H + 20
    local starts = Screens.paginate(#lib.problem, footY - 8 - top,
        function(i) return problemEntry(c, lib, lib.problem[i], 0, false) end)
    local pages = #starts
    self.page = pages > 0 and self.page % pages or 0
    UI.header(c, "CHECK FILES", pages > 1 and (self.page + 1) .. "/" .. pages or tostring(lib.problems))
    local y = top
    for i = starts[self.page + 1] or 1, (starts[self.page + 2] or #lib.problem + 1) - 1 do
        local h = problemEntry(c, lib, lib.problem[i], y, true)
        c:fill(m, y + h - ENTRY_GAP / 2, w, 1, UI.GREY)
        y = y + h
    end
    local foot = "Everything else in these files still rolls."
    if lib.problems > #lib.problem then
        foot = "And " .. (lib.problems - #lib.problem) .. " more. Everything else still rolls."
    end
    c:text(m, footY, w, 22, foot, UI.TILE, { regular = true })
    local function close() self:onClose() end
    if pages > 1 then
        UI.bottomBar(c, "LIST", close, self.page + 1 < pages and "NEXT" or "FIRST",
            function() self:onSwipeDirection("west") end, true)
    else
        UI.bottomBar(c, "LIST", close, "DONE", close, true)
    end
end

function Check:onSwipeDirection(dir)
    if dir == "west" then self.page = self.page + 1 elseif dir == "east" then self.page = self.page - 1 end
    self:refresh()
end

function Check:onClosed() self.parent:refresh() end

return Screens
