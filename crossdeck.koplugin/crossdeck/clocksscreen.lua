--[[--
Clocks and tracks, as CrossDeck draws them: a band each, the picture on the
left (a clock) or across (a track's boxes), its name and state, and its moves:
- and + SLICE for a clock (tapping the clock adds a slice too); for a track a
tick less or more, MARK and, with an Ironsworn rank and all ten boxes, ROLL.
EDIT swaps the moves for its name, its size or rank, and X to remove it, and
puts keys over a track to correct it by a box and to set its length.
--]]--

local Clocks = require("crossdeck/clocks")
local UI = require("crossdeck/ui")

local ClocksScreen = UI.Canvas:extend{ name = "crossdeck_clocks", editing = false }

function ClocksScreen:changed()
    if self.save then self.save() end
    self:refresh()
end

function ClocksScreen:draw(c)
    local list = self.state.clocks
    local m, W = UI.MARGIN, c.W
    UI.header(c, "CLOCKS")
    local barY = c.H - UI.BAR_H - 12
    local tall = math.max(0, math.min(1, (c.H - 640) / 160))
    local top, gap = 84 + 8 * tall, 8 + 2 * tall
    -- CrossDeck's bands are 150 tall; on a shorter screen the trackers there
    -- are share the height.
    local count = math.max(#list, 1)
    local addKey = 44 + 8 * tall
    local addH = #list < Clocks.MAX and addKey + 22 + gap or 0
    local bandH = math.min(150, (barY - 8 - top - addH - (count - 1) * gap) / count)
    -- 0 for the tightest band (four on a 3:4 screen), 1 for a full one: every
    -- row in the band grows with it.
    local k = math.max(0, math.min(1, (bandH - 114) / 36))
    local nameY, nameH = 3 + 2 * k, 24 + 8 * k
    local rowH, under = 34 + 10 * k, 6 + 4 * k
    local small = k < 0.5
    for i, t in ipairs(list) do
        local y = top + (i - 1) * (bandH + gap)
        local bx, bw = m, W - 2 * m
        local clock = t.kind == "clock"
        local radius = math.floor((bandH - 26) / 2)
        local left = clock and bx + 14 + 2 * radius + 14 or bx + 14
        c:stroke(bx, y, bw, bandH, 2, UI.BLACK, 12)
        local ry = y + bandH - rowH - under
        local rx = left
        local rw = bx + bw - 14 - rx
        local wide = rw / 420 -- a track's keys keep their shares on a wider screen
        local name, status = Clocks.name(t), Clocks.status(t)
        local nameSize = small and UI.UI * 0.9 or UI.UI
        local function on(fn, ...)
            local args = { ... }
            return function() if fn(t, unpack(args)) then self:changed() end end
        end
        -- Editing a track, its name is on its key and the top is for putting it right.
        if clock or not self.editing then
            c:text(left, y + nameY, rw, nameH, name, nameSize, { align = "left" })
        end
        if clock then
            -- The clock itself is a + SLICE.
            c:clockFace(bx + 14 + radius, y + bandH / 2, radius, t.size, t.filled)
            if not self.editing then
                c:hot(bx, y, 2 * radius + 28, bandH, on(Clocks.tick, 1), true)
            end
            local sy = y + nameY + nameH
            c:text(left, sy, rw, math.min(28, ry - sy - 4), status, small and UI.BUTTON * 0.9 or UI.BUTTON,
                { align = "left" })
        else
            local by
            if self.editing then
                -- By a box, whatever the rank, and its length.
                local ay, boxW, stepW = y + 6 + 2 * k, 82 * wide, 44 * wide
                UI.key(c, rx, ay, boxW, rowH, "- BOX", false, on(Clocks.adjust, -4))
                UI.key(c, rx + boxW + 8, ay, boxW, rowH, "+ BOX", false, on(Clocks.adjust, 4))
                local less, more = rx + 2 * (boxW + 8), rx + rw - stepW
                local key = Clocks.canStretch(t) and UI.key or function(c_, x, y_, w, h, label)
                    UI.keyOff(c_, x, y_, w, h, label)
                end
                key(c, less, ay, stepW, rowH, "-", false, on(Clocks.stretch, -1))
                key(c, more, ay, stepW, rowH, "+", false, on(Clocks.stretch, 1))
                c:text(less + stepW, ay, more - less - stepW, rowH, "LENGTH " .. Clocks.length(t), UI.BUTTON)
                by = ay + rowH + 6
            else
                local room = rw - c:textWidth(name, nameSize) - 12
                c:text(bx + bw - 14 - room, y + nameY, room, nameH, status,
                    c:fit(status, room, { UI.BUTTON, UI.TILE }), { align = "right" })
                local ny, nh = y + nameY + nameH - 1, 17 + 2 * k
                c:text(left, ny, rw, nh, Clocks.note(t), UI.TILE,
                    { align = t.result and "right" or "left", regular = true })
                -- A shorter track with a rank says where its ROLL went.
                if not Clocks.isPlain(t) and not Clocks.hasRoll(t) then
                    c:text(left, ny, rw, nh, "no ROLL under 10", UI.TILE, { align = "right", regular = true })
                end
                by = y + nameY + nameH + 18 + 3 * k
            end
            -- The boxes take what is left, and always stop clear of the keys.
            c:trackBoxes(rx, by, rw, math.min(30, ry - 12 - by), t.filled, Clocks.length(t))
        end
        if self.editing then
            -- Name, size and remove. A track's rank gets the wider key:
            -- TROUBLESOME is the longest word here.
            local xw = 52
            local nw = (rw - xw - 16) / 2 - (clock and 0 or 14)
            local sw = rw - xw - 16 - nw
            UI.key(c, rx, ry, nw, rowH, name, false, function() Clocks.cycleName(t) self:changed() end)
            UI.key(c, rx + nw + 8, ry, sw, rowH, Clocks.sizeLabel(t), false,
                function() Clocks.cycleSize(t) self:changed() end)
            UI.key(c, rx + rw - xw, ry, xw, rowH, "X", true, function()
                Clocks.remove(list, i)
                if #list == 0 then self.editing = false end
                self:changed()
            end)
        elseif clock then
            local lw = 64
            UI.key(c, rx, ry, lw, rowH, "-", false, on(Clocks.tick, -1))
            UI.key(c, rx + lw + 8, ry, rw - lw - 8, rowH, Clocks.isFull(t) and "FULL" or "+ SLICE", true,
                on(Clocks.tick, 1))
        else
            local kw = 90 * wide
            UI.key(c, rx, ry, kw, rowH, "- TICK", false, on(Clocks.adjust, -1))
            UI.key(c, rx + kw + 8, ry, kw, rowH, "+ TICK", false, on(Clocks.adjust, 1))
            local mark, roll = rx + 2 * (kw + 8), rx + rw - kw
            UI.key(c, mark, ry, (Clocks.hasRoll(t) and roll - 8 or rx + rw) - mark, rowH,
                "MARK +" .. Clocks.step(t.size), true, on(Clocks.tick, 1))
            if Clocks.canRoll(t) then
                UI.key(c, roll, ry, kw, rowH, "ROLL", false, function() Clocks.progressRoll(t) self:changed() end)
            elseif Clocks.hasRoll(t) then
                UI.keyOff(c, roll, ry, kw, rowH, "ROLL")
            end
        end
    end
    if #list < Clocks.MAX then
        local y = top + #list * (bandH + gap)
        local kw = (W - 2 * m - 16) / 3
        for i, a in ipairs({
            { "+ CLOCK", "4, 6 or 8 slices", "clock" },
            { "+ TRACK", "1 box a mark", "track", Clocks.PLAIN },
            { "+ VOW", "Ironsworn ranks", "track", Clocks.DANGEROUS },
        }) do
            local x = m + (i - 1) * (kw + 8)
            UI.key(c, x, y, kw, addKey, a[1], false, function() Clocks.add(list, a[3], a[4]) self:changed() end)
            c:text(x, y + addKey + 2, kw, 20, a[2], UI.TILE, { regular = true })
        end
    end
    if #list == 0 then
        c:para(m, top + 110, W - 2 * m, 170,
            "A clock fills slice by slice until its event happens. A track fills box by box as you go. "
            .. "A vow is Ironsworn's progress track: its rank says what a MARK adds, and you ROLL "
            .. "when you try to finish.", UI.BUTTON, { align = "center" })
    end
    UI.bottomBar(c, self.editing and "DONE" or "EDIT", function()
        self.editing = not self.editing and #list > 0
        self:refresh()
    end, "CLOSE", function() self:onClose() end, true)
end

return ClocksScreen
