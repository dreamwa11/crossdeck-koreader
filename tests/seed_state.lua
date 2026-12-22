-- Writes a busy CrossDeck state for screenshots: twelve rolled dice and an
-- oracle log ending on a long reading. Usage: luajit tests/seed_state.lua OUT
-- SEED, words with commas between, changes parts of it: mine (the oracle on My
-- tables), grouped (Dice with TOTAL off), clocks3 and clocks4 (that many
-- trackers, tracks among them; odd leaves 1 and 3 ticks), ready (Turns before the fight), ten (ten
-- people), nobody (an empty list), old (a file from before My
-- tables), mythic (the oracle on Mythic; its own save goes beside OUT).
package.path = "crossdeck.koplugin/?.lua;" .. package.path
local Cards = require("crossdeck/cards")
local Clocks = require("crossdeck/clocks")
local Dice = require("crossdeck/dice")
local HP = require("crossdeck/hitpoints")
local Map = require("crossdeck/mapcrawl")
local Turns = require("crossdeck/turns")
local Oracle = require("crossdeck/oracle")
math.randomseed(3)
local seed = {}
for word in (os.getenv("SEED") or ""):gmatch("[^,]+") do seed[word] = true end
local MyTables = require("crossdeck/mytables")
local options, rolls = MyTables.newOptions(), {}
local d = Dice.new()
for k = 0, 6 do Dice.add(d, k) end
for _ = 1, 3 do Dice.add(d, 5) end
for i = 1, 3 do
    if i > 1 then MyTables.keepRoll(options, Dice.grouped(d)) end
    Dice.roll(d)
end
options.total = not seed.grouped
local lib = MyTables.newLibrary()
MyTables.scan(lib, MyTables.EXAMPLE_NAME, MyTables.EXAMPLE)
for i, n in ipairs({ 82, 3, 24, 55 }) do MyTables.add(rolls, MyTables.look(lib.table[({ 1, 2, 3, 1 })[i]], n)) end
options.mine = seed.mine or false
options.mythic = seed.mythic or false
options.file, options.table = MyTables.EXAMPLE_NAME, "Weather on the road"
local o = Oracle.new()
for kind = 0, 9 do Oracle.consult(o, nil, kind) end
o.genre = Oracle.MYSTERY
Oracle.consult(o, nil, 3)
local cards = Cards.newPlaying()
for _ = 1, 4 do Cards.draw(cards.deck, 1, false) end
local tarot = Cards.newTarot()
tarot.spread = true
Cards.draw(tarot.deck, 3, true, true)
Cards.draw(tarot.deck, 3, true, true)
local hp = HP.new()
hp.shown = 2
HP.add(hp, 1, -3); HP.add(hp, 2, -11)
HP.rename(hp, 2, "Ogre chieftain")
local clocks = Clocks.new()
Clocks.add(clocks, "clock"); Clocks.tick(clocks[1], 1); Clocks.tick(clocks[1], 1)
Clocks.add(clocks, "track"); for _ = 1, 3 do Clocks.tick(clocks[2], 1) end
Clocks.add(clocks, "clock"); Clocks.cycleSize(clocks[3])
if seed.clocks4 then
    Clocks.add(clocks, "track"); clocks[4].size = 3; for _ = 1, 3 do Clocks.tick(clocks[4], 1) end
    if seed.odd then clocks[2].filled = 25; clocks[4].filled = 7 end
end
local turns = Turns.new()
local people = { "Mira", "Wolf", "Goblin archer", "Brother Aldo", "Ogre chieftain" }
if seed.ten then
    for _, n in ipairs({ "Crow", "Second goblin", "Captain Ysolde", "The Miller", "Rat" }) do table.insert(people, n) end
end
if seed.nobody then people = {} end
for i, n in ipairs(people) do Turns.add(turns, n, 8 + i * 2) end
if not seed.nobody then Turns.toggleOut(turns, 3) end
if not seed.ready then Turns.next(turns); Turns.next(turns) end
local map = Map.new(0, 12345)
for _, step in ipairs({ { 3, 6 }, { 3, 5 }, { 3, 4 }, { 4, 4 }, { 2, 4 }, { 2, 3 }, { 2, 2 }, { 3, 2 } }) do
    Map.tapAt(map, step[1], step[2])
end
local function dump(v, ind)
    if type(v) ~= "table" then return type(v) == "string" and string.format("%q", v) or tostring(v) end
    local out = { "{\n" }
    for k, x in pairs(v) do
        local key = type(k) == "number" and "[" .. k .. "]" or '["' .. k .. '"]'
        table.insert(out, ind .. "    " .. key .. " = " .. dump(x, ind .. "    ") .. ",\n")
    end
    return table.concat(out) .. ind .. "}"
end
local f = assert(io.open(arg[1], "w"))
f:write("return " .. dump({ version = 1, dice = d, oracle = o, cards = cards, tarot = tarot, hp = hp, clocks = clocks,
    turns = turns, map = map, options = not seed.old and options or nil, rolls = not seed.old and rolls or nil }, "") .. "\n")
f:close()

-- Mythic's own file: CrossDeck's test state, or none.
local mythic = arg[1]:gsub("crossdeck%.lua$", "crossdeck_mythic.lua")
os.remove(mythic)
os.remove(mythic .. ".old")
if seed.mythic then
    f = assert(io.open(mythic, "w"))
    f:write(string.format("return { save = %q }\n", [[
mythic 1
chaos 6
thread 1 Find the ancient tomb
thread 2 Get home before winter
thread 3 Who burned the mill?
character 1 The Marlowe Gang
character 2 Dr. Okafor
character 3 The pharmacy
character 4 The Marlowe Gang
character 5 Stray dog
character 6 Åke Sjöberg
character 7 Dr. Okafor
roll 5 0 5 6 0 0 0 0 0 0 0 0 
roll 3 17 6 0 0 0 37 71 0 0 0 0 
roll 1 0 6 3 0 0 0 0 6 0 0 0 
roll 0 4 6 44 33 4 37 78 0 0 0 0 The Marlowe Gang
]]))
    f:close()
end
