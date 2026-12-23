-- The dice log: CrossDeck's host-tests/dicelog/test_dicelog.cpp, in Lua.
-- Usage: luajit tests/dicelog_test.lua
package.path = "crossdeck.koplugin/?.lua;" .. package.path
local Dice = require("crossdeck/dice")
local DiceLog = require("crossdeck/dicelog")

-- What it keeps.
local d, log = Dice.new(), {}
Dice.clear(d)
DiceLog.add(log, d)
Dice.add(d, 1)
Dice.add(d, 5)
DiceLog.add(log, d)
assert(#log == 0, "nothing until it is rolled")
for i = 1, 120 do
    Dice.roll(d)
    DiceLog.add(log, d)
    assert(#log == math.min(i, DiceLog.ROLLS) and DiceLog.onTable(log, d))
    assert(Dice.total(log[#log]) == Dice.total(d) and Dice.grouped(log[#log]) == Dice.grouped(d))
end
-- Taking a die away, or adding one, leaves something else on the table; the
-- log keeps its own copy.
local before = DiceLog.serialize(log)
Dice.remove(d, 1)
assert(not DiceLog.onTable(log, d))
Dice.clear(d)
assert(DiceLog.serialize(log) == before and not DiceLog.onTable(log, d))
local back = DiceLog.parse(before)
assert(DiceLog.serialize(back) == before and #back == DiceLog.ROLLS)

-- The file.
log = DiceLog.parse("dice 1\n6:3 6:5 20:14\n1:1\n6:7\n6:0\n4:4\n\n100:100\r\n6:3,\n6:1 6:1 6:1 6:1 6:1 6:1 6:1 6:1 6:1 "
    .. "6:1 6:1 6:1 6:1")
assert(DiceLog.serialize(log) == "dice 1\n6:3 6:5 20:14\n4:4\n100:100\n")
assert(#DiceLog.parse("") == 0 and #DiceLog.parse(nil) == 0 and #DiceLog.parse({}) == 0)
while Dice.add(d, 6) do end
d.rolled = true
for i = 1, Dice.MAX do d.value[i] = 100 end
for _ = 1, DiceLog.ROLLS do DiceLog.add(log, d) end
back = DiceLog.parse(DiceLog.serialize(log))
assert(DiceLog.serialize(back) == DiceLog.serialize(log) and #back == DiceLog.ROLLS and Dice.total(back[1]) == 1200)

-- dF, d66 and any other size.
local special = "dice 1\n6:4 66:35 13:11 F:+ 6:5 F:+\n"
back = DiceLog.parse(special .. "66:17\n66:70\nF:2\nF\n1001:3\n1:1\n1000:1000\n13:14\n")
assert(DiceLog.serialize(back) == special .. "1000:1000\n")
assert(Dice.result(back[1], true) == "20 | +2 | 35" and Dice.grouped(back[1]) == "4 5 | 11 | + + | 35")

print("dice log: ok")
