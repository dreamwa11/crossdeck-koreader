-- Dice logs, for tests/check_dicelog.sh: the same saves, whole and damaged, as
-- the C++ there. Usage: luajit tests/dicelog_dump.lua RUNS
package.path = "crossdeck.koplugin/?.lua;" .. package.path
local Dice = require("crossdeck/dice")
local DiceLog = require("crossdeck/dicelog")
local x = 12345
local function rnd(n)
    x = x * 16807 % 2147483647
    return x % n
end
local function show(log)
    io.write(DiceLog.serialize(log))
    for _, r in ipairs(log) do print(Dice.total(r) .. "|" .. Dice.grouped(r)) end
end
for _ = 1, tonumber(arg[1]) do
    local log = {}
    for _ = 1, rnd(70) do
        local d = { pick = {}, value = {}, rolled = rnd(9) > 0 }
        for i = 1, rnd(13) do
            d.pick[i] = rnd(7)
            d.value[i] = 1 + rnd(Dice.SIDES[d.pick[i] + 1])
        end
        DiceLog.add(log, d)
        print(DiceLog.onTable(log, d) and 1 or 0)
    end
    show(log)
    local bytes = { DiceLog.serialize(log):byte(1, -1) }
    for _ = 1, 1 + rnd(40) do
        local at = rnd(#bytes)
        bytes[at + 1] = ("0123456789: \n\r\1\255"):byte(rnd(16) + 1)
    end
    for k, b in ipairs(bytes) do bytes[k] = string.char(b) end
    show(DiceLog.parse(table.concat(bytes)))
end
