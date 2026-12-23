--[[--
Dice, as CrossDeck draws it: a row of die kinds to add, the total, the tray
of rolled dice (tap one to take it away), the rolls before it with what every
die came up, then back, clear and roll. The row's last key opens More dice: a
coin, Fate dice, d66 and any other size. LOG opens all the rolls kept. The TOTAL
switch in the header turns the adding-up off and shows each kind of die by
itself, in the earlier rolls and the log too.
--]]--

local Dice = require("crossdeck/dice")
local DiceLog = require("crossdeck/dicelog")
local UI = require("crossdeck/ui")
local UIManager = require("ui/uimanager")

local DiceScreen = UI.Canvas:extend{
    name = "crossdeck_dice",
    -- state: the plugin's saved table; state.dice is the bag.
    -- save: called after every change.
}

local function changed(self)
    if self.save then self.save() end
    self:refresh()
end

-- A die with a number in it: a square for the two read off six-sided dice, a
-- circle for any size without a shape of its own.
local function die(c, x, y, size, kind, text)
    local own = Dice.NAMES[kind + 1]
    c:icon(own or Dice.addsUp(kind) and "d100" or "d6", x, y, size, size)
    -- The triangle's middle sits low.
    local drop = kind == 0 and size * 0.12 or 0
    local s = size >= 80 and UI.DISPLAY or size >= 56 and UI.UI or UI.BUTTON
    if kind == 0 then s = math.floor(s * 0.85) end
    if not own then s = c:fit(text, size * 0.72, { s, UI.UI, UI.BUTTON, UI.TILE }) end
    c:text(x, y + drop, size, size, text, s)
end

-- On one line if it fits, or as small as it goes over several.
local function lineOrProse(c, x, y, w, h, text, sizes, regular, lines)
    local s = c:fit(text, w, sizes, regular)
    if c:textWidth(text, s, regular) <= w then
        c:text(x, y, w, h, text, s, { regular = regular })
    else
        c:para(x, y, w, 20 * lines, text, UI.TILE, { align = "center" })
    end
end

