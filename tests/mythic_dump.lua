-- Mythic sessions, for tests/check_mythic.sh: the same moves and dice as the
-- C++ there. Usage: luajit tests/mythic_dump.lua SESSIONS
package.path = "crossdeck.koplugin/?.lua;" .. package.path
local M = require("crossdeck/mythic")
local x = 12345
local function rnd(n)
    x = x * 16807 % 2147483647
    return x % n
end
local NAMES = { "Mira", "  Old mill \n", "\195\133ke Sj\195\182berg", "\206\156\206\177\207\129\206\175\206\177", "", "   " }
local function show(s)
    io.write(M.serialize(s))
    for _, r in ipairs(s.log) do
        print(M.heading(r) .. "|" .. M.title(r) .. "|" .. M.body(r) .. "|" .. M.focus(r) .. "|" .. M.who(r) .. "|"
            .. M.meaning(r) .. "|" .. M.meta(r) .. "|" .. M.brief(r) .. "|" .. M.detail(r))
    end
end
for i = 0, M.TABLES - 1 do print(M.tableKey(i)) end
for o = 0, 8 do for c = 1, 9 do print(M.chanceOf(o, c)) end end
for _ = 1, tonumber(arg[1]) do
    local s = M.new()
    for _ = 1, 120 do
        local a = rnd(14)
        if a < 2 then M.ask(s, rnd(9), rnd)
        elseif a == 2 then M.scene(s, rnd)
        elseif a == 3 then M.event(s, rnd)
        elseif a == 4 then M.words(s, rnd(M.TABLES), rnd)
        elseif a == 5 then M.stepChaos(s, rnd(2) == 1)
        elseif a < 8 then
            local which, k = rnd(2), rnd(9)
            local name = NAMES[k + 1] or ("w"):rep(rnd(45)) .. "\195\165\226\130\172" .. rnd(20)
            print(({ yes = 0, full = 1, thrice = 2, blank = 3 })[(M.add(s, which, name))])
        elseif a == 8 then print(M.pickLine(s, rnd(2), rnd) and 1 or 0)
        elseif a == 9 then M.remove(s, rnd(2), rnd(25) + 1)
        elseif a == 10 then
            local which, line = rnd(2), rnd(25)
            M.rename(s, which, line + 1, NAMES[rnd(6) + 1])
        elseif a == 11 then M.again(s, rnd)
        elseif a == 12 then M.readingLogged(s)
        elseif rnd(30) == 0 then M.clearList(s, rnd(2))
        else M.rollLogged(s) end
    end
    show(s)
    -- The save read back, whole and then damaged.
    local save = M.serialize(s)
    show(M.parse(save))
    local bytes = { save:byte(1, -1) }
    for _ = 1, 12 do
        local at = rnd(#bytes)
        bytes[at + 1] = rnd(3) == 0 and rnd(255) + 1 or ("0123456789\n "):byte(rnd(12) + 1)
    end
    for k, b in ipairs(bytes) do bytes[k] = string.char(b) end
    show(M.parse(table.concat(bytes)))
end
