--[[--
The dice rolled before: the last fifty rolls, every die and its face, so the
log can say what made a total. Ported from CrossDeck's
src/apps_local/tabletop/DiceLog.cpp, with the same save;
tests/check_dicelog.sh compares the two.

A log is a list of rolls, newest last. A roll is dice as dice.lua has them, so
Dice.total, Dice.grouped and Dice.formula all read one.
--]]--

local Dice = require("crossdeck/dice")

local DiceLog = {}

DiceLog.ROLLS = 50

local function push(log, r)
    table.insert(log, r)
    while #log > DiceLog.ROLLS do table.remove(log, 1) end
end

--- Adds the dice on the table, once they have been rolled.
function DiceLog.add(log, d)
    if not d.rolled or #d.pick == 0 then return end
    local r = { pick = {}, value = {}, rolled = true }
    for i, kind in ipairs(d.pick) do r.pick[i], r.value[i] = kind, d.value[i] end
    push(log, r)
end

--- Whether the newest roll is the one on the table.
function DiceLog.onTable(log, d)
    local r = log[#log]
    if not r or not d.rolled or #r.pick ~= #d.pick then return false end
    for i, kind in ipairs(d.pick) do
        if r.pick[i] ~= kind or r.value[i] ~= d.value[i] then return false end
    end
    return true
end

--- "dice 1", then a roll a line, each die its sides and its face:
-- "6:3 6:5 20:14", and "F:+" and "66:35" for a dF and a d66.
function DiceLog.serialize(log)
    local out = { "dice 1" }
    for _, r in ipairs(log) do
        local dice = {}
        for i, kind in ipairs(r.pick) do dice[i] = Dice.name(kind):sub(2) .. ":" .. Dice.face(kind, r.value[i]) end
        table.insert(out, table.concat(dice, " "))
    end
    return table.concat(out, "\n") .. "\n"
end

local FATE = { ["-"] = 1, ["0"] = 2, ["+"] = 3 }

-- One die at `at`: its kind, its value and where it ends; nil when it is none.
local function parseDie(line, at)
    local mark, after = line:match("^F:([-0+])()", at)
    if mark then return Dice.FATE, FATE[mark], after end
    local sides, face
    sides, face, after = line:match("^(%d%d?%d?%d?):(%d%d?%d?%d?)()", at)
    sides, face = tonumber(sides), tonumber(face)
    if not sides then return nil end
    if sides == 66 then
        local tens, ones = math.floor(face / 10), face % 10
        if tens < 1 or tens > 6 or ones < 1 or ones > 6 then return nil end
        return Dice.D66, (tens - 1) * 6 + ones, after
    end
    if sides < Dice.MIN_SIDES or sides > Dice.MAX_SIDES or face < 1 or face > sides then return nil end
    return Dice.of(sides), face, after
end

-- A line of dice, or nil when it is not one.
local function parseLine(line)
    local r, at = { pick = {}, value = {}, rolled = true }, 1
    while at <= #line do
        if #r.pick == Dice.MAX then return nil end
        local kind, value, after = parseDie(line, at)
        if not kind then return nil end
        table.insert(r.pick, kind)
        table.insert(r.value, value)
        if after <= #line and line:sub(after, after) ~= " " then return nil end
        at = after + 1
    end
    return #r.pick > 0 and r or nil
end

--- Reads a save. A line that cannot be is dropped alone.
function DiceLog.parse(text)
    local log = {}
    if type(text) ~= "string" then return log end
    for line in (text .. "\n"):gmatch("(.-)\n") do
        local r = parseLine(line:match("^[^\r]*"))
        if r then push(log, r) end
    end
    return log
end

return DiceLog
