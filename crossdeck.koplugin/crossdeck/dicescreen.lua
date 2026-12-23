--[[--
Dice, as CrossDeck draws it: a row of die kinds to add, the total, the tray
of rolled dice (tap one to take it away), the rolls before it with what every
die came up, then back, clear and roll. LOG opens all the rolls kept. The TOTAL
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

-- A die with a number in it. The triangle's middle sits low.
local function die(c, x, y, size, kind, text)
    c:icon(Dice.NAMES[kind + 1], x, y, size, size)
    local drop = kind == 0 and size * 0.12 or 0
    local s = size >= 80 and UI.DISPLAY or size >= 56 and UI.UI or UI.BUTTON
    if kind == 0 then s = math.floor(s * 0.85) end
    c:text(x, y + drop, size, size, text, s)
end

-- The dice by kind, not added up: each kind's values over its name, a rule
-- between kinds, as large as the row lets them be.
local function diceGroups(c, d)
    local room = c.W - 2 * UI.MARGIN
    local groups, total, gap, size, nameSize
    for _, want in ipairs({ UI.LARGE, UI.DISPLAY, UI.UI, UI.BUTTON, UI.TILE }) do
        size = want
        gap = want >= UI.DISPLAY and 40 or want == UI.TILE and 14 or 24
        nameSize = want == UI.TILE and UI.TILE or UI.BUTTON
        groups, total = {}, 0
        for k = 0, #Dice.NAMES - 1 do
            local values = {}
            for i, kind in ipairs(d.pick) do
                if kind == k then table.insert(values, tostring(d.value[i])) end
            end
            if #values > 0 then
                local g = { values = table.concat(values, "  "),
                    name = (#values > 1 and #values or "") .. Dice.NAMES[k + 1] }
                g.w = math.max(c:textWidth(g.values, size), c:textWidth(g.name, nameSize, true)) + 2
                total = total + (total > 0 and gap or 0) + g.w
                table.insert(groups, g)
            end
        end
        if total <= room then break end
    end
    local x = (c.W - total) / 2
    for i, g in ipairs(groups) do
        if i > 1 then
            c:fill(x + gap / 2 - 1, 206, 2, 82, UI.GREY)
            x = x + gap
        end
        c:text(x, 196, g.w, 70, g.values, size)
        c:text(x, 266, g.w, 26, g.name, nameSize, { regular = true })
        x = x + g.w
    end
end

-- One roll of the log: its total large, then the dice it was over what each
-- came up. Without totals the faces are what is large.
local ROLL_H, ROLL_TEXT = 62, 56 -- a row, and what of it is written on
local TOTAL_W = 100
-- The last two are for a dozen d100s beside the LOG key: small, but all there.
local FACES = { UI.UI, UI.BUTTON, UI.TILE, UI.TILE * 0.87, UI.TILE * 0.75 }
local FACES_BY_TOTAL = { UI.BUTTON, UI.TILE, UI.TILE * 0.87, UI.TILE * 0.75 }

local function diceRow(c, r, x, y, width, totals)
    local f, faces = Dice.formula(r), Dice.grouped(r)
    local plain = { align = "left", regular = true }
    -- Every kind at once is too wide with the spaces in.
    if c:textWidth(f, UI.TILE, true) > width - (totals and TOTAL_W or 0) then f = f:gsub(" ", "") end
    if totals then
        local total, tx, tw = tostring(Dice.total(r)), x + TOTAL_W, width - TOTAL_W
        c:text(x, y, TOTAL_W - 8, 54, total, c:fit(total, TOTAL_W - 8, { UI.DISPLAY, UI.UI, UI.BUTTON }),
            { align = "left" })
        c:text(tx, y + 2, tw, 24, f, c:fit(f, tw, { UI.BUTTON, UI.TILE }), plain)
        c:text(tx, y + 27, tw, 26, faces, c:fit(faces, tw, FACES_BY_TOTAL), { align = "left" })
    else
        c:text(x, y, width, 34, faces, c:fit(faces, width, FACES), { align = "left" })
        c:text(x, y + 33, width, 22, f, UI.TILE, plain)
    end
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

    -- The kinds: tap to add one.
    local counts = Dice.counts(d)
    local kinds = #Dice.NAMES
    local cellW = math.min(64, (W - 2 * m - (kinds - 1) * 6) / kinds)
    local gap = (W - 2 * m - kinds * cellW) / (kinds - 1)
    local cellY, cellH = 96, 86
    for k = 0, kinds - 1 do
        local x = m + k * (cellW + gap)
        c:fill(x, cellY, cellW, cellH, UI.WHITE, 10)
        c:stroke(x, cellY, cellW, cellH, 2, UI.BLACK, 10)
        c:icon(Dice.NAMES[k + 1], x + (cellW - 44) / 2, cellY + 8, 44, 44)
        c:text(x, cellY + 56, cellW, 26, Dice.NAMES[k + 1], UI.BUTTON)
        if counts[k] > 0 then
            c:fill(x + cellW - 22, cellY - 8, 28, 28, UI.BLACK, 14)
            c:text(x + cellW - 22, cellY - 8, 28, 28, tostring(counts[k]), UI.TILE, { color = UI.WHITE })
        end
        c:hot(x, cellY, cellW, cellH, function()
            if Dice.add(d, k) then changed(self) end
        end)
    end

    -- The total and what made it.
    local f = Dice.formula(d)
    if #d.pick == 0 then
        c:text(0, 204, W, 60, "Pick some dice", UI.DISPLAY)
        c:text(0, 266, W, 26, "Tap a die above to add it", UI.BUTTON, { regular = true })
    elseif d.rolled and not o.total then
        diceGroups(c, d)
    elseif d.rolled then
        c:text(0, 194, W, 72, tostring(Dice.total(d)), UI.LARGE)
        c:text(m, 266, W - 2 * m, 26, f, c:fit(f, W - 2 * m, { UI.BUTTON, UI.TILE }), { regular = true })
    else
        c:text(m, 204, W - 2 * m, 60, f, c:fit(f, W - 2 * m, { UI.DISPLAY, UI.UI, UI.BUTTON, UI.TILE }))
        c:text(0, 266, W, 26, "Tap ROLL", UI.BUTTON, { regular = true })
    end

    -- The tray: tap a die to take it away. Four to a row, at CrossDeck's
    -- size when they fit; smaller and six to a row on a short screen. With a
    -- log, it leaves room for the newest of the earlier rolls.
    local log = self.state.diceLog
    local barY = H - UI.BAR_H - 12
    local top, limit = 306, barY - 8
    local bottom = #log > 0 and limit - ROLL_TEXT - 10 or limit - 4
    local n = #d.pick
    local perRow, size, step = 4, 96, 16
    local rows = math.ceil(n / perRow)
    if rows > 0 and rows * size + (rows - 1) * step > bottom - top then
        perRow = 6
        rows = math.ceil(n / perRow)
        step = 10
        size = math.min(96, (W - 2 * m - (perRow - 1) * step) / perRow,
            (bottom - top - (rows - 1) * step) / rows)
    end
    for i = 1, n do
        local row = math.floor((i - 1) / perRow)
        local col = (i - 1) % perRow
        local inRow = math.min(perRow, n - row * perRow)
        local rowW = inRow * size + (inRow - 1) * step
        local x = (W - rowW) / 2 + col * (size + step)
        local y = top + row * (size + step)
        die(c, x, y, size, d.pick[i], d.rolled and tostring(d.value[i] or "?") or "?")
        c:hot(x, y, size, size, function()
            Dice.remove(d, i)
            changed(self)
        end)
    end

    -- The rolls before this one, as many as the tray leaves room for, and the
    -- way to all of them. The word over them goes when there is no room for it.
    if #log > 0 then
        local logW = 72
        local y = top + rows * (size + step)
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
