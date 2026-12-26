# In step with CrossDeck

This plugin follows the tabletop and story tools of
[CrossDeck](https://github.com/dreamwa11/crossdeck), branch `main`.

| | |
| --- | --- |
| **Up to date with** | `023528c63c2c0e635569af86502601564640dec7` |
| **CrossDeck version** | 1.23.0 (2026-12-26) |
| **Plugin version** | 0.8.0 |

"Up to date" means that every change to the files below, up to that commit, is
in the plugin or was left out on purpose. Update this table and the log at the
end with each sync.

## What follows what

Plugin files are in `crossdeck.koplugin/crossdeck/`. CrossDeck's are in
`src/apps_local/tabletop/` (T) and `src/apps_local/story/` (S).

| Screen | Plugin: screen | Plugin: rules | CrossDeck: screen | CrossDeck: rules |
| --- | --- | --- | --- | --- |
| Menu | `homescreen.lua` | | T `TabletopScreens.cpp` (`status`, `buildMenu`) | |
| Cards | `cardsscreen.lua`, `cardart.lua` | `cards.lua` | T `TabletopScreens.cpp` (`buildCards`) | T `TabletopCore` |
| Tarot | `cardsscreen.lua`, `cardart.lua` | `cards.lua` | T `TabletopScreens.cpp` (`buildTarot`) | T `TabletopCore` |
| Dice, More dice, its log | `dicescreen.lua` | `dice.lua`, `dicelog.lua` | T `TabletopScreens.cpp` (`buildDice`, `buildDiceMore`, `buildDiceLog`, `diceGroups`, `diceRow`) | T `TabletopCore`, `DiceLog` |
| Oracle, its log | `oraclescreen.lua` | `oracle.lua`, `engines.lua`, `oracle_tables.lua` | T `TabletopScreens.cpp` (`buildOracle`, `buildOracleLog`) | T `TabletopOracle`, `TabletopEngines`, `OracleTables.h` |
| My tables, Oracles, Check files | `mytablesscreen.lua` | `mytables.lua`, `folder.lua` | T `TabletopScreens.cpp` (`buildMyTables`, `buildOracles`, `buildCheckFiles`) | T `MyTables` |
| Mythic GME 2e, its Words and Lists | `mythicscreen.lua` | `mythic.lua`; the text in `../mythic/` | T `TabletopScreens.cpp` (`buildMythic`, `buildMythicWords`, `buildMythicLists`) | T `Mythic`, `mythic/mythic.txt` |
| Hit Points | `hpscreen.lua` | `hitpoints.lua` | T `TabletopScreens.cpp` (`buildHitPoints`) | T `TabletopCore` |
| Clocks and tracks | `clocksscreen.lua` | `clocks.lua` | T `TabletopScreens.cpp` (`buildClocks`, `moveRow`, `adjustRow`, `editRow`, `addRow`, `statusLine`, `noteLine`) | T `TabletopCore` |
| Prompts | `promptsscreen.lua` | `prompts.lua`, `folder.lua` | S `PromptsActivity.cpp` | S `PromptsCore` |
| Turns | `turnsscreen.lua` | `turns.lua` | S `TurnsActivity.cpp` | S `TurnsCore` |
| Map Crawl | `mapscreen.lua` | `mapcrawl.lua` | S `MapCrawlActivity.cpp` | S `MapCrawlCore` |

What a tap does, for every screen from T, is in T `TabletopActivity.cpp`.

Shared by several screens:

| Plugin | CrossDeck |
| --- | --- |
| `ui.lua` (header, keys, bars, story titles) | T `TabletopScreens.cpp`, S `StoryUi.cpp` |
| `store.lua` (what is saved, and checking it) | the save and load code in the `Core` files, `MyTables` and `TabletopActivity.cpp` |
| the story tools' words | `lib/I18n/translations/english.yaml` (`STR_STORY_*`) |
| `art/`, made by `tools/gen_art.py` | T `art/` |
| `icons/` | T `art/` (dice, crystal ball), S `MapCrawlIcons.h` |
| `oracle_tables.lua`, made by `tools/gen_oracle_tables.py` | T `OracleTables.h` |
| `../mythic/`, made by `tools/gen_mythic.py` | T `mythic/mythic.txt`, `mythic/LICENSE.md` |
| the examples in `prompts.lua` and `mytables.lua` | S `PromptsCore.cpp`, `examples/tables/` |
| `credits.lua`, `THIRD-PARTY-NOTICES.md` | T `art/ATTRIBUTION.md` |
| README: the tools, "Your own roll tables" | README: the same parts |

## Different on purpose

A sync leaves these as they are.

- `main.lua`, the CrossDeck menu's layout, the **Go to** list, gestures, and the
  focus ring for readers with buttons are the plugin's own.
- Layouts are fitted to screens shorter than CrossDeck's (from 480x640 units).
- The `tables` and `prompts` folders are in KOReader's home folder, and the app
  shows where; CrossDeck has them at the top of the card.
- The dice log's save is in `settings/crossdeck_dicelog.lua`, holding the same
  lines as CrossDeck's `dicelog.sav`. Its CLEAR asks first, as the oracle's log
  does here. On a short screen the tray goes six dice to a row, to leave room for
  an earlier roll, and a very wide roll is written smaller instead of cut.
- Dice that are not on the row are saved under `diceMore`, beside the row's, which
  an older version still reads (CrossDeck's `X` line). If an older version has
  changed the row since, the row counts.
- A track's length is saved with the track, only when it is not 10, and PROMISE by
  its place in the names (CrossDeck's `L` line). A track an older version has
  filled past its length has 10 boxes again.
- Mythic's save is in `settings/crossdeck_mythic.lua`, holding the same lines as
  CrossDeck's `mythic.sav`. Words shows 16 tables a page, CrossDeck 20. In
  `mythic/LICENSE.md` one sentence names the plugin's zip, not the firmware.
- Letters outside English need no stand-in font here.
- The plugin numbers people in Turns without a limit; CrossDeck's one-byte
  counter can swap ties after 256 additions.

## Log

| Date | CrossDeck | Plugin | Ported | Skipped |
| --- | --- | --- | --- | --- |
| 2026-12-22 | `8257037` | 0.3.0 | My tables, the list of oracles, the dice TOTAL switch, the new Turns, more room in Clocks | the web and Dessen versions, the device's shelf |
| 2026-12-22 | `95ea1c9` | 0.4.0 | Mythic GME 2e, and its place in the list of oracles and the log | Mythic on the web and as a Dessen app; how the Dessen apps are tested |
| 2026-12-23 | `7850b9b` | 0.5.0 | the dice log, and the earlier rolls with their dice | the same on the web and in the Dessen app |
| 2026-12-23 | `912ffdd` | 0.6.0 | tracks say what a mark adds, plain tracks, corrections by a box or a tick | the same on the web and in the Dessen app; the version bump; a workflow; code formatting |
| 2026-12-23 | `4dd695e` | 0.7.0 | d66, Fate dice, any size of die, and More dice | the same on the web and in the Dessen app; the version bump |
| 2026-12-26 | `023528c` | 0.8.0 | tracks of 1 to 10 boxes, tick keys, a roll that explains itself, PROMISE | the same on the web and in the Dessen app; the version bump; Pair Pressure, a game of the firmware's own |
