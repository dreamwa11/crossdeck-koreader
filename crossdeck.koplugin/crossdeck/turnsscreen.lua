--[[--
Turns, as CrossDeck draws it: a card says whose turn it is and who comes next,
over the list, highest initiative first (the one whose turn it is in black).
Tapping someone opens a screen of their own: initiative - and +, a d20 roll,
rename, out of the fight, remove. Under the list: add, restart and remove all
(the last two ask twice), then Start, or Previous and Next turn. An empty list
says what to do in three steps.
--]]--

local Turns = require("crossdeck/turns")
local UI = require("crossdeck/ui")
local UIManager = require("ui/uimanager")

-- selected: whose screen is open, or 0 for the list. armed: "restart" or
-- "clear", tapped once.
local TurnsScreen = UI.Canvas:extend{ name = "crossdeck_turns", selected = 0, armed = nil }

function TurnsScreen:changed()
    if self.save then self.save() end
    self:refresh()
end

--- Opens someone's own screen, or the list with 0.
function TurnsScreen:select(i)
    self.selected, self.armed, self.focus = i, nil, nil
end

--- Asks for a name: for someone new (index nil) or to rename.
function TurnsScreen:askName(index)
    local t = self.state.turns
    local InputDialog = require("ui/widget/inputdialog")
    local dialog
    dialog = InputDialog:new{
        title = "Who is it?",
        input = index and t.e[index].name or "",
        input_hint = index and "" or ("Person " .. (#t.e + 1)),
        buttons = { {
            { text = "Cancel", id = "close", callback = function() UIManager:close(dialog) end },
            { text = index and "Save" or "Add", is_enter_default = true, callback = function()
                local name = dialog:getInputText()
                UIManager:close(dialog)
                if index then
                    -- Nothing typed keeps the name they have.
                    if name:match("%S") then Turns.rename(t, index, name) end
                else
                    if not name:match("%S") then name = "Person " .. (#t.e + 1) end
                    -- New people start at 10; the order is set with - and + or a roll.
                    self:select(Turns.add(t, name, 10) or 0)
                end
                self:changed()
            end },
        } },
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function TurnsScreen:act(a)
    local t = self.state.turns
    local i = self.selected
    local has = i >= 1 and i <= #t.e
    if a ~= self.armed then self.armed = nil end
    if a == "minus" or a == "plus" then
        if has then self.selected = Turns.setInit(t, i, t.e[i].init + (a == "plus" and 1 or -1)) end
    elseif a == "roll" then
        if has then self.selected = Turns.setInit(t, i, math.random(1, 20)) end
    elseif a == "name" then
        if has then self:askName(i) end
        return
    elseif a == "out" then
        if has then Turns.toggleOut(t, i) end
    elseif a == "remove" then
        if has then Turns.remove(t, i) end
        self:select(0)
    elseif a == "done" then
        self:select(0)
    elseif a == "add" then
        if #t.e < Turns.MAX then self:askName(nil) end
        return
    elseif a == "restart" or a == "clear" then
        if self.armed ~= a then
            self.armed = a
            self:refresh()
            return
        end
        self.armed = nil
        if a == "restart" then Turns.restart(t) else Turns.clear(t) end
        self.focus = nil
    elseif a == "prev" then
        Turns.previous(t)
    elseif a == "next" then
        Turns.next(t)
    end
    self:changed()
end

-- Back, Menu or Left from someone's screen goes to the list.
function TurnsScreen:onClose()
    if self.selected > 0 then
        self:act("done")
        return true
    end
    return UI.Canvas.onClose(self)
end

-- The page keys pass the turn on the list, and set the number on a person.
function TurnsScreen:onPageFwd()
    self:act(self.selected > 0 and "minus" or "next")
    return true
end

function TurnsScreen:onPageBack()
    self:act(self.selected > 0 and "plus" or "prev")
    return true
end

function TurnsScreen:draw(c)
    local t = self.state.turns
    if self.selected > #t.e then self.selected = 0 end
    -- 0 on a 3:4 screen, 1 on one as tall as CrossDeck's: what is between grows with it.
    self.k = math.max(0, math.min(1, (c.H - 640) / 160))
    if self.selected > 0 then return self:drawPerson(c) end
    if #t.e == 0 then return self:drawEmpty(c) end
    return self:drawList(c)
end

-- The loud key along the bottom. Returns its top.
local function turnKey(self, c, x, label, a)
    local h = 52 + 8 * self.k
    local y = c.H - 14 - 10 * self.k - h
    UI.storyButton(c, x, y, c.W - UI.MARGIN - x, h, label, true, function() self:act(a) end, UI.UI)
    return y, h
end

-- Nobody yet: what to do, in three steps.
function TurnsScreen:drawEmpty(c)
    local m, W = UI.MARGIN, c.W
    local y = UI.storyTitle(c, "Turns") + 30
    local disc = 48
    local tx = m + disc + 18
    for i, step in ipairs({ "Add everyone in the fight.",
        "Give each an initiative, or roll a d20. The highest goes first.",
        "Press Start. Next turn moves to the next one." }) do
        c:fill(m, y, disc, disc, UI.BLACK, disc / 2)
        c:text(m, y, disc, disc, tostring(i), UI.UI, { color = UI.WHITE })
        local h = c:para(tx, 0, W - m - tx, nil, step, UI.UI, { measure = true })
        c:para(tx, y + (disc - h) / 2, W - m - tx, nil, step, UI.UI)
        y = y + 108
    end
    local by = turnKey(self, c, m, "+ Add someone", "add")
    c.defaultFocus = { x = m, y = by }
end

function TurnsScreen:drawList(c)
    local t, k = self.state.turns, self.k
    local m, W = UI.MARGIN, c.W
    local inner = W - 2 * m
    local started = t.current > 0
    -- The round, level with the title.
    local y = UI.storyTitle(c, "Turns")
    if started then c:text(W / 2, 12, W / 2 - m, 54, "Round " .. t.round, UI.UI, { align = "right" }) end
    -- A tap anywhere else lets go of a key that asks twice.
    c:hot(0, y, W, c.H - y, function()
        if self.armed then
            self.armed = nil
            self:refresh()
        end
    end, true)

    -- The card: whose turn it is and who comes after, or who will start.
    local cardH = 94 + 30 * k
    local up, newRound = Turns.upNext(t)
    local big = started and t.e[t.current].name or #t.e == 1 and "1 person" or #t.e .. " people"
    local after
    if not up then
        after = "Everyone is out"
    elseif not started then
        after = t.e[up].name .. " goes first"
    else
        after = "Then " .. t.e[up].name .. (newRound and ", round " .. (t.round + 1) or "")
    end
    local cx, cw = m + 16, inner - 32
    c:stroke(m, y, inner, cardH, 2, UI.BLACK, 12)
    UI.smallLabel(c, cx, y + 6 + 2 * k, cw, started and "NOW" or "READY")
    c:text(cx, y + 26 + 6 * k, cw, 38 + 10 * k, big, c:fit(big, cw, { UI.DISPLAY, UI.UI }), { align = "left" })
    c:text(cx, y + cardH - 32 - 4 * k, cw, 26, after, UI.BUTTON, { align = "left", regular = true })
    y = y + cardH + 6 + 6 * k

    -- What the numbers are, and that a name is a button.
    UI.smallLabel(c, m, y, inner / 2, "INITIATIVE")
    UI.smallLabel(c, W / 2 - 40, y, W / 2 + 40 - m, "TAP A NAME TO CHANGE IT", "right")
    y = y + 24

    -- The turn: one big key to start, then the turn before and the next.
    local turnTop, turnH
    if started then
        local pw = 124
        turnTop, turnH = turnKey(self, c, m + pw + 12, "Next turn", "next")
        UI.storyButton(c, m, turnTop, pw, turnH, "Previous", false, function() self:act("prev") end)
        c.defaultFocus = { x = m + pw + 12, y = turnTop }
    else
        turnTop = turnKey(self, c, m, "Start", "next")
        c.defaultFocus = { x = m, y = turnTop }
    end
    local actH = 42 + 6 * k
    local actTop = turnTop - 8 - 4 * k - actH

    local rowH = math.min(56, (actTop - 6 - 4 * k - y) / #t.e)
    local gap = rowH >= 46 and 6 or 4
    local boxW = 64
    local size = rowH >= 46 and UI.UI or UI.BUTTON
    local tagH = math.min(24, rowH - gap - 6)
    for i, e in ipairs(t.e) do
        local ry, h = y + (i - 1) * rowH, rowH - gap
        local now = i == t.current
        local ink = now and UI.WHITE or UI.BLACK
        -- Whose turn it is: the row in black, and tagged.
        if now then
            c:fill(m, ry, inner, h, UI.BLACK, 8)
        else
            c:stroke(m, ry, inner, h, 2, UI.BLACK, 8)
        end
        c:text(m, ry, boxW, h, tostring(e.init), size, { color = ink })
        c:fill(m + boxW, ry + 6, 2, h - 12, ink)
        local tag = e.out and "OUT" or now and "NOW" or nil
        local tagW = tag and c:textWidth(tag, UI.TILE) + 16 or 0
        local nx = m + boxW + 14
        local room = W - m - nx - 12 - (tag and tagW + 10 or 0)
        c:text(nx, ry, room, h, e.name, size, { align = "left", color = ink, regular = true })
        if e.out then
            -- Out: struck through, and said.
            c:fill(nx, ry + h / 2, math.min(c:textWidth(e.name, size, true), room), 2, ink)
        end
        if tag then
            if now then c:fill(W - m - 10 - tagW, ry + (h - tagH) / 2, tagW, tagH, UI.WHITE, 5) end
            c:text(W - m - 10 - tagW, ry, tagW, h, tag, UI.TILE)
        end
        c:hot(m, ry, inner, h, function()
            self:select(i)
            self:refresh()
        end)
    end

    -- The list's own keys; Restart only once there is a fight to restart. Each
    -- is as wide as its words ask, with the same room around them.
    local acts = {}
    if #t.e < Turns.MAX then table.insert(acts, { "add", "+ Add" }) end
    if started then table.insert(acts, { "restart", "Restart" }) end
    table.insert(acts, { "clear", "Remove all" })
    local pad = inner - (#acts - 1) * 8
    for _, a in ipairs(acts) do
        a.w = c:textWidth(a[2], UI.BUTTON)
        pad = pad - a.w
    end
    local kx = m
    for i, a in ipairs(acts) do
        local w = i == #acts and W - m - kx or a.w + pad / #acts
        local sure = self.armed == a[1]
        UI.storyButton(c, kx, actTop, w, actH, sure and "Sure?" or a[2], sure, function() self:act(a[1]) end)
        kx = kx + w + 8
    end
end

-- One person: their initiative, large, and everything that can change.
function TurnsScreen:drawPerson(c)
    local e, k = self.state.turns.e[self.selected], self.k
    local m, W = UI.MARGIN, c.W
    local inner = W - 2 * m
    local y = UI.storyTitle(c, e.name, nil, true)
    UI.smallLabel(c, m, y, inner, "INITIATIVE")
    y = y + 24 + 4 * k
    local step = 88 + 12 * k
    UI.storyButton(c, m, y, step, step, "-", false, function() self:act("minus") end, UI.LARGE)
    UI.storyButton(c, W - m - step, y, step, step, "+", false, function() self:act("plus") end, UI.LARGE)
    c:text(m + step, y, inner - 2 * step, step, tostring(e.init), UI.HUGE)
    c.defaultFocus = { x = W - m - step, y = y }
    y = y + step + 10 + 2 * k
    local h = 50 + 6 * k
    local function key(label, a)
        UI.storyButton(c, m, y, inner, h, label, false, function() self:act(a) end)
        y = y + h
    end
    key("Roll a d20", "roll")
    y = y + 20 + 14 * k
    key("Rename", "name")
    y = y + 10
    key(e.out and "Back in the fight" or "Out of the fight", "out")
    if not e.out then
        c:text(m, y + 3, inner, 20, "Skipped until you bring them back in.", UI.TILE, { regular = true })
    end
    y = y + 26 + 6 * k
    key("Remove from the list", "remove")
    turnKey(self, c, m, "Done", "done")
end

return TurnsScreen