-- A roll in its parts (Dice.parts), each one's values over its name, a rule
-- between them, as large as the row lets them be.
local function diceGroups(c, d, totals)
    local room = c.W - 2 * UI.MARGIN
    local parts = Dice.parts(d, totals, "  ")
    local all, gap, size, nameSize
    -- At each size the names in full, then small, then "9 dice" for the total's.
    local function measure(want, step)
        size = want
        gap = want >= UI.DISPLAY and 40 or want == UI.TILE and 14 or 24
        nameSize = (step == 2 or want == UI.TILE) and UI.TILE or UI.BUTTON
        all = gap * (#parts - 1)
        for _, p in ipairs(parts) do
            p.label = step == 3 and p.count and p.count .. " dice" or p.name
            p.w = math.max(c:textWidth(p.value, size), c:textWidth(p.label, nameSize, true)) + 2
            all = all + p.w
        end
        return all <= room
    end
    for _, want in ipairs({ UI.LARGE, UI.DISPLAY, UI.UI, UI.BUTTON, UI.TILE }) do
        if measure(want, 1) or measure(want, 2) or parts[1].count and measure(want, 3) then break end
    end
    if all > room then
        -- Too many kinds for a row: as a sentence.
        local said = {}
        for i, p in ipairs(Dice.parts(d, totals)) do said[i] = p.name .. " = " .. p.value end
        c:para(UI.MARGIN, 204, room, 88, table.concat(said, ",  "), UI.TILE, { align = "center" })
        return
    end
    local x = (c.W - all) / 2
    for i, p in ipairs(parts) do
        if i > 1 then
            c:fill(x + gap / 2 - 1, 206, 2, 82, UI.GREY)
            x = x + gap
        end
        c:text(x, 196, p.w, 70, p.value, size)
        c:text(x, 266, p.w, 26, p.label, nameSize, { regular = true })
        x = x + p.w
    end
end

-- How many dice of a kind are in the tray, on the corner of its key.
local function countDot(c, x, y, w, count)
    if count == 0 then return end
    c:fill(x + w - 20, y - 8, 28, 28, UI.BLACK, 14)
    c:text(x + w - 20, y - 8, 28, 28, tostring(count), UI.TILE, { color = UI.WHITE })
end

-- One roll of the log: its total large, then the dice it was over what each
-- came up. Without totals the faces are what is large.
local ROLL_H, ROLL_TEXT = 62, 56 -- a row, and what of it is written on
-- The last two are for a dozen d100s beside the LOG key: small, but all there.
local FACES = { UI.UI, UI.BUTTON, UI.TILE, UI.TILE * 0.87, UI.TILE * 0.75 }
local FACES_BY_TOTAL = { UI.BUTTON, UI.TILE, UI.TILE * 0.87, UI.TILE * 0.75 }

local function diceRow(c, r, x, y, width, totals)
    local f, faces, total = Dice.formula(r), Dice.grouped(r), Dice.result(r, true)
    -- A total in parts, "9 | +2 | 35", may take up to half the row.
    local totalW = math.max(100, math.min(width / 2, c:textWidth(total, UI.BUTTON) + 12))
    local plain = { align = "left", regular = true }
    -- Every kind at once is too wide with the spaces in.
    if c:textWidth(f, UI.TILE, true) > width - (totals and totalW or 0) then f = f:gsub(" ", "") end
    if totals then
        local tx, tw = x + totalW, width - totalW
        c:text(x, y, totalW - 8, 54, total, c:fit(total, totalW - 8, { UI.DISPLAY, UI.UI, UI.BUTTON, UI.TILE }),
            { align = "left" })
        c:text(tx, y + 2, tw, 24, f, c:fit(f, tw, { UI.BUTTON, UI.TILE, UI.TILE * 0.87, UI.TILE * 0.75 }, true), plain)
        c:text(tx, y + 27, tw, 26, faces, c:fit(faces, tw, FACES_BY_TOTAL), { align = "left" })
    else
        c:text(x, y, width, 34, faces, c:fit(faces, width, FACES), { align = "left" })
        c:text(x, y + 33, width, 22, f, UI.TILE, plain)
    end
end

function DiceScreen:openMore()
    UIManager:show(DiceScreen.More:new{ state = self.state, save = self.save, parent = self }, "ui")
end

function DiceScreen:openLog()
    UIManager:show(DiceScreen.Log:new{ state = self.state, save = self.save, parent = self }, "ui")
end

function DiceScreen:draw(c)
    local d, o = self.state.dice, self.state.options
    local m = UI.MARGIN
    local W, H = c.W, c.H
    UI.header(c, "DICE", nil, { o.total and "TOTAL ON" or "TOTAL OFF", function()
        o.total = not o.total
        changed(self)
    end })

    -- The kinds: tap to add one. The last key has the rest.
    local counts = Dice.counts(d)
    local keys = #Dice.NAMES + 1
    local cellW = math.min(64, (W - 2 * m - (keys - 1) * 6) / keys)
    local gap = (W - 2 * m - keys * cellW) / (keys - 1)
    local cellY, cellH = 96, 86
    local more = #d.pick
    for k = 0, keys - 1 do
        local x = m + k * (cellW + gap)
        local name = Dice.NAMES[k + 1]
        c:fill(x, cellY, cellW, cellH, UI.WHITE, 10)
        c:stroke(x, cellY, cellW, cellH, 2, UI.BLACK, 10)
        if name then
            c:icon(name, x + (cellW - 44) / 2, cellY + 8, 44, 44)
        else
            c:text(x, cellY + 6, cellW, 46, "+", UI.DISPLAY)
        end
        c:text(x, cellY + 56, cellW, 26, name or "more", cellW >= 60 and UI.BUTTON or UI.BUTTON * 0.88)
        countDot(c, x, cellY, cellW, name and counts[k] or more)
        more = more - counts[k]
        c:hot(x, cellY, cellW, cellH, function()
            if not name then
                self:openMore()
            elseif Dice.add(d, k) then
                changed(self)
            end
        end)
    end

    -- The total and what made it.
    local f = Dice.formula(d)
    if #d.pick == 0 then
        c:text(0, 204, W, 60, "Pick some dice", UI.DISPLAY)
        c:text(0, 266, W, 26, "Tap a die above to add it", UI.BUTTON, { regular = true })
    elseif d.rolled and (not o.total or #Dice.parts(d, true) > 1) then
        diceGroups(c, d, o.total)
    elseif d.rolled then
        local line = Dice.result(d, true)
        c:text(m, 194, W - 2 * m, 72, line, c:fit(line, W - 2 * m, { UI.LARGE, UI.DISPLAY, UI.UI, UI.BUTTON }))
        lineOrProse(c, m, 266, W - 2 * m, 26, f, { UI.BUTTON, UI.TILE }, true, 2)
    else
        lineOrProse(c, m, 204, W - 2 * m, 60, f, { UI.DISPLAY, UI.UI, UI.BUTTON, UI.TILE }, false, 3)
        c:text(0, 266, W, 26, "Tap ROLL", UI.BUTTON, { regular = true })
    end

    -- The tray: tap a die to take it away. Four to a row, at CrossDeck's
    -- size when they fit; smaller and six to a row on a short screen. With a
    -- log, it leaves room for the newest of the earlier rolls. A shape says which
    -- of the row's dice it is; the others say it in words, underneath.
    local log = self.state.diceLog
    local barY = H - UI.BAR_H - 12
    local top, limit = 306, barY - 8
    local bottom = #log > 0 and limit - ROLL_TEXT - 10 or limit - 4
    local n = #d.pick
    local perRow, size, step = 4, 96, 16
    local rows = math.ceil(n / perRow)
    local under = 0 -- what the last row's names take
    for _, kind in ipairs(d.pick) do
        if not Dice.NAMES[kind + 1] then under = 16 end
    end
    local down = math.max(step, under + 2)
    if rows > 0 and rows * size + (rows - 1) * down + under > bottom - top then
        perRow = 6
        rows = math.ceil(n / perRow)
        step = 10
        down = math.max(step, under + 2)
        size = math.min(96, (W - 2 * m - (perRow - 1) * step) / perRow,
            (bottom - top - (rows - 1) * down - under) / rows)
    end
    for i = 1, n do
        local row = math.floor((i - 1) / perRow)
        local col = (i - 1) % perRow
        local inRow = math.min(perRow, n - row * perRow)
        local rowW = inRow * size + (inRow - 1) * step
        local x = (W - rowW) / 2 + col * (size + step)
        local y = top + row * (size + down)
        die(c, x, y, size, d.pick[i], d.rolled and d.value[i] and Dice.face(d.pick[i], d.value[i]) or "?")
        if not Dice.NAMES[d.pick[i] + 1] then
            c:text(x - 4, y + size - 1, size + 8, 16, Dice.name(d.pick[i]), UI.TILE, { regular = true })
        end
        c:hot(x, y, size, size, function()
            Dice.remove(d, i)
            changed(self)
        end)
    end

    -- The rolls before this one, as many as the tray leaves room for, and the
    -- way to all of them. The word over them goes when there is no room for it.
    if #log > 0 then
        local logW = 72
        local y = top + rows * (size + down)
        local i = #log - (DiceLog.onTable(log, d) and 1 or 0)
        if y + 26 + ROLL_TEXT <= limit then
            if i > 0 then c:text(m, y, 100, 22, "EARLIER", UI.TILE, { align = "left", color = UI.GREY }) end
            y = y + 26
        end
        UI.key(c, W - m - logW, y + 3, logW, 48, "LOG", false, function() self:openLog() end)
        local width = W - 2 * m - logW - 12
        while i > 0 and y + ROLL_TEXT <= limit do
            diceRow(c, log[i], m, y, width, o.total)
            if i > 1 and y + ROLL_H + ROLL_TEXT <= limit then c:fill(m, y + 57, width, 1, UI.GREY) end
            i, y, width = i - 1, y + ROLL_H, W - 2 * m
        end
    end

    -- CLEAR empties the tray; the log has its own.
    UI.bottomBar(c, "CLEAR", function()
        Dice.clear(d)
        changed(self)
    end, "ROLL", function()
        Dice.roll(d)
        DiceLog.add(log, d)
        changed(self)
    end, #d.pick > 0)
end

-- ---- more dice -----------------------------------------------------------------------

-- The dice that are not on the row: a tap adds one, and the screen stays.
local More = UI.Canvas:extend{ name = "crossdeck_dice_more" }
DiceScreen.More = More

local KEYS = {
    { Dice.of(2), "a coin" }, { Dice.of(3) }, { Dice.of(5) }, { Dice.of(7) },
    { Dice.of(24) }, { Dice.of(30) }, { Dice.FATE, "-, 0 or +" }, { Dice.D66, "11 to 66" },
}

function More:draw(c)
    local state = self.state
    local d = state.dice
    local m, room = UI.MARGIN, c.W - 2 * UI.MARGIN
    local full = #d.pick >= Dice.MAX
    -- CrossDeck's heights on a tall screen, closer together on a 3:4 one.
    local t = math.max(0, math.min(1, (c.H - 640) / 160))
    local function between(short, tall) return short + (tall - short) * t end
    local function add(kind)
        return function()
            if Dice.add(d, kind) then changed(self) end
        end
    end
    UI.header(c, "MORE DICE")
    lineOrProse(c, m, between(82, 90), room, 34, #d.pick > 0 and Dice.formula(d) or "The tray is empty",
        { UI.UI, UI.BUTTON, UI.TILE }, false, 2)

    local counts = Dice.counts(d)
    local gap = 12
    local kw, kh = (room - 3 * gap) / 4, between(68, 84)
    local top = between(132, 144)
    for i, k in ipairs(KEYS) do
        local x = m + (i - 1) % 4 * (kw + gap)
        local y = top + math.floor((i - 1) / 4) * (kh + 14)
        c:fill(x, y, kw, kh, UI.WHITE, 10)
        c:stroke(x, y, kw, kh, 2, UI.BLACK, 10)
        c:text(x, k[2] and y + kh / 2 - 28 or y, kw, k[2] and 32 or kh, Dice.name(k[1]), UI.UI)
        if k[2] then c:text(x, y + kh / 2 + 6, kw, 20, k[2], UI.TILE, { regular = true }) end
        countDot(c, x, y, kw, counts[k[1]])
        c:hot(x, y, kw, kh, add(k[1]))
    end

    -- Any other size.
    local y = top + 2 * kh + 14 + between(14, 26)
    c:fill(m, y, room, 2, UI.BLACK)
    c:text(m, y + between(8, 14), room, 24, "ANY OTHER DIE, d2 to d1000", UI.TILE, { align = "left" })
    local own = Dice.of(state.dieSize)
    local name = Dice.name(own)
    c:text(m, y + between(30, 40), room, between(62, 76), name, UI.LARGE)
    local sw, sy = (room - 5 * 8) / 6, y + between(96, 124)
    for i, by in ipairs({ -100, -10, -1, 1, 10, 100 }) do
        UI.key(c, m + (i - 1) * (sw + 8), sy, sw, between(48, 56), (by > 0 and "+" or "") .. by, false, function()
            state.dieSize = Dice.resize(state.dieSize, by)
            changed(self)
        end)
    end
    UI.key(c, m, sy + between(58, 70), room, between(50, 56), "ADD " .. name, not full, add(own))
    c:text(m, sy + between(114, 142), room, 26,
        full and "The tray is full: twelve dice at most." or "Tap a die to add it to the tray.", UI.BUTTON,
        { regular = true })
    UI.bottomBar(c, "CLEAR", function()
        Dice.clear(d)
        changed(self)
    end, "DONE", function() self:onClose() end, true)
end

function More:onClosed() self.parent:refresh() end

-- ---- the log -------------------------------------------------------------------------

-- Every roll kept, newest first, a page at a time.
local Log = UI.Canvas:extend{ name = "crossdeck_dice_log", page = 0 }
DiceScreen.Log = Log

function Log:draw(c)
    local log, totals = self.state.diceLog, self.state.options.total
    local m, width = UI.MARGIN, c.W - 2 * UI.MARGIN
    local top = UI.HEADER_H + 20
    local aPage = math.floor((c.H - UI.BAR_H - 12 - 8 - top) / ROLL_H)
    local pages = math.ceil(#log / aPage)
    self.page = pages > 0 and self.page % pages or 0
    UI.header(c, "DICE LOG", pages > 1 and (self.page + 1) .. "/" .. pages or #log > 0 and tostring(#log) or nil)
    if #log == 0 then c:text(m, 300, width, 40, "Nothing rolled yet.", UI.UI) end
    for i = 0, aPage - 1 do
        local r = log[#log - self.page * aPage - i]
        if not r then break end
        diceRow(c, r, m, top + i * ROLL_H, width, totals)
        c:fill(m, top + i * ROLL_H + 57, width, 1, UI.GREY)
    end
    -- The loud key turns the page; from the last it goes back to the first.
    UI.bottomBar(c, "CLEAR", function() self:confirmClear() end,
        pages > 1 and (self.page + 1 < pages and "NEXT" or "FIRST") or "DONE", function()
            if pages > 1 then self:onSwipeDirection("west") else self:onClose() end
        end, true)
end

function Log:onSwipeDirection(dir)
    if dir == "west" then self.page = self.page + 1 elseif dir == "east" then self.page = self.page - 1 end
    self:refresh()
end

function Log:confirmClear()
    if #self.state.diceLog == 0 then return end
    local ConfirmBox = require("ui/widget/confirmbox")
    UIManager:show(ConfirmBox:new{
        text = "Clear the dice log?",
        ok_text = "Clear",
        ok_callback = function()
            self.state.diceLog = {}
            self.page = 0
            changed(self)
        end,
    })
end

function Log:onClosed() self.parent:refresh() end

return DiceScreen
