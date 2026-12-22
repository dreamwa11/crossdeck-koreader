--[[--
Dice, as CrossDeck draws it: a row of die kinds to add, the total, the tray
of rolled dice (tap one to take it away), the earlier totals, then back,
clear and roll. The TOTAL switch in the header turns the adding-up off and
shows each kind of die by itself, in the earlier rolls too.
--]]--

local Dice = require("crossdeck/dice")
local MyTables = require("crossdeck/mytables")
local UI = require("crossdeck/ui")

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
        c:text(m, 266, W - 2 * m, 26, f, UI.BUTTON, { regular = true })
    else
        c:text(m, 204, W - 2 * m, 60, f, c:fit(f, W - 2 * m, { UI.DISPLAY, UI.UI }))
        c:text(0, 266, W, 26, "Tap ROLL", UI.BUTTON, { regular = true })
    end

    -- The tray: tap a die to take it away. Four to a row, at CrossDeck's
    -- size when they fit; smaller and six to a row on a short screen.
    local barY = H - UI.BAR_H - 12
    local earlier = o.total and d.totals or o.rolls
    local top, bottom = 306, barY - (#earlier > 0 and 44 or 12)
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
    local trayH = rows * size + math.max(rows - 1, 0) * step
    local y0 = top + math.max(0, (bottom - top - trayH) / 2)
    for i = 1, n do
        local row = math.floor((i - 1) / perRow)
        local col = (i - 1) % perRow
        local inRow = math.min(perRow, n - row * perRow)
        local rowW = inRow * size + (inRow - 1) * step
        local x = (W - rowW) / 2 + col * (size + step)
        local y = y0 + row * (size + step)
        die(c, x, y, size, d.pick[i], d.rolled and tostring(d.value[i] or "?") or "?")
        c:hot(x, y, size, size, function()
            Dice.remove(d, i)
            changed(self)
        end)
    end

    if #earlier > 0 then
        -- The newest first; the rolls by kind, as many as fit on the line.
        local line = "EARLIER  " .. earlier[#earlier]
        for i = #earlier - 1, 1, -1 do
            local more = line .. (o.total and "  " or "     ") .. earlier[i]
            if not o.total and c:textWidth(more, UI.BUTTON) > W - 2 * m then break end
            line = more
        end
        c:text(m, barY - 40, W - 2 * m, 30, line, c:fit(line, W - 2 * m, { UI.BUTTON, UI.TILE }))
    end

    UI.bottomBar(c, "CLEAR", function()
        Dice.clear(d)
        o.rolls = {}
        changed(self)
    end, "ROLL", function()
        -- The last roll joins the earlier ones by kind too, whichever is showing.
        if d.rolled then MyTables.keepRoll(o, Dice.grouped(d)) end
        Dice.roll(d)
        changed(self)
    end, #d.pick > 0)
end

return DiceScreen
