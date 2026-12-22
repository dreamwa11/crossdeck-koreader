-- Mythic GME 2e: CrossDeck's host-tests/mythic/test_mythic.cpp, in Lua. The
-- Fate Chart and its events against every roll, scenes, lists, the log and the
-- save. Usage: luajit tests/mythic_test.lua
package.path = "crossdeck.koplugin/?.lua;" .. package.path
local M = require("crossdeck/mythic")
local T, C = M.THREADS, M.CHARACTERS

-- Dice that come up as told, then ones; `asked` keeps the size of each.
local asked
local function script(...)
    local faces, at = { ... }, 0
    asked = {}
    return function(n)
        table.insert(asked, n)
        at = at + 1
        return (faces[at] or 1) - 1
    end
end
local function last(s) return s.log[#s.log] end
local function has(text, part) return text:find(part, 1, true) ~= nil end

-- ---- the Fate Chart ---------------------------------------------------------------
local function said(odds, chaos, roll)
    local s = M.new()
    s.chaos = chaos
    M.ask(s, odds, script(roll))
    return M.title(last(s))
end
-- The book's own examples: 50/50 at Chaos 5 is 10 50 91.
assert(said(4, 5, 10) == "Exceptional Yes" and said(4, 5, 11) == "Yes" and said(4, 5, 50) == "Yes")
assert(said(4, 5, 51) == "No" and said(4, 5, 90) == "No" and said(4, 5, 91) == "Exceptional No")
assert(M.chanceOf(3, 3) == 35) -- Likely at Chaos 3, in the book's worked example
-- An x is never rolled.
assert(said(8, 1, 1) == "Yes" and said(8, 1, 2) == "No" and said(0, 9, 99) == "Yes" and said(0, 9, 100) == "No")
assert(said(0, 6, 100) == "Exceptional No")
-- Better odds and more chaos never make a yes less likely, and every
-- exceptional band is a fifth of its side, give or take one.
for o = 0, 8 do
    for c = 1, 9 do
        assert(o == 0 or M.chanceOf(o, c) <= M.chanceOf(o - 1, c))
        assert(c == 1 or M.chanceOf(o, c) >= M.chanceOf(o, c - 1))
        local n = { ["Exceptional Yes"] = 0, Yes = 0, No = 0, ["Exceptional No"] = 0 }
        for roll = 1, 100 do
            local t = said(o, c, roll)
            n[t] = n[t] + 1
        end
        local yes = M.chanceOf(o, c)
        assert(n["Exceptional Yes"] + n.Yes == yes)
        assert(math.abs(n["Exceptional Yes"] * 5 - yes) <= 5 and math.abs(n["Exceptional No"] * 5 - (100 - yes)) <= 5)
    end
end
-- Doubles at the Chaos Factor or under, and only those, bring an event.
for c = 1, 9 do
    for roll = 1, 100 do
        local s = M.new()
        s.chaos = c
        M.ask(s, 4, script(roll))
        local want = roll < 100 and roll % 10 == math.floor(roll / 10) and roll / 10 < c + 1
        assert((last(s).focus ~= 0) == want)
    end
end

-- ---- scenes -----------------------------------------------------------------------
for c = 1, 9 do
    for roll = 1, 10 do
        local s = M.new()
        s.chaos = c
        M.scene(s, script(roll, 3))
        assert(M.title(last(s)) == (roll > c and "Expected" or roll % 2 == 1 and "Altered" or "Interrupted"))
        assert((last(s).focus ~= 0) == (roll <= c and roll % 2 == 0))
    end
end
local function altered(...)
    local s = M.new()
    M.scene(s, script(...))
    return M.body(last(s))
end
assert(has(altered(3, 6), "Stuck? Add An Object."))
assert(has(altered(3, 7, 2, 5), "Stuck? Add A Character, and Remove An Object."))
assert(has(altered(3, 10, 1, 2), "Stuck? Remove A Character.")) -- the second undoes the first

-- ---- the lists --------------------------------------------------------------------
local s = M.new()
M.event(s, script(33, 37, 78))
assert(M.title(last(s)) == "Current Context" and M.who(last(s)) == "NPC Action, but that list is empty")
assert(M.meaning(last(s)) == "Divide / Project")
assert(M.add(s, C, "  Tocky McAdams \n") == "yes" and s.list[C][1] == "Tocky McAdams" and M.add(s, C, "   ") == "blank")
for _, n in ipairs({ "Bertha", "Jungle", "Dinosaurs", "Volcano", "Minga", "Survivor" }) do M.add(s, C, n) end
-- The book's example: seven names, so a d4 of 3 and a d10 of 1 is Minga.
M.event(s, script(33, 3, 1, 1, 1))
assert(table.concat(asked, " ") == "100 4 10 100 100")
assert(M.who(last(s)) == "Minga" and last(s).line == 6 and M.detail(last(s)) == "Minga. Abandon / Advantage.")
M.event(s, script(33, 4, 9, 1, 1)) -- an empty line in a section in use
assert(last(s).line == 10 and M.who(last(s)) == "Line 10 is empty: choose, or roll again")
-- Threads roll on theirs, and one section takes no die.
M.add(s, T, "Get off the island")
M.event(s, script(70, 2, 1, 1))
assert(table.concat(asked, " ") == "100 10 100 100")
assert(M.title(last(s)) == "Close A Thread" and M.who(last(s)) == "Get off the island")
for _ = 1, 200 do assert(M.pickLine(s, C) and last(s).who ~= "") end
-- A gap is filled first; three copies and no more; a full list says so.
M.remove(s, C, 2)
assert(M.count(s, C) == 6 and M.add(s, C, "Minga") == "yes" and s.list[C][2] == "Minga")
assert(M.add(s, C, "Minga") == "yes" and M.add(s, C, "Minga") == "thrice")
M.rename(s, C, 2, "Minga the lizard man")
local renamed = 0
for _, n in ipairs(s.list[C]) do renamed = renamed + (n == "Minga the lizard man" and 1 or 0) end
assert(renamed == 3)
local i = 0
while M.count(s, C) < M.LINES do
    assert(M.add(s, C, tostring(i)) == "yes")
    i = i + 1
end
assert(M.add(s, C, "one more") == "full")
M.event(s, script(33, 10, 10, 1, 1))
assert(asked[2] == 10 and last(s).line == 25)
M.clearList(s, C)
assert(M.count(s, C) == 0 and M.count(s, T) == 1 and not M.pickLine(s, C))
M.add(s, C, ("a"):rep(38) .. "\195\165rsta") -- cut between letters
assert(s.list[C][1] == ("a"):rep(38))

-- ---- chaos and the log --------------------------------------------------------------
s = M.new()
for _ = 1, 20 do M.stepChaos(s, true) end
assert(s.chaos == 9 and #s.log == 1 and M.title(last(s)) == "5 to 9")
for _ = 1, 4 do M.stepChaos(s, false) end
assert(s.chaos == 5 and #s.log == 0)
M.stepChaos(s, false)
M.readingLogged(s)
M.stepChaos(s, false)
assert(#s.log == 2 and s.log[1].readings == 1 and s.log[2].readings == 0)
for _ = 1, 20 do M.stepChaos(s, false) end
assert(s.chaos == 1 and not M.newest(s))
M.again(s)
assert(not M.newest(s))
M.words(s, 17)
M.stepChaos(s, true)
assert(M.newest(s).what == 17 and M.heading(M.newest(s)) == "CHARACTER MOTIVATIONS")
M.again(s)
assert(last(s).kind == M.WORDS and last(s).what == 17)
for k = 1, 100 do M.ask(s, k % 9) end
assert(#s.log == M.LOG)

-- ---- the save -----------------------------------------------------------------------
assert(M.serialize(M.parse(M.serialize(s))) == M.serialize(s))
for _, bad in ipairs({ false, "", "\0\255", "roll 0 9 5 1 0 0 0 0 0 0 0 0 \nthread 26 x\nchaos 10\n" }) do
    local new = M.parse(bad)
    assert(new.chaos == 5 and #new.log == 0 and M.count(new, T) == 0)
end
assert(M.serialize(M.parse(nil)) == M.serialize(M.new()))

-- ---- the odds, over many rolls ------------------------------------------------------
s = M.new()
s.chaos = 6
math.randomseed(4)
local kinds, npc, N = { Expected = 0, Altered = 0, Interrupted = 0 }, 0, 100000
for _ = 1, N do
    M.scene(s)
    local t = M.title(last(s))
    kinds[t] = kinds[t] + 1
    M.event(s)
    npc = npc + ((last(s).focus >= 21 and last(s).focus <= 40) and 1 or 0)
end
local function near(n, p) return math.abs(n / N - p) < 0.008 end
assert(near(kinds.Expected, 0.4) and near(kinds.Altered, 0.3) and near(kinds.Interrupted, 0.3) and near(npc, 0.2))

print("mythic: ok")
