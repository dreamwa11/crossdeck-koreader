--[[--
My tables: the reader's own roll tables, from .txt files in a "tables" folder.
This is the file format, the rolling, the words, what is kept of it, and the
settings added with it. Ported from CrossDeck's
src/apps_local/tabletop/MyTables.cpp, with the same limits and the same words;
tests/check_tables.sh compares the two.

The file format, kept small enough to write on a phone:

  # A line starting with "#" is a note to yourself, never shown.
  ## Weather            starts a table. Lines before the first "##" make a
                        table named after the file.
  01-05 A broken fence  one result, on a range of numbers
  6 Rain                one result, on one number ("6.", "6:" and "6)" too)
  96-00 Roll twice      zeros are the top of the die: 00 is 100, 0 is 10
  Three wolves          one result; with no numbers, all are equally likely
  - 3 wolves            a leading "- " or "* " says the rest is all text

A table goes by its numbers when any line has a range, or when every line
starts with a number; otherwise a number is part of the words. Its die is its
highest number, except a table numbered 11-16, 21-26 .. 61-66, which is a
d66: two six-sided dice read one after the other.
--]]--

local MyTables = {}

MyTables.MAX_FILES = 32
MyTables.MAX_TABLES = 120
MyTables.FILE_BYTES = 64 * 1024 -- the most of a file that is read
MyTables.MAX_NUMBER = 1000
MyTables.MAX_PROBLEMS = 40 -- kept with their words; the rest only counted
MyTables.LOG = 30
MyTables.ROLLS_KEPT = 6

-- Sizes in bytes, each with room for CrossDeck's closing zero.
local FILE_NAME, NAME, TEXT, LINE, QUOTE = 64, 48, 240, 300, 32

local MAX_NUMBER, MAX_PROBLEMS = MyTables.MAX_NUMBER, MyTables.MAX_PROBLEMS

local function isCont(b) return b ~= nil and b >= 0x80 and b < 0xC0 end

-- `s`, cut with an ellipsis and never inside a character.
local function cut(s, size)
    if #s < size then return s end
    local n = size - 4
    while n > 0 and isCont(s:byte(n + 1)) do n = n - 1 end
    while n > 0 and s:byte(n) == 32 do n = n - 1 end
    return s:sub(1, n) .. "..."
end

-- The length of the UTF-8 character at `i`, or 0 when it is not one.
local function utf8(s, i)
    local b = s:byte(i)
    local n = b < 0x80 and 1 or (b >= 0xC0 and b < 0xE0) and 2 or (b >= 0xE0 and b < 0xF0) and 3
        or (b >= 0xF0 and b < 0xF8) and 4 or 0
    for k = 1, n - 1 do
        if not isCont(s:byte(i + k)) then return 0 end
    end
    return n
end

-- Typographic marks and the plain ones they become; every other letter stays.
local PLAIN = {
    ["\194\160"] = " ",
    ["\226\128\152"] = "'", ["\226\128\153"] = "'",
    ["\226\128\156"] = '"', ["\226\128\157"] = '"',
    ["\226\128\166"] = "...", ["\226\128\175"] = " ", ["\226\128\137"] = " ",
    ["\226\128\162"] = "*", ["\226\128\139"] = "",
}
for c = 0x90, 0x95 do PLAIN["\226\128" .. string.char(c)] = "-" end

-- Tidies a line: controls to spaces, typographic marks to plain ones, a stray
-- byte to "?". Returns it and whether there was a stray byte.
local function tidy(s)
    if not s:find("[^\32-\126]") then return s, false end
    local out, stray, i = {}, false, 1
    while i <= #s do
        local n = utf8(s, i)
        if n == 0 then
            stray = true
            table.insert(out, "?")
            i = i + 1
        elseif n == 1 then
            local b = s:byte(i)
            table.insert(out, (b < 0x20 or b == 0x7F) and " " or s:sub(i, i))
            i = i + 1
        else
            local c = s:sub(i, i + n - 1)
            table.insert(out, PLAIN[c] or c)
            i = i + n
        end
    end
    return table.concat(out), stray
end

local function trim(s) return s:match("^[ \t]*(.-)[ \t]*$") end

