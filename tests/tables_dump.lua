-- My tables, for tests/check_tables.sh. Usage:
--   luajit tests/tables_dump.lua make DIR     writes test files to DIR
--   luajit tests/tables_dump.lua read FILE..  prints all My tables makes of them
package.path = "crossdeck.koplugin/?.lua;" .. package.path
local T = require("crossdeck/mytables")

if arg[1] == "make" then
    local dir, n = arg[2], 0
    local function file(text)
        n = n + 1
        local f = assert(io.open(string.format("%s/%05d.txt", dir, n), "wb"))
        f:write(text)
        f:close()
    end
    file(T.EXAMPLE)
    -- The forms CrossDeck's own tests go through.
    file("# a note\nOne\n\n  Two  \r\nThree\n")
    file("## Woods\n3 wolves\nA bear\n2d6 crows\n12:30, the bell\n6.5 metres of rope\n3-legged dog\n")
    file("## Woods\n- 3 wolves\n* 2 bears\n- 1-2 crows\n")
    file("## A\n01-05 A broken fence\n6 Rain\n7. Hail\n8: Snow\n9) Sun\n10 - Wind\n11 - 12 Fog\n13\226\128\14795 Calm\n"
        .. "96-00 Roll twice\n## B\n1 x\n2-3 y\n4\tz\n## C\n1 a\n2 b\n0 c\n3-9 d\n## D\n1-999 a\n000 b\n")
    file("## Runs\n11-13 a\n14-22 b\n23-36 c\n41-66 d\n## Holes\n11-15 a\n23-66 b\n## Not\n11-20 a\n1-10 b\n")
    file("## Rumours\n1-10 One\n11-20 Two\n15-25 Three\nWet cat\n40-30 Back\n00-05 Zero\n50-1200 Big\n26-30\n36-50 Last\n"
        .. "52 Late\n60 End\n##\nx\n## Hollow\n# only a note\n## Fine\na\nb\n")
    file("1 a\n3 c\n") file("") file("# notes only\n\n") file("\255\254a\0b\0") file("a\0b\0") file("ab\0c\n")
    file("\239\187\191## Weather\nRain") file("## M\ra\rb\r")
    file("## T\nIt\226\128\153s \226\128\156fine\226\128\157\226\128\166\nK\195\165re\nCaf\233\n")
    file("## \206\154\206\177\206\185\207\129\207\140\207\130\n1-3 \206\146\207\129\206\191\207\135\206\174. \206\149\206\184\206\189\206\191\207\130.\n4-6 \206\137\206\187\206\185\206\191\207\130\n")
    for _, w in ipairs({ 295, 296, 297, 298, 299, 300, 301, 400 }) do
        file("## L\n" .. ("x"):rep(w % 2) .. ("\195\165"):rep(math.floor(w / 2)) .. "\nnext\n" .. ("y"):rep(w) .. "\n")
        file(("\226\130\172"):rep(math.floor(w / 3)) .. ("z"):rep(w % 3) .. "\n# x\n" .. ("w "):rep(w))
    end
    file("## B\n" .. ("x"):rep(70000) .. "\n## After\ny\n")
    file(("a\n"):rep(32768)) file(("a\n"):rep(32768) .. "b") file(("a\n"):rep(32767) .. "\r\n\n") file(("7 ab\n"):rep(14000))
    local many = {}
    for i = 0, 199 do many[#many + 1] = "## Table " .. i .. "\na\nb\n" end
    file(table.concat(many))
    -- Words with every kind of sentence end.
    file("Mr. Finch waits. He is late.\nIs it over? No!\nAnd then...\nOh.\n.\nA. B. C. Done. More.\nWell... yes. So.\nEnd. \n")
    -- Any bytes at all.
    math.randomseed(7)
    local bits = { "## ", "#", "\n", "\n", "\r\n", "- ", "* ", "1", "0", "00", "-", "\226\128\147", ". ", ") ", " ", "a", "66", "11",
        "1000", "\195\165", "\206\169", "\233", "\t", "x\n", "12", ":", "\r", "|", "=", "999999999999", "1-6 ", "3-4 x\n", "7 y\n",
        "\0", "\127", "\194\160", "\226\128\139", "! ", "? ", "Mr. ", "21-26 z\n", "00-05 ", "9-2 q\n", "\240\159\144\186" }
    for i = 1, 6000 do
        local s = {}
        for _ = 1, math.random(0, 60) do s[#s + 1] = bits[math.random(#bits)] end
        if i % 7 == 0 then s[#s + 1] = ("a \195\165"):sub(math.random(3), -1):rep(math.random(1, 250)) end
        file(table.concat(s))
    end
    return
end

for line in io.lines() do
    local f = assert(io.open(line, "rb"))
    local text = f:read(T.FILE_BYTES + 1) or ""
    f:close()
    local lib = T.newLibrary()
    T.scan(lib, line:match("[^/]+$"), text)
    print("== " .. #lib.file .. " " .. #lib.table .. " " .. lib.problems)
    for _, p in ipairs(lib.problem) do print(T.where(lib, p) .. "|" .. T.explain(p)) end
    for _, t in ipairs(lib.table) do
        print(t.name .. "|" .. T.dieName(t) .. "|" .. ({ even = 0, numbered = 1, d66 = 2 })[t.style])
        for v = 1, math.min(t.sides, 120) do
            local r = T.look(t, v)
            print(r.text .. "|" .. T.title(r) .. "|" .. T.body(r) .. "|" .. T.meta(r) .. "|" .. T.brief(r))
        end
    end
end
