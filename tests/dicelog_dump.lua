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
    for _, r in ipairs(log) do 
        print(Dice.total(r) .. "|" .. Dice.grouped(r) .. "|" .. Dice.result(r, true) .. "|" .. Dice.formula(r))
        for _, totals in ipairs({ false, true }) do
            for _, p in ipairs(Dice.parts(r, totals, "  ")) do print(p.value .. " = " .. p.name) end
        end
    end
end
local size = Dice.FIRST_SIZE
for _ = 1, 20000 do
    size = Dice.resize(size, ({ -100, -10, -1, 1, 10, 100 })[rnd(6) + 1])
    print(size)
end
for _ = 1, tonumber(arg[1]) do
    local log = {}
    for _ = 1, rnd(70) do
        local d = { pick = {}, value = {}, rolled = rnd(9) > 0 }
        for i = 1, rnd(13) do
            local which = rnd(12)
            d.pick[i] = which < 9 and which or Dice.of(({ 2, 13, 1000 })[which - 8])
            d.value[i] = 1 + rnd(Dice.sides(d.pick[i]))
        end
        DiceLog.add(log, d)
        print(DiceLog.onTable(log, d) and 1 or 0)
    end
    show(log)
    local bytes = { DiceLog.serialize(log):byte(1, -1) }
    for _ = 1, 1 + rnd(40) do
        local at = rnd(#bytes)
        bytes[at + 1] = ("0123456789: \n\r\1\255F+-66"):byte(rnd(21) + 1)
    end
    for k, b in ipairs(bytes) do bytes[k] = string.char(b) end
    show(DiceLog.parse(table.concat(bytes)))
end
