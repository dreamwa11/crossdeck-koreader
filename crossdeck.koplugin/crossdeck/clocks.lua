--[[--
Clocks and progress tracks: up to four, each named from a short list.

A clock (Blades in the Dark) is a circle of 4, 6 or 8 slices; when the last
fills, its event happens. A track is boxes of four ticks, ten unless its length is
changed. Ironsworn's (CC BY 4.0) have a rank: each MARK adds what it gives
(troublesome three boxes, epic one tick), and a progress roll sets the full
boxes against two d10. That is a rule about ten boxes, so a shorter track has no
roll. A plain one is no game's: a box a MARK, and no roll.
Ported from CrossDeck's TabletopCore.
--]]--

local Clocks = {}

Clocks.MAX = 4
Clocks.BOXES = 10
Clocks.CLOCK_NAMES = { "DANGER", "ALARM", "PURSUIT", "RITUAL", "DEADLINE", "RIVAL",
                       "STORM", "PROJECT", "SIEGE", "PLAGUE", "ESCAPE", "SECRET" }
-- Saves keep the place in these lists: only ever add at the end.
Clocks.TRACK_NAMES = { "VOW", "JOURNEY", "FIGHT", "BOND", "QUEST", "DISCOVERY", "EXPEDITION", "DEBT",
                       "PROJECT", "TASK", "PROMISE" }
Clocks.RANKS = { "TROUBLESOME", "DANGEROUS", "FORMIDABLE", "EXTREME", "EPIC", "PLAIN" } -- 0..5
Clocks.RANK_TICKS = { 12, 8, 4, 2, 1, 4 }
Clocks.DANGEROUS, Clocks.PLAIN = 1, 5

