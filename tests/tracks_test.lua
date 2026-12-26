-- Progress tracks: what each press does, plain tracks, and saves from before
-- them. After CrossDeck's host-tests/tracks. Usage: luajit tests/tracks_test.lua
package.path = "crossdeck.koplugin/?.lua;" .. package.path
local Clocks = require("crossdeck/clocks")

-- What a MARK adds at each rank, and a correction by one box or one tick.
for rank, w in ipairs({ { 12, "TROUBLESOME: 3 BOXES A MARK" }, { 8, "DANGEROUS: 2 BOXES A MARK" },
    { 4, "FORMIDABLE: 1 BOX A MARK" }, { 2, "EXTREME: 2 TICKS A MARK" }, { 1, "EPIC: 1 TICK A MARK" },
    { 4, "PLAIN: 1 BOX A MARK" } }) do
    local list = Clocks.new()
    assert(Clocks.add(list, "track", rank - 1))
    local k = list[1]
    assert(Clocks.tick(k, 1) and k.filled == w[1] and Clocks.stepLine(k) == w[2])
    k.filled, k.result = 17, "weak"
    assert(Clocks.adjust(k, -4) and k.filled == 13 and k.result == nil)
    assert(Clocks.adjust(k, 1) and k.filled == 14)
    k.filled = 2
    assert(Clocks.adjust(k, -4) and k.filled == 0 and not Clocks.adjust(k, -1))
    k.filled = 39
    assert(Clocks.adjust(k, 4) and k.filled == 40 and not Clocks.adjust(k, 1))
end
local list = Clocks.new()
Clocks.add(list, "clock")
assert(not Clocks.adjust(list[1], 1) and list[1].filled == 0)

-- The state in words, with no ticks when there are none.
local k = { kind = "track", size = 1, filled = 16, name = 0 }
for ticks, want in pairs({ [16] = "4 BOXES", [14] = "3 BOXES, 2 TICKS", [5] = "1 BOX, 1 TICK", [0] = "0 BOXES" }) do
    k.filled = ticks
    assert(Clocks.status(k) == want)
end

-- Plain tracks: their names, no roll, and in and out of the ranks.
list = Clocks.new()
for _ = 1, 3 do Clocks.add(list, "track") end
Clocks.add(list, "track", Clocks.DANGEROUS)
local names = {}
for i, t in ipairs(list) do names[i] = Clocks.name(t) end
assert(table.concat(names, " ") == "PROJECT TASK PROMISE VOW")
Clocks.progressRoll(list[1])
assert(list[1].result == nil and list[1].dice == nil)
Clocks.progressRoll(list[4])
assert(list[4].result == nil and Clocks.note(list[4]) == "ROLL needs a full box")
list[4].filled = 4
Clocks.progressRoll(list[4], function(n) return n - 1 end)
assert(Clocks.status(list[4]) == "MISS" and Clocks.note(list[4]) == "1 box vs 10 and 10")
list[4].filled = 9
for _ = 1, 3 do Clocks.cycleSize(list[4]) end
assert(Clocks.sizeLabel(list[4]) == "EPIC" and list[4].result, "a roll stays from rank to rank")
Clocks.cycleSize(list[4])
assert(Clocks.sizeLabel(list[4]) == "PLAIN" and list[4].filled == 9 and list[4].result == nil)
Clocks.cycleSize(list[4])
assert(Clocks.sizeLabel(list[4]) == "TROUBLESOME" and list[4].filled == 9)

-- Trackers as every version before plain tracks saved them.
local old = {
    { kind = "clock", size = 6, filled = 2, name = 1 },
    { kind = "track", size = 1, filled = 9, name = 0 },
    { kind = "track", size = 4, filled = 40, name = 7, result = "strong", dice = { 2, 9 } },
    { kind = "track", size = 0, filled = 12, name = 2 },
}
assert(Clocks.valid(old))
local want = { { "ALARM", "SIZE 6", "2 OF 6" }, { "VOW", "DANGEROUS", "2 BOXES, 1 TICK" },
    { "DEBT", "EPIC", "STRONG HIT" }, { "FIGHT", "TROUBLESOME", "3 BOXES" } }
for i, w in ipairs(want) do
    assert(Clocks.name(old[i]) == w[1] and Clocks.sizeLabel(old[i]) == w[2] and Clocks.status(old[i]) == w[3])
end
assert(not Clocks.valid({ { kind = "track", size = 6, filled = 0, name = 0 } }), "a rank there is none of")
assert(Clocks.fromSave(old) == old and Clocks.length(old[2]) == 10 and Clocks.note(old[3]) == "10 boxes vs 2 and 9")
for _, t in ipairs(old) do assert(t.length == nil) end

-- Length: 1 to 10, round both ways, never shorter than what is in it.
list = Clocks.new()
Clocks.add(list, "track", 2)
k = list[1]
assert(Clocks.length(k) == 10 and Clocks.hasRoll(k) and not Clocks.canRoll(k) and Clocks.canStretch(k))
assert(Clocks.stretch(k, 1) and Clocks.length(k) == 1 and Clocks.stretch(k, -1) and Clocks.length(k) == 10)
for _ = 1, 4 do assert(Clocks.stretch(k, 1)) end
assert(k.length == 4 and not Clocks.hasRoll(k))
for _ = 1, 6 do Clocks.tick(k, 1) end
assert(k.filled == 16 and Clocks.isFull(k) and not Clocks.adjust(k, 1))
Clocks.progressRoll(k)
assert(k.result == nil and Clocks.adjust(k, -1) and k.filled == 15)
assert(Clocks.stretch(k, -1) and Clocks.length(k) == 10 and Clocks.stretch(k, 1) and k.length == 4 and k.filled == 15)
Clocks.stretch(k, -1)
Clocks.progressRoll(k)
assert(k.result and Clocks.stretch(k, -1) and k.length == 9 and k.result == nil)
k.length, k.filled = nil, 37
assert(not Clocks.canStretch(k) and not Clocks.stretch(k, 1) and not Clocks.stretch(k, -1))
Clocks.add(list, "clock")
assert(not Clocks.stretch(list[2], 1))
-- Read back: a length that cannot be, or that is filled past, is ten boxes.
local function read(length, filled, kind)
    return Clocks.fromSave({ { kind = kind or "track", size = 4, filled = filled, name = 10, length = length } })[1]
end
assert(read(3, 11).length == 3 and Clocks.name(read(3, 11)) == "PROMISE")
for _, bad in ipairs({ 0, 11, 2.5, "3" }) do assert(read(bad, 4).length == nil and read(bad, 4).filled == 4) end
assert(read(2, 11).length == nil and read(3, 2, "clock").length == nil)
print("tracks: ok")
