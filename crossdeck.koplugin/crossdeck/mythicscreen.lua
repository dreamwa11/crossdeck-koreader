--[[--
The Oracle's screens for Mythic GME 2e, as CrossDeck draws them: the newest
roll in a card, the Chaos Factor, the Fate Chart's nine odds at it, and the way
to scenes, events, the Meaning Tables (WORDS) and the two lists (LISTS). None
of the book's art, layout or design is used. The rules are in mythic.lua.
--]]--

local Mythic = require("crossdeck/mythic")
local UI = require("crossdeck/ui")
local UIManager = require("ui/uimanager")

local Screens = {}

-- CC BY-NC asks for the credit where the text is used.
Screens.CREDIT = {
    "Mythic Game Master Emulator Second Edition",
    "by Tana Pigeon, Word Mill Games, CC BY-NC 4.0",
    "www.wordmillgames.com. This app is unofficial.",
}

local ODDS_KEY = { "CERTAIN", "NEARLY CERT.", "VERY LIKELY", "LIKELY", "50/50", "UNLIKELY", "VERY UNLIKELY",
    "NEARLY IMP.", "IMPOSSIBLE" }

-- 0 on a 3:4 screen, 1 on one as tall as CrossDeck's: what is between grows with it.
local function tall(c) return math.max(0, math.min(1, (c.H - 640) / 160)) end

-- The newest roll: what it was, what it said large, the event under a rule,
-- and the dice.
local function card(c, x, y, w, h, r)
    c:fill(x, y, w, h, UI.WHITE, 14)
    c:stroke(x, y, w, h, 2, UI.BLACK, 14)
    local ix, iw = x + 16, w - 32
    if not r then
        local words = "Tap the odds to ask, or test your next scene."
        local th = c:para(ix, 0, iw, nil, words, UI.UI, { align = "center", bold = true, measure = true })
        c:para(ix, y + (h - th) / 2, iw, nil, words, UI.UI, { align = "center", bold = true })
        return
    end
    local k = math.max(0, math.min(1, (h - 200) / 60))
    local t = Mythic.title(r)
    c:text(ix, y + 9, iw, 20, Mythic.heading(r), UI.TILE, { align = "left", color = UI.GREY })
    c:text(ix, y + 28 + 4 * k, iw, 44 + 8 * k, t,
        c:fit(t, iw, { k > 0.9 and UI.LARGE or UI.DISPLAY, UI.DISPLAY, UI.UI, UI.BUTTON, UI.TILE }), { align = "left" })
    local by, bottom = y + 76 + 14 * k, y + h - 30
    local body = Mythic.body(r)
    if body ~= "" then
        local size = c:para(ix, by, iw, nil, body, UI.BUTTON, { measure = true }) > bottom - by and UI.TILE or UI.BUTTON
        c:para(ix, by, iw, bottom - by, body, size)
    end
    local focus = Mythic.focus(r)
    if focus ~= "" then
        c:fill(ix, by, iw, 2, UI.BLACK)
        c:text(ix, by + 6, iw, 24, focus, c:fit(focus, iw, { UI.BUTTON, UI.TILE }), { align = "left" })
        by = by + 30 + 4 * k
    end
    local who = Mythic.who(r)
    if who ~= "" then
        c:text(ix, by, iw, 24, who, c:fit(who, iw, { UI.BUTTON, UI.TILE }), { align = "left", regular = true })
        by = by + 23 + 4 * k
    end
    local meaning = Mythic.meaning(r)
    if meaning ~= "" then
        c:text(ix, by, iw, 30, meaning, c:fit(meaning, iw, { UI.UI, UI.BUTTON, UI.TILE }), { align = "left" })
    end
    c:text(ix, y + h - 28, iw, 20, Mythic.meta(r), UI.TILE, { align = "left", color = UI.GREY, regular = true })
end