-- A tracker: { kind = "clock" or "track", size = slices (4, 6, 8) or rank
-- (0..5), filled = slices or ticks, name = 0-based index into its
-- list, result = nil or "miss", "weak", "strong", dice = { d10, d10 },
-- length = a track's boxes, 1 to 9: nil is all ten, as every save had }.

function Clocks.new() return {} end

function Clocks.valid(list)
    if type(list) ~= "table" or #list > Clocks.MAX then return false end
    for _, k in ipairs(list) do
        if type(k) ~= "table" or (k.kind ~= "clock" and k.kind ~= "track") or type(k.size) ~= "number"
            or type(k.filled) ~= "number" or type(k.name) ~= "number" then
            return false
        end
        -- A rank from some later version has no step here.
        if k.kind == "track" and not Clocks.RANK_TICKS[k.size + 1] then return false end
    end
    return true
end

--- What a save held. A length that cannot be, or that an older version (which
-- knows none) has since filled past, leaves the track its ten boxes.
function Clocks.fromSave(list)
    if not Clocks.valid(list) then return Clocks.new() end
    for _, k in ipairs(list) do
        local n = k.length
        if n ~= nil and (k.kind ~= "track" or type(n) ~= "number" or n % 1 ~= 0 or n < 1 or n >= Clocks.BOXES
            or k.filled > n * 4) then
            k.length = nil
        end
    end
    return list
end

local function names(kind) return kind == "clock" and Clocks.CLOCK_NAMES or Clocks.TRACK_NAMES end

function Clocks.name(k)
    local list = names(k.kind)
    return list[k.name + 1] or list[1]
end

function Clocks.isPlain(k) return k.kind == "track" and k.size == Clocks.PLAIN end

function Clocks.length(k) return k.length or Clocks.BOXES end

--- What it has room for, in slices or ticks.
function Clocks.room(k) return k.kind == "clock" and k.size or Clocks.length(k) * 4 end

-- One box, or as many as have a tick in them.
local function shortest(k) return math.max(1, math.ceil(k.filled / 4)) end

--- Whether it has a progress roll: a rank and all ten boxes.
function Clocks.hasRoll(k)
    return k.kind == "track" and not Clocks.isPlain(k) and Clocks.length(k) == Clocks.BOXES
end

--- And a full box to roll with: with none it would always miss.
function Clocks.canRoll(k) return Clocks.hasRoll(k) and k.filled >= 4 end

function Clocks.canStretch(k) return k.kind == "track" and shortest(k) < Clocks.BOXES end

--- A box longer or shorter: round from ten to the shortest it can be, and back.
function Clocks.stretch(k, dir)
    if not Clocks.canStretch(k) then return false end
    local least, to = shortest(k), Clocks.length(k) + (dir > 0 and 1 or -1)
    if to > Clocks.BOXES then to = least elseif to < least then to = Clocks.BOXES end
    k.length = to < Clocks.BOXES and to or nil
    k.result = nil
    return true
end

--- What one MARK adds, in words: 2 and "BOXES", or 1 and "TICK".
function Clocks.step(rank)
    local ticks = Clocks.RANK_TICKS[rank + 1]
    if ticks >= 4 then return ticks / 4, ticks == 4 and "BOX" or "BOXES" end
    return ticks, ticks == 1 and "TICK" or "TICKS"
end

--- "DANGEROUS: 2 BOXES A MARK"
function Clocks.stepLine(k)
    local n, unit = Clocks.step(k.size)
    return Clocks.RANKS[k.size + 1] .. ": " .. n .. " " .. unit .. " A MARK"
end

--- Adds a clock, or a track of `rank` (plain when not given).
function Clocks.add(list, kind, rank)
    if #list >= Clocks.MAX then return false end
    local k = { kind = kind, size = kind == "clock" and 4 or rank or Clocks.PLAIN, filled = 0, name = 0 }
    -- A name not already on screen, if there is one. A plain track looks from
    -- PROJECT on first, past Ironsworn's.
    local count = #names(kind)
    local first = 0
    for i, name in ipairs(Clocks.TRACK_NAMES) do
        if Clocks.isPlain(k) and name == "PROJECT" then first = i - 1 end
    end
    for at = 0, count - 1 do
        local c = (first + at) % count
        local used = false
        for _, o in ipairs(list) do used = used or (o.kind == kind and o.name == c) end
        if not used then
            k.name = c
            break
        end
    end
    table.insert(list, k)
    return true
end

function Clocks.remove(list, i) table.remove(list, i) end

function Clocks.isFull(k) return k.filled >= Clocks.room(k) end

-- So many slices or ticks more, or less, within what there is room for.
local function move(k, by)
    local v = math.max(0, math.min(Clocks.room(k), k.filled + by))
    if v == k.filled then return false end
    k.filled = v
    k.result = nil
    return true
end

--- A slice or a MARK, either way.
function Clocks.tick(k, dir)
    local step = k.kind == "clock" and 1 or Clocks.RANK_TICKS[k.size + 1]
    return move(k, dir > 0 and step or -step)
end

--- A track by so many ticks, whatever its rank.
function Clocks.adjust(k, ticks) return k.kind == "track" and move(k, ticks) end

--- 4, 6, 8 slices; or the next rank.
function Clocks.cycleSize(k)
    if k.kind == "clock" then
        k.size = k.size == 4 and 6 or k.size == 6 and 8 or 4
        if k.filled > k.size then k.filled = k.size end
    else
        k.size = (k.size + 1) % #Clocks.RANKS
        if Clocks.isPlain(k) then k.result = nil end
    end
end

function Clocks.cycleName(k) k.name = (k.name + 1) % #names(k.kind) end

--- Ironsworn's progress move: the full boxes against two challenge dice.
function Clocks.progressRoll(k, rng)
    if not Clocks.canRoll(k) then return end
    rng = rng or function(n) return math.random(0, n - 1) end
    k.dice = { rng(10) + 1, rng(10) + 1 }
    local score = math.floor(k.filled / 4)
    local beat = (score > k.dice[1] and 1 or 0) + (score > k.dice[2] and 1 or 0)
    k.result = beat == 2 and "strong" or beat == 1 and "weak" or "miss"
end

--- What a tracker says under its picture: how far along, or the roll.
function Clocks.status(k)
    if k.kind == "clock" then
        if Clocks.isFull(k) then return "FULL: IT HAPPENS" end
        return k.filled .. " OF " .. k.size
    end
    if k.result then
        return k.result == "strong" and "STRONG HIT" or k.result == "weak" and "WEAK HIT" or "MISS"
    end
    local ticks = k.filled % 4
    local boxes = math.floor(k.filled / 4)
    return boxes .. (boxes == 1 and " BOX" or " BOXES")
        .. (ticks > 0 and ", " .. ticks .. (ticks == 1 and " TICK" or " TICKS") or "")
end

--- Under a track's name: what a roll set against what, or what it needs, or
-- what a MARK adds.
function Clocks.note(k)
    if k.result then
        local boxes = math.floor(k.filled / 4)
        return string.format("%d box%s vs %d and %d", boxes, boxes == 1 and "" or "es", k.dice[1], k.dice[2])
    end
    if Clocks.hasRoll(k) and not Clocks.canRoll(k) then return "ROLL needs a full box" end
    return Clocks.stepLine(k)
end

function Clocks.sizeLabel(k)
    if k.kind == "clock" then return "SIZE " .. k.size end
    return Clocks.RANKS[k.size + 1]
end

return Clocks
