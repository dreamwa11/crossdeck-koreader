--[[--
Where CrossDeck keeps its state: settings/crossdeck.lua in KOReader's
settings folder. Each tool's part is checked when it is read, so a file from
another version starts that tool afresh instead of breaking it. Mythic and the
dice log have files of their own, settings/crossdeck_mythic.lua and
settings/crossdeck_dicelog.lua, holding the text CrossDeck saves; versions
without them never touch them.
--]]--

local DataStorage = require("datastorage")
local LuaSettings = require("luasettings")
local Cards = require("crossdeck/cards")
local Clocks = require("crossdeck/clocks")
local Dice = require("crossdeck/dice")
local DiceLog = require("crossdeck/dicelog")
local HP = require("crossdeck/hitpoints")
local Map = require("crossdeck/mapcrawl")
local MyTables = require("crossdeck/mytables")
local Mythic = require("crossdeck/mythic")
local Oracle = require("crossdeck/oracle")
local Prompts = require("crossdeck/prompts")
local Turns = require("crossdeck/turns")

local Store = {}

Store.VERSION = 1

-- The parts with a file of their own: where in the state, and who reads it.
local FILES = {
    { key = "mythic", file = "/crossdeck_mythic.lua", core = Mythic },
    { key = "diceLog", file = "/crossdeck_dicelog.lua", core = DiceLog },
}

function Store.open()
    local settings = LuaSettings:open(DataStorage:getSettingsDir() .. "/crossdeck.lua")
    local state = {}
    local cards = settings:readSetting("cards")
    state.cards = type(cards) == "table" and Cards.validDeck(cards.deck, Cards.PLAYING + Cards.JOKERS)
        and cards or Cards.newPlaying()
    local tarot = settings:readSetting("tarot")
    if type(tarot) == "table" and Cards.validDeck(tarot.deck, Cards.TAROT)
        and (tarot.arcana == 0 or tarot.arcana == 1 or tarot.arcana == 2) then
        state.tarot = tarot
    else
        state.tarot = Cards.newTarot()
    end
    local hp = settings:readSetting("hp")
    state.hp = HP.valid(hp) and hp or HP.new()
    local clocks = settings:readSetting("clocks")
    state.clocks = Clocks.valid(clocks) and clocks or Clocks.new()
    local turns = settings:readSetting("turns")
    state.turns = Turns.valid(turns) and turns or Turns.new()
    local map = settings:readSetting("map")
    state.map = Map.valid(map) and map or Map.new(0)
    local prompts = settings:readSetting("prompts")
    state.prompts = Prompts.valid(prompts) and prompts or Prompts.new()
    local lastTool = settings:readSetting("lastTool")
    state.lastTool = type(lastTool) == "string" and lastTool or nil
    state.dice, state.dieSize = Dice.fromSave(settings:readSetting("dice"), settings:readSetting("diceMore"))
    local oracle = settings:readSetting("oracle")
    if type(oracle) == "table" and type(oracle.log) == "table" then
        local log = {}
        for _, r in ipairs(oracle.log) do
            if Oracle.valid(r) then table.insert(log, r) end
        end
        oracle.log = log
        if type(oracle.odds) ~= "number" or oracle.odds < 0 or oracle.odds > 4 then oracle.odds = 2 end
        if type(oracle.genre) ~= "number" or oracle.genre < 0 or oracle.genre > 4 then oracle.genre = 0 end
    else
        oracle = Oracle.new()
    end
    state.oracle = oracle
    -- My tables: its rolls and settings are kept apart, so a file from before
    -- it reads the same, and an older version still reads this one.
    state.rolls = MyTables.validLog(settings:readSetting("rolls"))
    state.options = MyTables.readOptions(settings:readSetting("options"))
    state.files = {}
    for i, f in ipairs(FILES) do
        local own = LuaSettings:open(DataStorage:getSettingsDir() .. f.file)
        state[f.key] = f.core.parse(own:readSetting("save"))
        state.files[i] = { settings = own, saved = f.core.serialize(state[f.key]) }
    end
    return settings, state
end

function Store.save(settings, state)
    settings:saveSetting("version", Store.VERSION)
    settings:saveSetting("cards", state.cards)
    settings:saveSetting("tarot", state.tarot)
    -- More dice's are beside the row's: an older version reads the row's.
    local row, more = Dice.toSave(state.dice, state.dieSize)
    settings:saveSetting("dice", row)
    if more then settings:saveSetting("diceMore", more) else settings:delSetting("diceMore") end
    settings:saveSetting("lastTool", state.lastTool)
    settings:saveSetting("hp", state.hp)
    settings:saveSetting("clocks", state.clocks)
    settings:saveSetting("turns", state.turns)
    settings:saveSetting("map", state.map)
    settings:saveSetting("prompts", state.prompts)
    settings:saveSetting("oracle", state.oracle)
    settings:saveSetting("rolls", state.rolls)
    settings:saveSetting("options", state.options)
    settings:flush()
    -- Each written only when it changed.
    for i, f in ipairs(FILES) do
        local own, text = state.files[i], f.core.serialize(state[f.key])
        if text ~= own.saved then
            own.settings:saveSetting("save", text)
            own.settings:flush()
            own.saved = text
        end
    end
end

return Store