--- Draws the oracle on Mythic. `s` is the Oracle's screen.
function Screens.draw(s, c)
    local state = s.state.mythic
    local m, W, gap, k = UI.MARGIN, c.W, 6, tall(c)
    local cw = W - 2 * m
    local last, before = Mythic.newest(state)
    -- Rolls with fn, and shows it.
    local function rolls(fn, ...)
        local args = { ... }
        return function()
            fn(state, unpack(args))
            s:changed()
        end
    end
    UI.header(c, "ORACLE", nil, { "MYTHIC", function() s:openOracles() end })
    local barY = UI.bottomBar(c, "LOG", function() s:openLog() end, "AGAIN", function() s:again() end, last ~= nil)

    -- From the bottom up; the card takes what is left.
    local beforeY = barY - 6 - 28
    local keyH = 44 + 8 * k
    local toolY = beforeY - 4 - keyH
    local oddsY = toolY - 8 - 3 * keyH - 2 * gap
    local chaosH = 40 + 8 * k
    local chaosY = oddsY - 8 - chaosH
    local top = UI.HEADER_H + 10
    card(c, m, top, cw, chaosY - 8 - top, last)

    if state.chaos > 1 then
        UI.key(c, m, chaosY, 64, chaosH, "-", false, rolls(Mythic.stepChaos, false))
    end
    if state.chaos < Mythic.MAX_CHAOS then
        UI.key(c, W - m - 64, chaosY, 64, chaosH, "+", false, rolls(Mythic.stepChaos, true))
    end
    c:text(m + 72, chaosY, cw - 144, chaosH, "CHAOS " .. state.chaos, UI.UI)

    -- The nine odds, each with its chance of a yes at this Chaos Factor.
    local ow = (cw - 2 * gap) / 3
    for i = 0, Mythic.ODDS - 1 do
        local x, y = m + (i % 3) * (ow + gap), oddsY + math.floor(i / 3) * (keyH + gap)
        local on = last ~= nil and last.kind == Mythic.ASK and last.what == i
        local ink = on and UI.WHITE or UI.BLACK
        c:fill(x, y, ow, keyH, on and UI.BLACK or UI.WHITE, 10)
        c:stroke(x, y, ow, keyH, 2, UI.BLACK, 10)
        c:text(x, y + 3, ow, keyH * 0.42, ODDS_KEY[i + 1], UI.TILE, { color = ink })
        c:text(x, y + keyH * 0.45, ow, keyH * 0.5, Mythic.chanceOf(i, state.chaos) .. "%", UI.BUTTON, { color = ink })
        c:hot(x, y, ow, keyH, rolls(Mythic.ask, i))
        if not last and i == Mythic.EVEN then c.defaultFocus = { x = x, y = y } end
    end

    local tw = (cw - 3 * gap) / 4
    for i, tool in ipairs({
        { "SCENE", rolls(Mythic.scene) },
        { "EVENT", rolls(Mythic.event) },
        { "WORDS", function() s:openMythic(Screens.Words) end },
        { "LISTS", function() s:openMythic(Screens.Lists) end },
    }) do
        UI.key(c, m + (i - 1) * (tw + gap), toolY, tw, keyH, tool[1], false, tool[2])
    end

    -- The one before; tapping it opens the log.
    if before then
        local line = Mythic.brief(before)
        c:text(m, beforeY, cw, 28, line, c:fit(line, cw, { UI.BUTTON, UI.TILE }), { align = "left", regular = true })
        c:hot(m, beforeY, cw, 28, function() s:openLog() end, true)
    end
end

-- ---- the Meaning Tables --------------------------------------------------------------

local Words = UI.Canvas:extend{ name = "crossdeck_mythic_words", page = 0 }
Screens.Words = Words

local A_PAGE = 16
local PAGES = math.ceil(Mythic.TABLES / A_PAGE)

