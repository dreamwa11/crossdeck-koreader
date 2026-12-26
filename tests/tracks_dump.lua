-- Plays random moves on clocks and tracks and prints every state, so
-- tests/check_tracks.sh can compare them with CrossDeck's own C++.
package.path = "crossdeck.koplugin/?.lua;" .. package.path
local Clocks = require("crossdeck/clocks")
local x = 12345
local function rnd(n) x = x * 16807 % 2147483647 return x % n end
local results = { miss = 1, weak = 2, strong = 3 }
for _ = 1, tonumber(arg[1]) do
    local list = Clocks.new()
    for _ = 1, 60 do
        local move, i, by = rnd(10), rnd(4) + 1, rnd(4)
        local t = list[i]
        if move == 0 then
            if by == 0 then Clocks.add(list, "clock") else Clocks.add(list, "track", rnd(6)) end
        elseif move == 1 then
            if t and by == 0 then Clocks.remove(list, i) end
        elseif move == 2 or move == 3 then
            if t then Clocks.tick(t, by == 0 and -1 or 1) end
        elseif move == 4 then
            if t then Clocks.adjust(t, ({ -4, 4, -1, 1 })[by + 1]) end
        elseif move == 5 then
            if t then Clocks.cycleSize(t) end
        elseif move == 6 then
            if t then Clocks.cycleName(t) end
        elseif move >= 8 then
            if t then Clocks.stretch(t, by < 2 and 1 or -1) end
        elseif t then
            Clocks.progressRoll(t, rnd)
        end
        for _, k in ipairs(list) do
            io.write(k.kind == "clock" and 0 or 1, " ", k.size, " ", k.filled, " ", results[k.result] or 0, " ",
                Clocks.name(k), " ", Clocks.status(k))
            if k.kind == "track" then
                io.write(" ", Clocks.length(k), Clocks.hasRoll(k) and " roll" or "", Clocks.canStretch(k) and " key" or "",
                    " ", Clocks.note(k))
            end
            io.write("|")
        end
        io.write("\n")
    end
end
