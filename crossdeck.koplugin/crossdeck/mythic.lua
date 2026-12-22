--[[--
Mythic Game Master Emulator Second Edition, as an oracle: the Fate Chart,
scenes, random events, the Meaning Tables and the two lists. By Tana Pigeon,
Word Mill Games, CC BY-NC 4.0, www.wordmillgames.com; unofficial. The book's
words and numbers are in mythic/, under that license and not under MIT; this
file is the rolling and what is kept of it.

Ported from CrossDeck's src/apps_local/tabletop/Mythic.cpp, with the same
words and the same save; tests/check_mythic.sh compares the two. As there,
odds, tables and lists count from 0, and a list's lines from 1.
--]]--

local Text = require("mythic/mythictext")

local Mythic = {}

Mythic.ODDS = 9      -- Certain first, Impossible last
Mythic.EVEN = 4      -- 50/50
Mythic.START_CHAOS = 5
Mythic.MAX_CHAOS = 9
Mythic.TABLES = #Text.TABLES
Mythic.LINES = 25    -- of a list, in five sections of five
Mythic.SECTION = 5
Mythic.COPIES = 3    -- times one name can be on a list
Mythic.LOG = 30
Mythic.THREADS, Mythic.CHARACTERS = 0, 1
Mythic.ASK, Mythic.SCENE, Mythic.EVENT, Mythic.WORDS, Mythic.LINE, Mythic.CHAOS = 0, 1, 2, 3, 4, 5

local NAME = 40 -- bytes, with room for CrossDeck's closing zero
local ASK, SCENE, EVENT, WORDS, LINE, CHAOS = 0, 1, 2, 3, 4, 5

local function die(n) return math.random(0, n - 1) end

function Mythic.new()
    local s = { chaos = Mythic.START_CHAOS, list = { [0] = {}, [1] = {} }, log = {} }
    for k = 0, 1 do
        for i = 1, Mythic.LINES do s.list[k][i] = "" end
    end
    return s
end

-- One roll. It keeps its dice, and the name a list gave, since lists change.
--   what: Ask: the odds. Words: the table. Line: the list.
--   chaos: the Chaos Factor it was rolled at; Chaos: before.
--   roll: Ask: d100. Scene: d10. Chaos: after.
--   focus: the event's d100, 0 with no event. line: of the list, 0 for none.
--   word1, word2: d100 each. adjust1, adjust2: of the Scene Adjustment Table.
--   readings, rolls: how many the other oracles, and My tables, logged since.
local FIELDS = { "kind", "what", "chaos", "roll", "focus", "line", "word1", "word2", "adjust1", "adjust2",
    "readings", "rolls" }

local function reading(kind, what, chaos)
    local r = { who = "" }
    for _, f in ipairs(FIELDS) do r[f] = 0 end
    r.kind, r.what, r.chaos = kind, what, chaos
    return r
end

local function isCont(b) return b ~= nil and b >= 0x80 and b < 0xC0 end

-- A name as it is kept: control characters become spaces, the ends are
-- trimmed, and a long one is cut between letters.
local function cleanName(name)
    name = name:gsub("^ +", "")
    local out = name:sub(1, NAME - 1)
    if isCont(name:byte(NAME)) then
        -- Cut inside a letter: the rest of it goes too.
        local n = #out
        while n > 0 and isCont(out:byte(n)) do n = n - 1 end
        out = out:sub(1, math.max(0, n - 1))
    end
    return (out:gsub("[%z\1-\31]", " "):gsub(" +$", ""))
end

local function log(s, r)
    table.insert(s.log, r)
    while #s.log > Mythic.LOG do table.remove(s.log, 1) end
end