function Words:draw(c)
    local m, gap = UI.MARGIN, 8
    local cw = c.W - 2 * m
    self.page = self.page % PAGES
    UI.header(c, "WORDS", (self.page + 1) .. "/" .. PAGES)
    local barY = UI.bottomBar(c, "PREV", function() self:onSwipeDirection("east") end,
        "NEXT", function() self:onSwipeDirection("west") end, true)
    c:text(m, UI.HEADER_H + 8, cw, 20, "Tap a Meaning Table for two words from it.", UI.TILE,
        { align = "left", regular = true })
    local top = UI.HEADER_H + 34
    local step = math.min(68, (barY - 6 - top) / (A_PAGE / 2))
    local kw = (cw - gap) / 2
    for i = 0, A_PAGE - 1 do
        local tbl = self.page * A_PAGE + i
        if tbl < Mythic.TABLES then
            UI.key(c, m + (i % 2) * (kw + gap), top + math.floor(i / 2) * step, kw, step - 8, Mythic.tableKey(tbl), false,
                function()
                    Mythic.words(self.state.mythic, tbl)
                    self.save()
                    self:onClose() -- what was rolled shows on the oracle
                end)
        end
    end
end

function Words:onSwipeDirection(dir)
    if dir == "west" then self.page = self.page + 1 elseif dir == "east" then self.page = self.page - 1 end
    self:refresh()
end

function Words:onClosed() self.parent:refresh() end

-- ---- the lists -----------------------------------------------------------------------

-- which: the list shown. picked: a line, or nil. said: why the last name was
-- not added. clearing: asked whether to clear the list.
local Lists = UI.Canvas:extend{ name = "crossdeck_mythic_lists", which = Mythic.THREADS, page = 0 }
Screens.Lists = Lists

local LINES_A_PAGE = 10
local LIST_PAGES = math.ceil(Mythic.LINES / LINES_A_PAGE)
local SAID = {
    full = "All 25 lines are taken.",
    thrice = "It is on the list three times, the most there can be.",
}

function Lists:changed()
    self.save()
    self:refresh()
end

-- What every key does first: the question before clearing, and why a name was
-- not added, go away.
function Lists:settle()
    local sure = self.clearing
    self.clearing, self.said = nil, nil
    return sure
end

function Lists:turnTo(which, page)
    self:settle()
    self.which, self.page, self.picked = which, page % LIST_PAGES, nil
    self:refresh()
end

