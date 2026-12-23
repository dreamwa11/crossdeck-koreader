-- Dice: adding, removing, rolling, the earlier totals. Usage: luajit tests/dice_test.lua
package.path = "crossdeck.koplugin/?.lua;" .. package.path
local Dice = require("crossdeck/dice")
local d = Dice.new()
assert(Dice.formula(d) == "2d6" and not d.rolled)
assert(Dice.add(d, 5) and Dice.formula(d) == "2d6 + 1d20")
for _ = 1, 9 do Dice.add(d, 0) end
assert(#d.pick == 12 and not Dice.add(d, 0), "twelve at most")
for _ = 1, 200 do
    Dice.roll(d)
    for i, k in ipairs(d.pick) do assert(d.value[i] >= 1 and d.value[i] <= Dice.SIDES[k + 1]) end
end
assert(#d.totals == Dice.HISTORY, "six earlier totals")
Dice.remove(d, 1)
assert(#d.pick == 11 and #d.value == 11 and d.rolled)
Dice.clear(d)
assert(#d.pick == 0 and not d.rolled)
Dice.roll(d)
assert(not d.rolled, "nothing to roll")
assert(Dice.valid(Dice.new()) and not Dice.valid({ pick = { 9 }, value = {}, totals = {} }))

-- dF, d66 and any other size, after CrossDeck's host-tests/dicelog.
local F, S = Dice.FATE, Dice.D66
assert(Dice.of(20) == 5 and Dice.of(13) == 1013 and Dice.sides(Dice.of(1000)) == 1000)
for kind, want in pairs({ [0] = true, [6] = true, [F] = true, [S] = true, [1013] = true, [1002] = true, [2000] = true,
    [9] = false, [-1] = false, [1001] = false, [1006] = false, [1066] = false, [2001] = false, [1.5] = false }) do
    assert(Dice.isKind(kind) == want, kind)
end
local seen, want = {}, {}
for v = 1, 36 do seen[v] = Dice.face(S, v) end
for a = 1, 6 do for b = 1, 6 do table.insert(want, a .. b) end end
assert(table.concat(seen, " ") == table.concat(want, " "))
local function bag(...)
    local b = { pick = {}, value = {}, rolled = true, totals = {} }
    for i, die in ipairs({ ... }) do b.pick[i], b.value[i] = die[1], die[2] end
    return b
end
local mixed = bag({ 1, 4 }, { S, 17 }, { 1013, 11 }, { F, 3 }, { 1, 5 }, { F, 3 })
assert(Dice.total(mixed) == 20 and Dice.formula(mixed) == "2d6 + 1d13 + 2dF + 1d66")
assert(Dice.result(mixed, true) == "20 | +2 | 35" and Dice.result(mixed, false) == "4 5 | 11 | + + | 35")
local parts = Dice.parts(mixed, true)
assert(#parts == 3 and parts[1].name == "2d6 + 1d13" and parts[1].count == 3 and parts[2].name == "2dF")
assert(Dice.result(bag({ F, 1 }, { F, 1 }, { F, 2 }), true) == "-2")
assert(Dice.result(bag({ F, 1 }, { F, 3 }, { F, 2 }), true) == "0")
assert(Dice.result(bag({ S, 1 }, { S, 36 }), true) == "11 66")
-- Every face comes up, and nothing else.
d = Dice.new()
d.pick = { F, S, 1013, 1002, 2000 }
local hits = { {}, {}, {}, {}, {} }
for _ = 1, 60000 do
    Dice.roll(d)
    for i, v in ipairs(d.value) do hits[i][v] = (hits[i][v] or 0) + 1 end
end
for i, k in ipairs(d.pick) do
    local all = 0
    for v = 1, Dice.sides(k) do
        assert(hits[i][v] > 60000 / Dice.sides(k) / 3)
        all = all + hits[i][v]
    end
    assert(all == 60000)
end
-- The size: 2 to 1000, and past 66 either way.
assert(Dice.resize(65, 1) == 67 and Dice.resize(67, -1) == 65 and Dice.resize(56, 10) == 67)
assert(Dice.resize(65, -100) == 2 and Dice.resize(990, 100) == 1000)

-- The save. A bag of the row's dice is saved as it always was.
local old = { pick = { 1, 5, 6 }, value = { 3, 14, 100 }, rolled = true, totals = { 7, 1200 } }
local b, size = Dice.fromSave(old, nil)
assert(b == old and size == 13)
local row, more = Dice.toSave(b, size)
assert(row == old and more == nil)
row, more = Dice.toSave(b, 20)
assert(row == old and more.size == 20 and more.pick == nil)
b, size = Dice.fromSave(row, more)
assert(b == old and size == 20)
-- Others: an older version finds the row's; this one finds them all, in order.
for _, rolled in ipairs({ true, false }) do
    if not rolled then mixed.value, mixed.rolled = {}, false end
    row, more = Dice.toSave(mixed, 113)
    assert(#row.pick == 2 and row.pick[1] == 1 and row.pick[2] == 1 and row.rolled == rolled)
    b, size = Dice.fromSave(row, more)
    assert(size == 113 and b.rolled == rolled and Dice.formula(b) == Dice.formula(mixed)
        and Dice.grouped(b) == Dice.grouped(mixed) and #b.pick == 6 and b.pick[2] == S)
end
-- Damage leaves the row's dice, and so does a row an older version has rolled since.
row = bag({ 1, 4 })
for _, bad in ipairs({ { size = 66 }, "x", { size = 13, pick = { 1, 1006 }, value = { 4, 3 }, rolled = true },
    { size = 13, pick = { 1, F }, value = { 4, 4 }, rolled = true }, { size = 13, pick = { 1, F }, value = { 4 }, rolled = true },
    { size = 13, pick = { 1, F }, value = { 4, 1 } }, { size = 13, pick = { 1, F }, value = { 5, 1 }, rolled = true },
    { size = 13, pick = { F }, value = { 1 }, rolled = true } }) do
    b, size = Dice.fromSave(row, bad)
    assert(b == row and size == 13)
end
print("dice: ok")