local function focusOf(r)
    for _, f in ipairs(Text.FOCUS) do
        if r.focus <= f.top then return f end
    end
    return Text.FOCUS[#Text.FOCUS]
end

-- How many sections are in use: down to the last with a name in it.
local function sections(s, which)
    for i = Mythic.LINES, 1, -1 do
        if s.list[which][i] ~= "" then return math.ceil(i / Mythic.SECTION) end
    end
    return 0
end

-- A line of the list, from 1; 0 when the list is empty. One section takes no
-- die for it; two to five take a d4 to a d10, two faces a section.
local function rollLine(s, which, dice)
    local active = sections(s, which)
    if active == 0 then return 0 end
    local section = active == 1 and 0 or math.floor(dice(2 * active) / 2)
    return section * Mythic.SECTION + math.floor((dice(10) + 2) / 2)
end

local function addEvent(s, r, dice)
    r.focus = dice(100) + 1
    local list = focusOf(r).list
    if list then
        r.line = rollLine(s, list - 1, dice)
        if r.line > 0 then r.who = s.list[list - 1][r.line] end
    end
    r.word1 = dice(100) + 1
    r.word2 = dice(100) + 1
end

local split = {}
local function wordAt(tbl, column, roll)
    if roll < 1 or roll > 100 then return "" end
    local t = Text.TABLES[tbl + 1]
    -- The first two tables have a list for each word.
    local list = t[column + 1] or t[1]
    if not split[list] then
        local words = {}
        for w in (list .. ", "):gmatch("(.-), ") do table.insert(words, w) end
        split[list] = words
    end
    return split[list][roll]
end

-- An event on the table's focus was asked of a list with nothing on it: then
-- it is the last focus, the current context.
local function focusName(r)
    local f = focusOf(r)
    if r.focus > 0 and r.line == 0 and f.list then return Text.FOCUS[#Text.FOCUS].name end
    return f.name
end

local function sceneOf(r)
    if r.roll > r.chaos then return "Expected" end
    return r.roll % 2 == 1 and "Altered" or "Interrupted"
end

-- ---- rolling: each rolls, and logs it. dice(n) gives 0 to n - 1. -----------------

function Mythic.ask(s, odds, dice)
    dice = dice or die
    local r = reading(ASK, odds, s.chaos)
    r.roll = dice(100) + 1
    -- Doubles, 11 to 99, at the Chaos Factor or under.
    if r.roll < 100 and r.roll % 11 == 0 and r.roll / 11 <= s.chaos then addEvent(s, r, dice) end
    log(s, r)
end

function Mythic.scene(s, dice)
    dice = dice or die
    local r = reading(SCENE, 0, s.chaos)
    r.roll = dice(10) + 1
    local what = sceneOf(r)
    if what == "Interrupted" then
        addEvent(s, r, dice)
    elseif what == "Altered" then
        local first = dice(10) + 1
        if first > 6 then
            -- Two, neither of them another two. One that undoes the first is ignored.
            first = dice(6) + 1
            local second = dice(6) + 1
            if second == first or math.floor((second - 1) / 2) ~= math.floor((first - 1) / 2) then
                r.adjust2 = second
            end
        end
        r.adjust1 = first
    end
    log(s, r)
end

function Mythic.event(s, dice)
    local r = reading(EVENT, 0, s.chaos)
    addEvent(s, r, dice or die)
    log(s, r)
end

function Mythic.words(s, tbl, dice)
    dice = dice or die
    local r = reading(WORDS, tbl, s.chaos)
    r.word1 = dice(100) + 1
    r.word2 = dice(100) + 1
    log(s, r)
end

--- Rolls until a line with a name comes up. False when the list is empty.
function Mythic.pickLine(s, which, dice)
    if sections(s, which) == 0 then return false end
    local r = reading(LINE, which, s.chaos)
    repeat
        r.line = rollLine(s, which, dice or die)
        r.who = s.list[which][r.line]
    until r.who ~= ""
    log(s, r)
    return true
end

--- The Chaos Factor one up or down, 1 to 9. Steps in a row are one entry.
function Mythic.stepChaos(s, up)
    local to = s.chaos + (up and 1 or -1)
    if to < 1 or to > Mythic.MAX_CHAOS then return end
    local last = s.log[#s.log]
    -- Another oracle's reading since then ends the run of steps.
    if last and last.kind == CHAOS and last.readings == 0 and last.rolls == 0 then
        last.roll = to
        if last.roll == last.chaos then table.remove(s.log) end
    else
        local r = reading(CHAOS, 0, s.chaos)
        r.roll = to
        log(s, r)
    end
    s.chaos = to
end

--- The newest roll, past any changes of the Chaos Factor, and the one before
-- it; nil when none.
function Mythic.newest(s)
    local found
    for i = #s.log, 1, -1 do
        if s.log[i].kind ~= CHAOS then
            if found then return found, s.log[i] end
            found = s.log[i]
        end
    end
    return found
end

--- The newest roll again.
function Mythic.again(s, dice)
    local last = Mythic.newest(s)
    if not last then return end
    if last.kind == ASK then
        Mythic.ask(s, last.what, dice)
    elseif last.kind == SCENE then
        Mythic.scene(s, dice)
    elseif last.kind == EVENT then
        Mythic.event(s, dice)
    elseif last.kind == WORDS then
        Mythic.words(s, last.what, dice)
    elseif last.kind == LINE then
        Mythic.pickLine(s, last.what, dice)
    end
end

--- The chance of a yes, out of 100.
function Mythic.chanceOf(odds, chaos) return Text.CHART[odds + 1][chaos][2] end

--- A Meaning Table's name, shorter, for its button: "Motivations".
function Mythic.tableKey(tbl)
    local name = Text.TABLES[tbl + 1].name
    local actions = name:match("^Character Actions, (.*)$")
    if actions then return actions .. " Actions" end
    return name:match("^Character (.*)$") or name:match("^(.+) Descriptors$") or name
end

function Mythic.listName(which) return which == 0 and "Threads" or "Characters" end

-- ---- the lists -------------------------------------------------------------------

--- Puts a name on the first empty line. Returns "yes", or why not: "blank",
-- "thrice" (three copies are the most) or "full"; and the line it went on.
function Mythic.add(s, which, name)
    local list, clean = s.list[which], cleanName(name)
    if clean == "" then return "blank" end
    local at, copies = nil, 0
    for i = Mythic.LINES, 1, -1 do
        if list[i] == "" then at = i end
        if list[i] == clean then copies = copies + 1 end
    end
    if copies >= Mythic.COPIES then return "thrice" end
    if not at then return "full" end
    list[at] = clean
    return "yes", at
end

--- Renames a line, and every copy of it: they are the same thread or character.
function Mythic.rename(s, which, line, name)
    local list, clean = s.list[which], cleanName(name)
    local old = list[line]
    if clean == "" or not old or old == "" then return end
    for i = 1, Mythic.LINES do
        if list[i] == old then list[i] = clean end
    end
end

--- A removed name leaves its line empty, as on paper.
function Mythic.remove(s, which, line)
    if s.list[which][line] then s.list[which][line] = "" end
end

function Mythic.clearList(s, which)
    for i = 1, Mythic.LINES do s.list[which][i] = "" end
end

function Mythic.count(s, which)
    local n = 0
    for i = 1, Mythic.LINES do n = n + (s.list[which][i] ~= "" and 1 or 0) end
    return n
end

-- The other oracles' logs moved on, so the three can be read as one.
function Mythic.readingLogged(s)
    for _, r in ipairs(s.log) do r.readings = math.min(255, r.readings + 1) end
end

function Mythic.rollLogged(s)
    for _, r in ipairs(s.log) do r.rolls = math.min(255, r.rolls + 1) end
end

-- ---- what a reading says; each may come out empty --------------------------------

--- "50/50, CHAOS 6"
function Mythic.heading(r)
    if r.kind == ASK then return Text.CHART[r.what + 1].name:upper() .. ", CHAOS " .. r.chaos end
    if r.kind == SCENE then return "SCENE, CHAOS " .. r.chaos end
    if r.kind == EVENT then return "RANDOM EVENT" end
    if r.kind == WORDS then return Text.TABLES[r.what + 1].name:upper() end
    if r.kind == LINE then return Mythic.listName(r.what):upper() .. " LIST" end
    return "CHAOS FACTOR"
end

--- "Exceptional Yes"
function Mythic.title(r)
    if r.kind == ASK then
        local at = Text.CHART[r.what + 1][r.chaos]
        return r.roll <= at[1] and "Exceptional Yes" or r.roll <= at[2] and "Yes" or r.roll < at[3] and "No"
            or "Exceptional No"
    end
    if r.kind == SCENE then return sceneOf(r) end
    if r.kind == EVENT then return focusName(r) end
    if r.kind == WORDS then return wordAt(r.what, 0, r.word1) .. " / " .. wordAt(r.what, 1, r.word2) end
    if r.kind == LINE then return r.who end
    return r.chaos .. " to " .. r.roll
end

--- A sentence, for a scene.
function Mythic.body(r)
    if r.kind ~= SCENE then return "" end
    local what = sceneOf(r)
    if what == "Expected" then return "The scene starts the way you thought it would." end
    if what == "Altered" then
        return "Go with the next most likely start. Stuck? " .. Text.ADJUST[r.adjust1]
            .. (r.adjust2 > 0 and ", and " .. Text.ADJUST[r.adjust2] or "") .. "."
    end
    return ""
end

--- "Random event: NPC Action". An event asked for by itself has it as its title.
function Mythic.focus(r)
    if r.focus == 0 or r.kind == EVENT then return "" end
    return (r.kind == ASK and "Random event: " or "") .. focusName(r)
end

--- The name, or what to do without one.
function Mythic.who(r)
    if r.focus == 0 or not focusOf(r).list then return "" end
    if r.who ~= "" then return r.who end
    if r.line > 0 then return "Line " .. r.line .. " is empty: choose, or roll again" end
    return focusOf(r).name .. ", but that list is empty"
end

--- "Divide / Project"
function Mythic.meaning(r)
    return r.focus > 0 and wordAt(0, 0, r.word1) .. " / " .. wordAt(0, 1, r.word2) or ""
end

--- The dice.
function Mythic.meta(r)
    if r.kind == ASK then return "Rolled " .. r.roll .. ", yes on " .. Mythic.chanceOf(r.what, r.chaos) .. " or less" end
    if r.kind == SCENE then return "Rolled " .. r.roll .. " on d10, " .. r.chaos .. " or less changes it" end
    if r.kind == EVENT then return "Rolled " .. r.focus .. " on d100" end
    if r.kind == WORDS then return "Rolled " .. r.word1 .. " and " .. r.word2 end
    if r.kind == LINE then return "Line " .. r.line end
    return ""
end

--- One line.
function Mythic.brief(r)
    local said = Mythic.title(r)
    if r.kind == ASK then
        return Text.CHART[r.what + 1].name .. ": " .. said .. (r.focus > 0 and ", and an event" or "")
    end
    if r.kind == SCENE then return said .. " scene" end
    if r.kind == EVENT then return "Event: " .. said end
    if r.kind == CHAOS then return "Chaos " .. said end
    return said
end

--- The log's words under the title: body, focus, who and meaning together.
function Mythic.detail(r)
    local out = Mythic.body(r)
    for _, p in ipairs({ Mythic.focus(r), Mythic.who(r), Mythic.meaning(r) }) do
        if p ~= "" then out = out .. (out ~= "" and " " or "") .. p .. "." end
    end
    return out
end

-- ---- the save: CrossDeck's own lines ---------------------------------------------

function Mythic.serialize(s)
    local out = { "mythic 1", "chaos " .. s.chaos }
    for k = 0, 1 do
        for i = 1, Mythic.LINES do
            if s.list[k][i] ~= "" then
                table.insert(out, (k == 1 and "character " or "thread ") .. i .. " " .. s.list[k][i])
            end
        end
    end
    for _, r in ipairs(s.log) do
        local n = {}
        for i, f in ipairs(FIELDS) do n[i] = r[f] end
        table.insert(out, "roll " .. table.concat(n, " ") .. " " .. r.who)
    end
    return table.concat(out, "\n") .. "\n"
end

-- Whether these dice could have been rolled, so that a damaged line never
-- reaches past a table.
local function sound(r)
    local function within(v, low, high) return v >= low and v <= high end
    if not within(r.chaos, 1, Mythic.MAX_CHAOS) then return false end
    local twoWords = within(r.word1, 1, 100) and within(r.word2, 1, 100)
    local anEvent = within(r.focus, 1, 100) and r.line <= Mythic.LINES and twoWords
    if r.kind == ASK then return r.what < Mythic.ODDS and within(r.roll, 1, 100) and (r.focus == 0 or anEvent) end
    if r.kind == SCENE then
        if not within(r.roll, 1, 10) then return false end
        local what = sceneOf(r)
        if what == "Altered" then return within(r.adjust1, 1, 6) and r.adjust2 <= 6 and r.focus == 0 end
        if what == "Interrupted" then return anEvent end
        return r.focus == 0
    end
    if r.kind == EVENT then return anEvent end
    if r.kind == WORDS then return r.what < Mythic.TABLES and twoWords and r.focus == 0 end
    if r.kind == LINE then return r.what < 2 and within(r.line, 1, Mythic.LINES) and r.who ~= "" and r.focus == 0 end
    if r.kind == CHAOS then return within(r.roll, 1, Mythic.MAX_CHAOS) and r.focus == 0 end
    return false
end

-- The next number of `line` at `at`, 0 to 255, and what follows it; nil when none.
local function number(line, at)
    local digits, after = line:match("^ *(%d+)()", at)
    local v = tonumber(digits)
    if v and v <= 255 then return v, after end
end

local function parseLine(s, line)
    local word, at = line:match("^(%l+) ()")
    if word == "chaos" then
        local v = number(line, at)
        if v and v >= 1 and v <= Mythic.MAX_CHAOS then s.chaos = v end
    elseif word == "thread" or word == "character" then
        local v, after = number(line, at)
        if v and v >= 1 and v <= Mythic.LINES then
            s.list[word == "character" and 1 or 0][v] = cleanName(line:sub(after))
        end
    elseif word == "roll" then
        local r = {}
        for _, f in ipairs(FIELDS) do
            r[f], at = number(line, at)
            if not r[f] then return end
        end
        r.who = cleanName(line:sub(at))
        if sound(r) then log(s, r) end
    end
end

--- Reads a save. A line that does not parse is dropped alone; anything that is
-- not text gives a new start.
function Mythic.parse(text)
    local s = Mythic.new()
    if type(text) ~= "string" then return s end
    for line in (text .. "\n"):gmatch("(.-)\n") do
        if #line < NAME + 80 then parseLine(s, line) end
    end
    return s
end

return Mythic
