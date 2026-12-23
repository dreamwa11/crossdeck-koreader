--[[--
A bag of up to twelve dice. Seven kinds are on the row: d4, d6, d8, d10, d12,
d20 and d100. More dice has the rest: Fate dice (dF: -, 0 or +), d66 (two d6
read as tens and ones) and any other size from d2 to d1000. Roll them all, keep
the last six totals. Ported from CrossDeck's TabletopCore.

A kind is a number, as saves have it: 0 to 6 for the row's, 7 a dF, 8 a d66,
and 1000 and its sides for any other size: a d13 is 1013. A die's value counts
from 1; Dice.face has what it shows.
--]]--

local Dice = {}

-- The row's.
Dice.NAMES = { "d4", "d6", "d8", "d10", "d12", "d20", "d100" }
Dice.SIDES = { 4, 6, 8, 10, 12, 20, 100 }
Dice.FATE, Dice.D66, Dice.SIZED = 7, 8, 1000
Dice.MIN_SIDES, Dice.MAX_SIDES = 2, 1000
Dice.FIRST_SIZE = 13 -- what More dice offers before it is changed
Dice.MAX = 12
Dice.HISTORY = 6
local MAX_TOTAL = 100 * Dice.MAX -- what an earlier total is kept up to, as CrossDeck does

local ROW = {}
for i, sides in ipairs(Dice.SIDES) do ROW[sides] = i - 1 end

--- The kind with so many sides: one of the row's where there is one.
function Dice.of(sides) return ROW[sides] or Dice.SIZED + sides end

--- What it rolls from 1 to: 3 for a dF, 36 for a d66.
function Dice.sides(kind)
    if kind == Dice.FATE then return 3 end
    if kind == Dice.D66 then return 36 end
    return Dice.SIDES[kind + 1] or kind - Dice.SIZED
end

local function isSize(n)
    return type(n) == "number" and n % 1 == 0 and n >= Dice.MIN_SIDES and n <= Dice.MAX_SIDES and n ~= 66
end

function Dice.isKind(kind)
    if type(kind) ~= "number" or kind % 1 ~= 0 then return false end
    if kind >= 0 and kind <= Dice.D66 then return true end
    return isSize(kind - Dice.SIZED) and not ROW[kind - Dice.SIZED]
end

--- Whether it counts in a total: not a dF or a d66.
function Dice.addsUp(kind) return kind ~= Dice.FATE and kind ~= Dice.D66 end

--- "d6", "dF", "d66", "d1000"
function Dice.name(kind)
    if kind == Dice.FATE then return "dF" end
    return "d" .. (kind == Dice.D66 and 66 or Dice.sides(kind))
end

--- What a value shows: "5", "35" on a d66, "-", "0" or "+" on a dF.
function Dice.face(kind, value)
    if kind == Dice.FATE then return value == 1 and "-" or value == 3 and "+" or "0" end
    if kind == Dice.D66 then value = (math.floor((value - 1) / 6) + 1) * 10 + (value - 1) % 6 + 1 end
    return tostring(value)
end

--- More dice's size, `by` larger or smaller. Never 66, which would look like a
-- d66: past it instead.
function Dice.resize(size, by)
    local v = size + by
    if v == 66 then v = v + (by < 0 and -1 or 1) end
    return math.max(Dice.MIN_SIDES, math.min(Dice.MAX_SIDES, v))
end

--- A fresh bag: two six-sided dice, as CrossDeck starts.
function Dice.new()
    return { pick = { 1, 1 }, value = {}, rolled = false, totals = {} }
end

--- Whether a saved bag is one this version can read.
function Dice.valid(d)
    if type(d) ~= "table" or type(d.pick) ~= "table" or type(d.value) ~= "table" or type(d.totals) ~= "table" then
        return false
    end
    if #d.pick > Dice.MAX then return false end
    for _, k in ipairs(d.pick) do
        if not Dice.isKind(k) then return false end
    end
    return true
end

function Dice.add(d, kind)
    if #d.pick >= Dice.MAX then return false end
    table.insert(d.pick, kind)
    d.value = {}
    d.rolled = false
    return true
end

function Dice.remove(d, slot)
    if slot < 1 or slot > #d.pick then return end
    table.remove(d.pick, slot)
    table.remove(d.value, slot)
    if #d.pick == 0 then d.rolled = false end
end

function Dice.clear(d)
    d.pick = {}
    d.value = {}
    d.rolled = false
end

--- The dice that add up, added up.
function Dice.total(d)
    local sum = 0
    for i, kind in ipairs(d.pick) do
        if Dice.addsUp(kind) then sum = sum + (d.value[i] or 0) end
    end
    return sum
end

--- rng(n) gives 0..n-1.
function Dice.roll(d, rng)
    if #d.pick == 0 then return end
    rng = rng or function(n) return math.random(0, n - 1) end
    if d.rolled then
        -- The last result joins the earlier totals before the new one replaces it.
        table.insert(d.totals, math.min(Dice.total(d), MAX_TOTAL))
        while #d.totals > Dice.HISTORY do table.remove(d.totals, 1) end
    end
    for i, kind in ipairs(d.pick) do
        d.value[i] = 1 + rng(Dice.sides(kind))
    end
    d.rolled = true
