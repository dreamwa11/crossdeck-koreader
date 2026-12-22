-- Cards, Tarot, Hit Points, Clocks, and what My tables keeps. Usage: luajit tests/tools_test.lua
package.path = "crossdeck.koplugin/?.lua;" .. package.path
local Cards = require("crossdeck/cards")
local Clocks = require("crossdeck/clocks")
local HP = require("crossdeck/hitpoints")

-- Playing cards: 52, or 54 with jokers; every card once; the strip keeps five.
local s = Cards.newPlaying()
assert(s.deck.size == 52 and #s.deck.order == 52)
s.jokers = true
Cards.shuffle(s.deck, false, s)
local seen = {}
for _ = 1, 54 do
    assert(Cards.draw(s.deck, 1, false) == 1)
    local id = s.deck.current[1].id
    assert(not seen[id] and id >= 0 and id < 54 and not s.deck.current[1].reversed)
    seen[id] = true
end
assert(Cards.draw(s.deck, 1, false) == 0 and #s.deck.history == 5)
assert(Cards.name(0, false) == "ACE OF SPADES" and Cards.name(53, false) == "JOKER"
    and Cards.name(25, false) == "KING OF HEARTS")

-- Tarot: the three arcana settings, the spread, names.
local t = Cards.newTarot()
assert(t.deck.size == 78 and t.deck.back == Cards.TAROT_BACK)
t.arcana = 1
Cards.shuffle(t.deck, true, t)
assert(t.deck.size == 22)
for _, id in ipairs(t.deck.order) do assert(id < 22) end
t.arcana = 2
Cards.shuffle(t.deck, true, t)
assert(t.deck.size == 56)
for _, id in ipairs(t.deck.order) do assert(id >= 22) end
assert(Cards.draw(t.deck, 3, true, true) == 3 and #t.deck.current == 3)
assert(Cards.name(17, true) == "THE STAR" and Cards.name(22 + 14 + 6, true) == "SEVEN OF CUPS")
assert(Cards.validDeck(t.deck, 78) and not Cards.validDeck({ order = { 99 } }, 78))

-- Hit points: clamped, the first counter's last eight changes, starts, names.
local h = HP.new()
HP.add(h, 1, -5); HP.add(h, 1, 1)
assert(h.value[1] == 16 and HP.changesLine(h) == "-5  +1")
for _ = 1, 10 do HP.add(h, 1, 1) end
assert(#h.change == HP.CHANGES)
HP.add(h, 2, -2000)
assert(h.value[2] == -HP.MAX and #h.change == HP.CHANGES)
HP.nextStart(h, 1)
assert(h.start[1] == 21 and h.value[1] == 21 and #h.change == 0)
HP.rename(h, 2, "Ogre chieftain of the hills")
assert(h.name[2] == "Ogre chieftain o" and HP.nameOf(h, 3) == "FOE 2")
HP.rename(h, 2, "Åsa Ödmansson-Lindqvist")
assert(#h.name[2] <= HP.NAME_BYTES and h.name[2]:sub(-1):byte() < 0xC0, "no half a character")

-- Clocks and tracks: up to four, names not repeated, slices, marks by rank, rolls.
local list = Clocks.new()
assert(Clocks.add(list, "clock") and Clocks.add(list, "clock") and Clocks.add(list, "track") and Clocks.add(list, "track"))
assert(not Clocks.add(list, "clock") and Clocks.name(list[2]) == "ALARM" and Clocks.name(list[4]) == "JOURNEY")
local c = list[1]
for _ = 1, 6 do Clocks.tick(c, 1) end
assert(c.filled == 4 and Clocks.isFull(c) and Clocks.status(c) == "FULL: IT HAPPENS")
Clocks.cycleSize(c)
assert(c.size == 6 and not Clocks.isFull(c))
local k = list[3]
assert(Clocks.sizeLabel(k) == "DANGEROUS")
for _ = 1, 3 do Clocks.tick(k, 1) end
assert(k.filled == 24 and Clocks.status(k) == "6 BOXES, 0 TICKS")
Clocks.progressRoll(k, function() return 4 end) -- both dice 5
assert(k.result == "strong" and Clocks.status(k) == "STRONG HIT: 6 vs 5, 5")
Clocks.tick(k, -1)
assert(k.filled == 16 and k.result == nil)
k.size = 4 -- epic: one tick a mark
Clocks.tick(k, 1)
assert(Clocks.status(k) == "4 BOXES, 1 TICK")
k.filled = 4
assert(Clocks.status(k) == "1 BOX, 0 TICKS")

-- Dice by kind: smallest die first, in the order picked.
local Dice = require("crossdeck/dice")
assert(Dice.grouped({ pick = { 3, 1, 3 }, value = { 3, 4, 8 } }) == "4 | 3 8")

-- My tables: which oracles show. The last one stays on.
local MyTables = require("crossdeck/mytables")
local o = MyTables.newOptions()
for i = 1, 6 do assert(MyTables.toggle(o, i)) end
assert(not MyTables.toggle(o, 7) and MyTables.shows(o, 7) and MyTables.visible(o, 1) == 7)
assert(MyTables.toggle(o, 2) and MyTables.visible(o, 1) == 2 and MyTables.visible(o, 3) == 7)
o.mine, o.total, o.file, o.table = true, false, "My valley.txt", "Who?"
for i = 1, 8 do MyTables.keepRoll(o, "4 | " .. i) end
local b = MyTables.readOptions(o)
assert(b.mine and not b.total and b.file == o.file and #b.rolls == 6 and b.rolls[6] == "4 | 8" and not b.hidden.scifi
    and b.hidden.recluse)
-- A save from before My tables, one from a newer version, one with all hidden.
b = MyTables.readOptions(nil)
assert(b.total and not b.mine and next(b.hidden) == nil and #MyTables.validLog(nil) == 0)
b = MyTables.readOptions({ hidden = { sparkle = true, recluse = true }, glitter = 1 })
assert(b.hidden.recluse and not b.hidden.sparkle)
-- Settings from before Mythic: it shows, and nothing else changes.
b = MyTables.readOptions({ hidden = { fantasy = true, scifi = true, mystery = true, onepage = true, recluse = true },
    mine = true, total = true, file = "a.txt", table = "b" })
assert(MyTables.shows(b, MyTables.MYTHIC) and MyTables.inUse(b, 0) == MyTables.MINE and MyTables.ORACLES[MyTables.MINE] == "mytables")
b = MyTables.readOptions({ mine = false, mythic = true })
assert(MyTables.inUse(b, 2) == MyTables.MYTHIC and MyTables.inUse(MyTables.newOptions(), 2) == 3)
b = MyTables.readOptions({ mine = true, mythic = true })
assert(b.mine and not b.mythic)
local all = {}
for _, n in ipairs(MyTables.ORACLES) do all[n] = true end
assert(next(MyTables.readOptions({ hidden = all }).hidden) == nil)

-- The log: thirty rolls kept, set among the readings by when they came.
local lib, rolls, readings = MyTables.newLibrary(), {}, {}
MyTables.scan(lib, "T.txt", "a\nb\nc\n")
local function roll(n) MyTables.add(rolls, MyTables.look(lib.table[1], n)) end
local function read(name) table.insert(readings, name) MyTables.readingLogged(rolls) end
read("r1") roll(1) roll(2) read("r2") roll(3)
local order = {}
for _, e in ipairs(MyTables.merged(readings, rolls)) do table.insert(order, e.reading or e.roll.text) end
assert(table.concat(order, " ") == "c r2 b a r1")
-- Mythic's among them.
local Mythic = require("crossdeck/mythic")
local my = Mythic.new()
readings, rolls = {}, {}
local function say(name) table.insert(readings, name) MyTables.readingLogged(rolls) Mythic.readingLogged(my) end
local function throw(n) roll(n) Mythic.rollLogged(my) end
say("r1") Mythic.words(my, 0) throw(1) say("r2") Mythic.scene(my) Mythic.words(my, 1) throw(2) say("r3") Mythic.event(my)
order = {}
for _, e in ipairs(MyTables.merged(readings, rolls, my.log)) do
    table.insert(order, e.reading or e.roll and e.roll.text or "m" .. e.mythic.kind)
end
assert(table.concat(order, " ") == "m2 r3 b m3 m1 r2 a m3 r1", table.concat(order, " "))
rolls = {}
for n = 1, 3 do roll(n) end
table.insert(rolls, { number = 5 })
assert(#MyTables.validLog(rolls) == 3, "nonsense costs only its own line")
rolls[4] = nil
for _ = 1, 40 do roll(1) end
assert(#rolls == MyTables.LOG)

-- Every number a table can roll, and a d66 only shows sixes.
for _ = 1, 500 do
    local v = MyTables.rollNumber({ style = "d66", sides = 66 })
    assert(v >= 11 and v <= 66 and v % 10 >= 1 and v % 10 <= 6)
end
print("tools: ok")