-- Digits at `i`, up to six: how many, and their value. All zeros are the top
-- of the die, so 0 is 10, 00 is 100 and 000 is 1000.
local function number(s, i)
    local d = s:match("^%d+", i)
    if not d or #d > 6 then return 0, 0 end
    local v = tonumber(d)
    return #d, v ~= 0 and v or 10 ^ #d
end

-- Whether a number could be on a d66: 11 to 16, 21 to 26 .. 61 to 66.
local function on66(v) return v >= 11 and v <= 66 and v % 10 >= 1 and v % 10 <= 6 end

-- The next number on the die after `v`: its order on a d66, or v + 1.
local function after(style, v) return (style == "d66" and v % 10 == 6) and v + 5 or v + 1 end

-- ---- reading ---------------------------------------------------------------------

-- The lines of a file: "\n" ends one, and so does "\r", alone or before a "\n".
local function splitLines(text)
    local lines, odd, at = {}, false, 1
    while at <= #text do
        local e = text:find("[\r\n]", at)
        local raw = text:sub(at, (e or #text + 1) - 1)
        local nextAt = e and e + 1 or #text + 1
        if e and text:byte(e) == 13 and text:byte(e + 1) == 10 then nextAt = nextAt + 1 end
        if #raw >= LINE - 1 then
            -- A longer line is cut, between characters.
            raw = raw:sub(1, LINE - 1):gsub("%z", " ")
            local n = #raw
            local k = n
            while k > 0 and isCont(raw:byte(k)) do k = k - 1 end
            if k > 0 and k > n - 4 and utf8(raw, k) == 0 then raw = raw:sub(1, k - 1) end
        end
        if at == 1 and raw:sub(1, 3) == "\239\187\191" then raw = raw:sub(4) end
        local line, stray = tidy(raw)
        odd = odd or stray
        table.insert(lines, line)
        at = nextAt
    end
    return lines, odd
end

local function isSpaceOrEnd(c) return c == "" or c == " " or c == "\t" end

local function parseLine(line)
    local s = trim(line)
    if s == "" then return { kind = "blank" } end
    if s:sub(1, 1) == "#" then
        if s:sub(2, 2) ~= "#" then return { kind = "blank" } end -- a note
        return { kind = "heading", whole = trim((s:gsub("^#+", ""))) }
    end
    if s:match("^[-*][ \t]") then
        local rest = trim(s:sub(2))
        return { kind = rest == "" and "blank" or "result", whole = rest, rest = rest }
    end
    local out = { kind = "result", whole = s, rest = s }
    local n, lo = number(s, 1)
    if n == 0 then return out end
    local zeroLo = s:sub(1, n):match("^0+$") ~= nil
    local at = n + 1
    -- "01-05" or "1 - 5".
    local hi, range = lo, false
    local k = s:match("^[ \t]*%-[ \t]*()", at)
    if k then
        local m, v = number(s, k)
        local c = s:sub(k + m, k + m)
        if m > 0 and (isSpaceOrEnd(c) or (c:match("[.:)]") and isSpaceOrEnd(s:sub(k + m + 1, k + m + 1)))) then
            range, hi, at = true, v, k + m
        end
    end
    -- Then ".", ":" or ")", and a space or the end: "6.5 metres" is words.
    if s:sub(at, at):match("[.:)]") then at = at + 1 end
    if not isSpaceOrEnd(s:sub(at, at)) then return out end
    at = s:match("^[ \t]*()", at)
    -- "6 - Rain", "6 | Rain".
    if s:sub(at, at):match("[-|=]") and isSpaceOrEnd(s:sub(at + 1, at + 1)) then
        at = s:match("^[ \t]*()", at + 1)
    end
    out.number, out.range, out.lo, out.hi = true, range, lo, hi
    out.zeroFirst = range and zeroLo and hi < lo
    out.rest = s:sub(at)
    return out
end

--- Every table in the folder: files by name, their tables, and what in them
-- does not work the way it was probably meant (`problems` counts all of them,
-- `problem` keeps the first forty).
function MyTables.newLibrary() return { file = {}, table = {}, problem = {}, problems = 0 } end

local function trouble(lib, file, what, line, quote, a, b, more)
    if #lib.problem < MAX_PROBLEMS then
        table.insert(lib.problem, { what = what, file = file, line = line, quote = cut(quote, QUOTE),
            a = a or 0, b = b or 0, more = more or 0 })
    end
    lib.problems = lib.problems + 1
end

-- Decides how a table is rolled from its results, and adds it with whatever is
-- wrong in it. t.results holds its result lines, each with its line number.
local function finish(lib, file, t)
    local results, numbered, range, all66 = #t.results, 0, false, true
    local low, high = MAX_NUMBER + 1, 0
    for _, l in ipairs(t.results) do
        if l.number then
            numbered = numbered + 1
            range = range or l.range
            all66 = all66 and on66(l.lo) and on66(l.hi)
            low, high = math.min(low, l.lo), math.max(high, l.hi)
        end
    end
    if results == 0 then return trouble(lib, file, "NoResults", 0, t.name) end
    if not range and numbered < results then
        t.style = "even"
        t.sides = math.min(results, MAX_NUMBER)
    else
        t.style = (all66 and (low == 11 or high == 66)) and "d66" or "numbered"
        local seen, top, before = {}, 0, #lib.problem
        for _, l in ipairs(t.results) do
            if not l.number then
                trouble(lib, file, "NoNumber", l.line, l.whole)
            elseif l.zeroFirst then
                trouble(lib, file, "ZeroFirst", l.line, l.whole)
            elseif l.hi > MAX_NUMBER or l.lo > MAX_NUMBER then
                trouble(lib, file, "TooBig", l.line, l.whole)
            elseif l.hi < l.lo then
                trouble(lib, file, "Backwards", l.line, l.whole)
            elseif l.rest == "" then
                trouble(lib, file, "NoText", l.line, l.whole)
            else
                local clash
                for v = l.lo, l.hi do
                    if t.style ~= "d66" or on66(v) then
                        if seen[v] then clash = clash or v else seen[v] = true end
                    end
                end
                top = math.max(top, l.hi)
                if clash then trouble(lib, file, "Overlap", l.line, l.whole, clash) end
            end
        end
        if top == 0 then return trouble(lib, file, "NoResults", 0, t.name) end
        t.sides = t.style == "d66" and 66 or top
        -- Which line each clash is with.
        for i = before + 1, #lib.problem do
            local p = lib.problem[i]
            if p.what == "Overlap" then
                for _, l in ipairs(t.results) do
                    if l.number and l.rest ~= "" and p.a >= l.lo and p.a <= l.hi then
                        p.b = l.line
                        break
                    end
                end
            end
        end
        -- The numbers no line has: the first run of them, and how many more.
        local from, to, more, running = nil, nil, 0, false
        local v = t.style == "d66" and 11 or 1
        while v <= t.sides do
            if seen[v] then
                running = false
            elseif not from then
                from, to, running = v, v, true
            elseif running then
                to = v
            else
                more = more + 1
            end
            v = after(t.style, v)
        end
        if from then trouble(lib, file, "Gap", 0, t.name, from, to, more) end
    end
    if #lib.table == MyTables.MAX_TABLES then
        return trouble(lib, file, "TooMany", 0, lib.file[file])
    end
    t.file = file
    table.insert(lib.table, t)
end

--- Adds a file's tables and problems to `lib`. `text` is the file, or its
-- start (FILE_BYTES + 1 bytes are enough); nil when it could not be read.
function MyTables.scan(lib, fileName, text)
    if #fileName >= FILE_NAME then return trouble(lib, 1, "LongName", 0, fileName) end
    if #lib.file == MyTables.MAX_FILES then return trouble(lib, 1, "TooMany", 0, fileName) end
    table.insert(lib.file, fileName)
    local file = #lib.file
    if not text then return trouble(lib, file, "NoRead", 0, fileName) end
    -- UTF-16, or something that is not text.
    local h0, h1 = text:byte(1, 2)
    if h1 and ((h0 == 0xFF and h1 == 0xFE) or (h0 == 0xFE and h1 == 0xFF) or h0 == 0 or h1 == 0) then
        return trouble(lib, file, "NotText", 0, fileName)
    end
    local tooLong = #text > MyTables.FILE_BYTES
    local lines, odd = splitLines(text:sub(1, MyTables.FILE_BYTES))
    local t = { name = MyTables.shownFile(fileName, NAME), results = {} }
    local named, found = false, false -- past the first heading; a table at all
    for n, line in ipairs(lines) do
        local l = parseLine(line)
        if l.kind == "result" then
            found = true
            l.line = n
            table.insert(t.results, l)
        elseif l.kind == "heading" then
            local up = { name = cut(l.whole, NAME), results = {} }
            if up.name == "" then
                up.name = "Line " .. n
                trouble(lib, file, "NoName", n, up.name)
            end
            found = true
            if named or #t.results > 0 then finish(lib, file, t) end
            t, named = up, true
        end
    end
    if named or #t.results > 0 then finish(lib, file, t) end
    if not found then trouble(lib, file, "Empty", 0, fileName) end
    if odd then trouble(lib, file, "OddLetters", 0, fileName) end
    if tooLong then trouble(lib, file, "TooLong", 0, fileName) end
end

--- The table of that name in that file, or nil.
function MyTables.find(lib, file, name)
    for i, t in ipairs(lib.table) do
        if t.name == name and lib.file[t.file] == file then return i end
    end
end

--- "Valley.txt" reads "Valley".
function MyTables.shownFile(file, size)
    local out = cut(file, size or FILE_NAME)
    if #out > 4 and out:sub(-4, -4) == "." then out = out:sub(1, -5) end
    return out
end

--- "d100", "d66", or "d12" for a dozen equal lines.
function MyTables.dieName(t) return "d" .. t.sides end

--- Where a problem is ("Valley.txt, line 14").
function MyTables.where(lib, p)
    local file = cut((p.what == "LongName" or p.what == "TooMany") and p.quote or lib.file[p.file], 40)
    if p.line > 0 then return file .. ", line " .. p.line end
    if p.what == "Gap" or p.what == "NoResults" then return file .. ", " .. p.quote end
    return file
end

local EXPLAIN = {
    NoNumber = '"%s" has no number, but the rest of the table does. Skipped.',
    Backwards = '"%s" runs backwards. Put the low number first. Skipped.',
    ZeroFirst = '"%s" starts at zero, but zero is the top of the die. Put it last. Skipped.',
    TooBig = '"%s" goes past ' .. MAX_NUMBER .. ", the biggest die. Skipped.",
    NoText = '"%s" has nothing after its number. Skipped.',
    NoName = 'A table with no name after its ##. It is listed as "%s".',
    NoResults = "This table has no results to roll, so it is not listed.",
    Empty = "There is no table in this file.",
    NotText = "This is not a plain text file. Save it as UTF-8 text.",
    OddLetters = 'Some letters cannot be read and show as "?". Save it as UTF-8 text.',
    TooLong = "Only the first " .. MyTables.FILE_BYTES / 1024 .. " KB is read. Split it into smaller files.",
    LongName = "This file's name is too long. Skipped.",
    NoRead = "This file could not be read.",
    TooMany = "There is room for " .. MyTables.MAX_TABLES .. " tables in " .. MyTables.MAX_FILES
        .. " files. The rest are not listed.",
}

--- What a problem is, in words.
function MyTables.explain(p)
    if p.what == "Overlap" then
        return '"' .. p.quote .. '" overlaps line ' .. p.b .. ". The first line wins."
    elseif p.what == "Gap" then
        local run = p.a == p.b and tostring(p.a) or (p.a .. " to " .. p.b)
        if p.more > 0 then
            return "Nothing for " .. run .. ", and " .. p.more .. " more. Rolling one of those says so."
        end
        return "Nothing for " .. run .. ". Rolling " .. (p.a == p.b and "it" or "one of those") .. " says so."
    end
    local words = EXPLAIN[p.what]
    return words:find("%%s") and words:format(p.quote) or words
end

-- ---- rolling ---------------------------------------------------------------------

--- The number for a roll of `t`: die(n) gives 0 to n - 1.
function MyTables.rollNumber(t, die)
    die = die or function(n) return math.random(0, n - 1) end
    if t.style == "d66" then
        local tens = die(6) + 1
        return tens * 10 + die(6) + 1
    end
    return die(t.sides) + 1
end

--- The roll that `num` makes on `t`: its words are kept, not a pointer into
-- the file, so the log reads the same after the file changes or goes. Its text
-- is empty when the table has nothing for the number.
function MyTables.look(t, num)
    local r = { table = t.name, text = "", number = num, sides = t.sides, lo = 0, hi = 0, style = t.style, newer = 0 }
    if t.style == "even" then
        r.text = t.results[num] and cut(t.results[num].whole, TEXT) or ""
        return r
    end
    for _, l in ipairs(t.results) do
        if l.number and l.rest ~= "" and l.hi <= MAX_NUMBER and num >= l.lo and num <= l.hi then
            r.lo, r.hi, r.text = l.lo, l.hi, cut(l.rest, TEXT)
            break
        end
    end
    return r
end

-- Where the first sentence ends, or nil when there is only one: after ".", "!"
-- or "?" and a space, but not after "Mr." or "St.".
local function sentence(s)
    local word = 1
    for i = 1, #s - 1 do
        local c = s:sub(i, i)
        if c == " " then word = i + 1 end
        if (c == "." or c == "!" or c == "?") and s:sub(i + 1, i + 1) == " "
            and not (c == "." and i - word <= 3 and s:sub(word, word):match("[A-Z]")) then
            return i
        end
    end
end

--- The first sentence.
function MyTables.title(r)
    if r.text == "" then return "Nothing for " .. r.number end
    local first = r.text:sub(1, sentence(r.text) or #r.text)
    -- One full stop goes; "..." stays.
    if #first > 1 and first:sub(-1) == "." and first:sub(-2, -2) ~= "." then first = first:sub(1, -2) end
    return first
end

--- The rest of it.
function MyTables.body(r)
    if r.text == "" then return "No line in the table has this number." end
    local e = sentence(r.text)
    return e and r.text:sub(e + 2) or ""
end

--- The dice: "Rolled 37 on d100 (31-40)", "Rolled 9 of 12".
function MyTables.meta(r)
    if r.style == "even" then return "Rolled " .. r.number .. " of " .. r.sides end
    local out = "Rolled " .. r.number .. " on d" .. r.sides
    return r.lo < r.hi and out .. " (" .. r.lo .. "-" .. r.hi .. ")" or out
end

--- One line.
function MyTables.brief(r) return r.table .. ": " .. MyTables.title(r) end

-- ---- the log ---------------------------------------------------------------------

-- The rolls kept, newest last. They sit among the built-in oracles' readings
-- by `newer`: how many of those came after.
function MyTables.add(log, r)
    table.insert(log, r)
    while #log > MyTables.LOG do table.remove(log, 1) end
end

--- A built-in oracle logged a reading.
function MyTables.readingLogged(log)
    for _, r in ipairs(log) do r.newer = math.min(255, r.newer + 1) end
end

local STYLES = { even = true, numbered = true, d66 = true }

--- The rolls of a saved log that this version can read.
function MyTables.validLog(log)
    local out = {}
    if type(log) ~= "table" then return out end
    for _, r in ipairs(log) do
        local ok = type(r) == "table" and type(r.table) == "string" and type(r.text) == "string" and STYLES[r.style]
        for _, k in ipairs({ "number", "sides", "lo", "hi", "newer" }) do
            ok = ok and type(r[k]) == "number" and r[k] >= 0 and r[k] <= MAX_NUMBER
        end
        if ok and r.number > 0 then MyTables.add(out, r) end
    end
    return out
end

--- Walks the oracles' readings, My tables' rolls and Mythic's together, newest
-- first: one comes up once everything logged after it has. Returns a list of
-- { reading = r }, { roll = r } and { mythic = r }.
function MyTables.merged(readings, rolls, mythics)
    local out, passed, left, myth = {}, 0, #rolls, mythics and #mythics or 0
    while true do
        local r, m = rolls[left], myth > 0 and mythics[myth] or nil
        if m and (m.readings <= passed or passed == #readings) and (m.rolls <= #rolls - left or left == 0) then
            table.insert(out, { mythic = m })
            myth = myth - 1
        elseif r and (r.newer <= passed or passed == #readings) then
            table.insert(out, { roll = r })
            left = left - 1
        elseif passed < #readings then
            table.insert(out, { reading = readings[#readings - passed] })
            passed = passed + 1
        else
            return out
        end
    end
end

-- ---- the settings ----------------------------------------------------------------

-- Which oracles show, in the list's order, by the names they are saved under.
-- The first five are the Oracle's genres 0 to 4.
MyTables.ORACLES = { "fantasy", "scifi", "mystery", "onepage", "recluse", "mythic", "mytables" }
local COUNT = #MyTables.ORACLES
MyTables.MYTHIC, MyTables.MINE = COUNT - 1, COUNT

--- hidden: the oracles that are off, by name. mine: My tables is the one in
-- use; mythic: or Mythic is, never both. total: Dice adds its dice up. file, table: the table rolled last.
-- rolls: the earlier dice, grouped by kind ("4 | 3 8"), newest last.
function MyTables.newOptions()
    return { hidden = {}, mine = false, mythic = false, total = true, file = "", table = "", rolls = {} }
end

--- The one in use: a built-in genre, unless one with its own save is.
function MyTables.inUse(o, genre)
    return o.mine and MyTables.MINE or o.mythic and MyTables.MYTHIC or genre + 1
end

function MyTables.shows(o, k) return not o.hidden[MyTables.ORACLES[k]] end

--- Shows or hides one. The last one showing cannot be hidden: false then.
function MyTables.toggle(o, k)
    local name = MyTables.ORACLES[k]
    if o.hidden[name] then
        o.hidden[name] = nil
        return true
    end
    local showing = 0
    for i = 1, COUNT do showing = showing + (MyTables.shows(o, i) and 1 or 0) end
    if showing <= 1 then return false end
    o.hidden[name] = true
    return true
end

--- `now`, or when it is hidden the next one that shows.
function MyTables.visible(o, now)
    for i = 0, COUNT - 1 do
        local k = (now - 1 + i) % COUNT + 1
        if MyTables.shows(o, k) then return k end
    end
    return now
end

function MyTables.keepRoll(o, dice)
    table.insert(o.rolls, dice)
    while #o.rolls > MyTables.ROLLS_KEPT do table.remove(o.rolls, 1) end
end

--- Settings as saved, with whatever is missing or unknown left as it starts,
-- so files from older and newer versions both read.
function MyTables.readOptions(saved)
    local o = MyTables.newOptions()
    if type(saved) ~= "table" then return o end
    if type(saved.hidden) == "table" then
        local n = 0
        for _, name in ipairs(MyTables.ORACLES) do
            if saved.hidden[name] then
                o.hidden[name] = true
                n = n + 1
            end
        end
        if n == COUNT then o.hidden = {} end
    end
    o.mine = saved.mine == true
    o.mythic = saved.mythic == true and not o.mine
    o.total = saved.total ~= false
    if type(saved.file) == "string" then o.file = saved.file end
    if type(saved.table) == "string" then o.table = saved.table end
    if type(saved.rolls) == "table" then
        for _, r in ipairs(saved.rolls) do
            if type(r) == "string" then MyTables.keepRoll(o, r) end
        end
    end
    return o
end

-- ---- the example -----------------------------------------------------------------

-- The file written to the tables folder when it is empty, so the format
-- explains itself: CrossDeck's examples/tables, letter for letter.
MyTables.EXAMPLE_NAME = "Example tables.txt"
MyTables.EXAMPLE = [[
# Tables of your own, for the Oracle's My tables.
# Copy .txt files like this one into /tables on the card.
# A line starting with one # is a note and never shows.
# Two of them, ##, start a table and give it its name.

## Weather on the road
# Numbers in front make the odds. The highest is the die: this is a d100.
01-30 Clear and still
31-50 Low cloud. The hills come and go.
51-65 A thin, steady rain. Everything you own is damp by noon.
66-78 Wind. It is in your face, whichever way you turn.
79-88 Fog. You hear the river before you see it.
89-95 A storm on the horizon, coming this way
96-00 Roll twice, and both are true

## Who is on the road?
# No numbers: every line is as likely as the next.
A tinker with a cart that squeaks in three keys
Two sisters who are not speaking to each other
A soldier walking home without boots
A child who says her goose knows the way
A tax collector, lost, and trying to hide it
Someone wearing your coat. You are also wearing your coat.
- 7 monks, one of them arguing with the other six

## Tavern names
# Numbered 11 to 66 in sixes: a d66, two dice read one after the other.
11-13 The Patient Eel
14-16 The Second Bell
21-23 The Borrowed Ladle
24-26 The Lantern and Louse
31-33 The Quiet Anvil
34-36 The Last Dry Step
41-43 The Honest Badger
44-46 The Upside-Down Boat
51-53 The Widow's Kettle
54-56 The Sleeping Magistrate
61-63 The Half Moon and a Bit
64-66 No name, only a painted fish

## How does it go wrong?
1 The door was never locked
2 Someone else got here first
3 It works, but it is loud
4 You are recognised
5 The price just went up
6 Nothing goes wrong. That is worse.
]]

return MyTables