--- Asks for a name: a new one, or another for the picked line.
function Lists:askName(line)
    local s, which = self.state.mythic, self.which
    local InputDialog = require("ui/widget/inputdialog")
    local dialog
    dialog = InputDialog:new{
        title = line and "Rename" or which == Mythic.THREADS and "New thread" or "New character",
        input = line and s.list[which][line] or "",
        buttons = { {
            { text = "Cancel", id = "close", callback = function() UIManager:close(dialog) end },
            { text = line and "Save" or "Add", is_enter_default = true, callback = function()
                local name = dialog:getInputText()
                UIManager:close(dialog)
                if line then
                    Mythic.rename(s, which, line, name)
                else
                    local said, at = Mythic.add(s, which, name)
                    self.said = SAID[said]
                    if at then self.page = math.floor((at - 1) / LINES_A_PAGE) end
                end
                self:changed()
            end },
        } },
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function Lists:act(a)
    local s, which = self.state.mythic, self.which
    local sure = self:settle()
    if a == "roll" then
        if Mythic.pickLine(s, which) then
            self.save()
            self:onClose() -- what was rolled shows on the oracle
        else
            self:refresh()
        end
        return
    elseif a == "add" then
        self.picked = nil
        self:refresh()
        return self:askName()
    elseif a == "rename" then
        return self:askName(self.picked)
    elseif a == "copy" then
        self.said = SAID[(Mythic.add(s, which, s.list[which][self.picked]))]
    elseif a == "remove" then
        Mythic.remove(s, which, self.picked)
        self.picked = nil
    elseif a == "clear" then
        self.picked = nil
        if sure then
            Mythic.clearList(s, which)
            self.page = 0
        else
            self.clearing = true
        end
    end
    self:changed()
end

function Lists:tapLine(line)
    self:settle()
    if self.state.mythic.list[self.which][line] == "" then
        self.picked = nil
        self:refresh()
        return self:askName()
    end
    self.picked = self.picked ~= line and line or nil
    self:refresh()
end

function Lists:draw(c)
    local s, which = self.state.mythic, self.which
    local m, W, gap, k = UI.MARGIN, c.W, 8, tall(c)
    local cw = W - 2 * m
    UI.header(c, "LISTS", nil, Mythic.count(s, which) > 0
        and { self.clearing and "TAP TO CLEAR" or "CLEAR", function() self:act("clear") end } or nil)
    local barY = UI.bottomBar(c, "ROLL", function() self:act("roll") end, "ADD", function() self:act("add") end, true)
    local keyH, top = 42 + 6 * k, UI.HEADER_H + 10
    local tab = (cw - gap) / 2
    for i = 0, 1 do
        UI.key(c, m + i * (tab + gap), top, tab, keyH, Mythic.listName(i):upper() .. " " .. Mythic.count(s, i),
            i == which, function() self:turnTo(i, 0) end)
    end

    -- Ten of the 25 lines, in the sections of five the dice go by.
    local rowY = barY - 8 - keyH
    local y0 = top + keyH + 8
    local step = math.min(47, (rowY - 6 - y0 - 8) / LINES_A_PAGE)
    local x, w, h = m + 34, cw - 34, step - 5
    for i = 0, LINES_A_PAGE - 1 do
        local line = self.page * LINES_A_PAGE + i + 1
        if line <= Mythic.LINES then
            local y = y0 + i * step + (i >= Mythic.SECTION and 8 or 0)
            local name = s.list[which][line]
            c:text(m, y, 30, h, tostring(line), UI.TILE, { align = "left" })
            if name == "" then
                c:fill(x, y + h - 2, w, 2, UI.BLACK)
            else
                local on = line == self.picked
                c:fill(x, y, w, h, on and UI.BLACK or UI.WHITE, 8)
                c:stroke(x, y, w, h, 2, UI.BLACK, 8)
                c:text(x + 14, y, w - 28, h, name, c:fit(name, w - 28, { UI.BUTTON, UI.TILE }),
                    { align = "left", color = on and UI.WHITE or UI.BLACK })
            end
            c:hot(x, y, w, h, function() self:tapLine(line) end)
        end
    end

    -- Why a name was not added; what to do with the picked line; or the pages.
    if self.said then
        c:text(m, rowY, cw, keyH, self.said, c:fit(self.said, cw, { UI.BUTTON, UI.TILE }))
    elseif self.picked then
        local kw = (cw - 2 * gap) / 3
        for i, a in ipairs({ "rename", "copy", "remove" }) do
            UI.key(c, m + (i - 1) * (kw + gap), rowY, kw, keyH, a:upper(), false, function() self:act(a) end)
        end
    else
        local first = self.page * LINES_A_PAGE + 1
        UI.key(c, m, rowY, 64, keyH, "<", false, function() self:turnTo(which, self.page - 1) end)
        c:text(m + 72, rowY, cw - 144, keyH,
            "LINES " .. first .. " TO " .. math.min(first + LINES_A_PAGE - 1, Mythic.LINES), UI.BUTTON)
        UI.key(c, W - m - 64, rowY, 64, keyH, ">", false, function() self:turnTo(which, self.page + 1) end)
    end
end

function Lists:onSwipeDirection(dir)
    if dir == "west" then
        self:turnTo(self.which, self.page + 1)
    elseif dir == "east" then
        self:turnTo(self.which, self.page - 1)
    end
end

function Lists:onClosed() self.parent:refresh() end

return Screens