end

--- How many of each kind there are: counts[kind], 0 for none.
function Dice.counts(d)
    local counts = setmetatable({}, { __index = function() return 0 end })
    for _, k in ipairs(d.pick) do counts[k] = counts[k] + 1 end
    return counts
end

-- The kinds in the bag, smallest first, then the dF and the d66.
local function kindsOf(d)
    local function order(k) return Dice.addsUp(k) and Dice.sides(k) or Dice.MAX_SIDES + k end
    local kinds, seen = {}, {}
    for _, k in ipairs(d.pick) do
        if not seen[k] then table.insert(kinds, k) end
        seen[k] = true
    end
    table.sort(kinds, function(a, b) return order(a) < order(b) end)
    return kinds
end

--- What a roll says, in parts, each { value =, name = }. By kind; or, with
-- `totals`, the dice that add up (`count` of them), then the dF's own sum, then
-- the d66s. `space` goes between the values of one kind.
function Dice.parts(d, totals, space)
    local counts, parts, plain = Dice.counts(d), {}, nil
    for _, k in ipairs(kindsOf(d)) do
        local n, name = counts[k], Dice.name(k)
        if totals and Dice.addsUp(k) then
            if not plain then
                plain = { value = tostring(Dice.total(d)), name = "", count = 0 }
                table.insert(parts, plain)
            end
            plain.name = plain.name .. (plain.count > 0 and " + " or "") .. n .. name
            plain.count = plain.count + n
        else
            local faces, sum = {}, 0
            for i, kind in ipairs(d.pick) do
                if kind == k then
                    local v = d.value[i] or 0
                    table.insert(faces, Dice.face(k, v))
                    sum = sum + v - 2
                end
            end
            local value = table.concat(faces, space or " ")
            if totals and k == Dice.FATE then value = (sum > 0 and "+" or "") .. sum end
            table.insert(parts, { value = value, name = (n > 1 and n or "") .. name })
        end
    end
    return parts
end

--- Every part's values in a line: "4 | 3 8" for a d6 and two d10s, and
-- "11 | +2 | 35" with totals.
function Dice.result(d, totals)
    local values = {}
    for i, p in ipairs(Dice.parts(d, totals)) do values[i] = p.value end
    return table.concat(values, " | ")
end

function Dice.grouped(d) return Dice.result(d, false) end

--- "2d6 + 1d20"
function Dice.formula(d)
    local counts, parts = Dice.counts(d), {}
    for i, k in ipairs(kindsOf(d)) do parts[i] = counts[k] .. Dice.name(k) end
    return table.concat(parts, " + ")
end

-- ---- the save ------------------------------------------------------------------------

-- A bag is saved as every version has: the row's dice only, so that an older
-- one can read it. What is not on the row is saved beside it, with all the dice
-- in their order and More dice's size.

local function rowOnly(d)
    local row = { pick = {}, value = {}, totals = d.totals }
    for i, k in ipairs(d.pick) do
        if k < #Dice.NAMES then
            table.insert(row.pick, k)
            table.insert(row.value, d.value[i])
        end
    end
    row.rolled = d.rolled and #row.pick > 0
    return row
end

--- The bag as older versions know it, and the rest: nil when there is no more
-- to say.
function Dice.toSave(d, size)
    local row = rowOnly(d)
    if #row.pick == #d.pick then
        return d, size ~= Dice.FIRST_SIZE and { size = size } or nil
    end
    return row, { size = size, pick = d.pick, value = d.value, rolled = d.rolled }
end

local function same(a, b)
    if #a ~= #b then return false end
    for i, v in ipairs(a) do
        if b[i] ~= v then return false end
    end
    return true
end

--- Reads the two back: the bag and More dice's size. Damage in the rest leaves
-- the row's dice. So does a row that no longer matches: an older version has
-- rolled since, and its dice are the newer.
function Dice.fromSave(row, more)
    local d = Dice.valid(row) and row or Dice.new()
    if type(more) ~= "table" then return d, Dice.FIRST_SIZE end
    local size = isSize(more.size) and more.size or Dice.FIRST_SIZE
    local all = { pick = more.pick, value = more.value, rolled = more.rolled, totals = d.totals }
    if type(all.rolled) ~= "boolean" or not Dice.valid(all) then return d, size end
    if #all.value ~= (all.rolled and #all.pick or 0) then return d, size end
    for i, v in ipairs(all.value) do
        if type(v) ~= "number" or v % 1 ~= 0 or v < 1 or v > Dice.sides(all.pick[i]) then return d, size end
    end
    local was = rowOnly(all)
    if was.rolled ~= d.rolled or not same(was.pick, d.pick) or not same(was.value, d.value) then return d, size end
    return all, size
end

return Dice
