--[[--
A folder of .txt files in KOReader's home folder (where your books are), as
Prompts and My tables read them.
--]]--

local lfs = require("libs/libkoreader-lfs")

local Folder = {}

--- The folder called `name` in KOReader's home folder.
function Folder.inHome(name)
    local home = require("apps/filemanager/filemanagerutil").getDefaultDir()
    return home:gsub("/$", "") .. "/" .. name
end

local function list(dir)
    local files = {}
    if lfs.attributes(dir, "mode") == "directory" then
        for name in lfs.dir(dir) do
            if name:sub(1, 1) ~= "." and name:match("%.[tT][xX][tT]$")
                and lfs.attributes(dir .. "/" .. name, "mode") == "file" then
                table.insert(files, name)
            end
        end
    end
    table.sort(files, function(a, b)
        local la, lb = a:lower(), b:lower()
        if la ~= lb then return la < lb end
        return a < b
    end)
    return files
end

--- The .txt files in `dir`, A to Z. A missing folder is made, and one with no
-- .txt file in it gets the example, so the format explains itself.
function Folder.files(dir, exampleName, example)
    if lfs.attributes(dir, "mode") ~= "directory" then lfs.mkdir(dir) end
    local files = list(dir)
    if #files == 0 then
        local f = io.open(dir .. "/" .. exampleName, "wb")
        if f then
            f:write(example)
            f:close()
            files = list(dir)
        end
    end
    return files
end

--- The first `size` bytes of a file, or nil when it cannot be read.
function Folder.read(path, size)
    local f = io.open(path, "rb")
    if not f then return nil end
    local text, err = f:read(size)
    f:close()
    if err then return nil end
    return text or ""
end

return Folder
