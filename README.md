# CrossDeck for KOReader

Tabletop tools for solo roleplaying, from the
[CrossDeck](https://github.com/dreamwa11/crossdeck) e-reader firmware, as a
[KOReader](https://koreader.rocks) plugin: so Kobo, Kindle, PocketBook and other
readers that run KOReader can use them too.

![All nine tools, and the Oracle on My tables, on a 1072x1448 screen](docs/screenshots.png)

**Status: early, and not yet tried on a real e-reader.** It is tested in
KOReader's own desktop build (2026.07.1) at several screen sizes; if you try it
on a device, an issue saying how it went helps a lot.

## The tools

All nine of CrossDeck's tabletop and story tools:

- **Cards**: a deck of 52 playing cards, or 54 with the jokers. DRAW turns one
  over; the last five draws stay in a strip underneath.
- **Tarot**: all 78 cards, or only the major or minor arcana, drawn one at a
  time or as a past-present-future spread, with reversals on or off. The cards
  are Pamela Colman Smith's 1909 drawings, with each card's name under it.
- **Dice**: tap a die kind to add it (d4, d6, d8, d10, d12, d20, d100, up to
  twelve), ROLL rolls them all. The last key, **+ more**, has a coin, Fate dice
  (dF), d66 and any other size from d2 to d1000; dF and d66 are shown beside the
  total, never added to it. Tap a die in the tray to take it away. The last
  rolls stay underneath, each with its total, its dice and what every die came
  up; LOG has the last fifty. The TOTAL switch turns the adding-up off and shows
  each kind of die by itself (4 | 3 8), for games that set one kind against
  another.
- **Oracle**: ask a yes/no question at five odds (10% to 90%), or roll on a
  table: spark, detail, twist, person, place, clue, danger, chance, fight. The
  key at the top opens a list of oracles: Ironsworn (fantasy), Starforged
  (sci-fi), CrossDeck's small-town mystery tables, the One Page Solo Engine,
  Recluse, Mythic GME 2e, and My tables. Pick the one to use, and turn off the ones you don't
  want to see. LOG keeps the last fifty readings in full; AGAIN rolls the last
  one again.
- **Mythic GME 2e**: *Mythic Game Master Emulator Second Edition* by Tana
  Pigeon, as one more oracle: the Fate Chart at all nine odds, each showing its
  chance at the current Chaos Factor; scenes that go as expected, altered or
  interrupted; random events with their focus; all 47 Meaning Tables; and the
  Threads and Characters lists that events draw on. Unofficial, and
  [under its own license](#mythic-is-not-mit).
- **My tables**: roll tables of your own, as one more oracle, from plain .txt
  files. See [Your own roll tables](#your-own-roll-tables).
- **Hit Points**: one, two or three counters with -1, -5, +1 and +5, a
  starting value, and a name you type in (tap the name).
- **Clocks**: up to four at once. Clocks of 4, 6 or 8 slices; plain tracks that
  move a box at a time; and Ironsworn progress tracks with a rank, MARK and a
  progress roll. A track is 1 to 10 boxes of 4 ticks, says what a mark adds, and
  has keys for a single tick; EDIT sets its length. The progress roll is for
  tracks of 10 boxes with at least one full.
- **Prompts**: decks of writing or play prompts from .txt files, dealt one at
  a time, in order or shuffled. See below.
- **Turns**: initiative order for a fight or a scene. A card says whose turn it
  is and who comes next; Next turn passes it on and counts the rounds. Tap a
  name to set their initiative or roll a d20 for it, rename them, or put them
  out of the fight.
- **Map Crawl**: a 7x8 map you light square by square as you explore it, as a
  dungeon or as wilds.

The rules and tables are CrossDeck's, word for word: the tests in `tests/`
build CrossDeck's own C++ and check that the Oracle, Turns, Map Crawl and
Prompts give exactly the same results.

### Prompts decks

A deck is a plain .txt file in a folder called `prompts` in KOReader's home
folder (where your books are; on a Kobo that is the reader's main storage).
The first time you open Prompts it makes the folder and puts an example deck
in it. **Folder** on the Prompts list picks another folder.

```
# A line starting with # is a note to yourself, never shown.
## A heading starts a section; its name shows over its prompts.
Every other line is one prompt. Blank lines are skipped, and a leading
"- ", "* " or "12. " is dropped, so a list copied from elsewhere works.
```

## Your own roll tables

Put plain .txt files in a folder called `tables` in KOReader's home folder
(where your books are; the list of oracles says exactly where), open the
Oracle, tap the key in its corner and choose **My tables**. The files are the
same as CrossDeck's, so they work on both. One file can hold as many tables as
you like:

```text
# A line starting with # is a note, and never shows.

## Weather
01-40 Clear and still
41-80 A thin, steady rain
81-95 Fog. You hear the river before you see it.
96-00 Roll twice, and both are true

## Who is on the road?
A tinker with a squeaking cart
Two sisters who are not speaking
A soldier walking home without boots
```

- `##` starts a table and names it. Lines before the first one make a table
  named after the file.
- **With numbers in front**, a line covers that number or range, and the die is
  the highest number in the table. `6 Rain`, `6. Rain` and `01-05 Rain` all
  work, and 00 is 100.
- **Without numbers**, every line is as likely as the next.
- A table numbered 11 to 66 in sixes (11-16, 21-26 and so on) is a **d66**: two
  six-sided dice, read one after the other.
- When the words themselves start with a number, put `- ` in front:
  `- 3 wolves`.

Every roll is on its own, so a result can come up again. It shows the number
rolled as well as the result, and goes in the Oracle's log with the rest. If a
file has gaps, overlaps or a line it can't use, the Oracle lists what and where,
and everything else still rolls. An empty `tables` folder gets an example file
to start from.

There is room for 120 tables in 32 files, 64 KB each. Save them as UTF-8 text;
Greek, Cyrillic and other letters show as they are.

## Install

1. Open the [latest release](https://github.com/dreamwa11/crossdeck-koreader/releases/latest)
   and download the zip under **Assets** (`crossdeck-koreader-v0.1.0.zip` or
   newer). Unzip it: you get one folder, `crossdeck.koplugin`.
2. Connect the reader to your computer and copy that folder into KOReader's
   `plugins` folder:
   - Kobo: `.adds/koreader/plugins/` (`.adds` is hidden; show hidden files to
     see it)
   - Kindle: `koreader/plugins/`
   - PocketBook: `applications/koreader/plugins/`
   - Android: `koreader/plugins/` on the device's storage
3. Eject the reader and restart KOReader.

To update, do the same with the newer release, replacing the old
`crossdeck.koplugin` folder. What you have rolled and drawn is kept elsewhere
(see below), so it survives the update.

You can also take the newest, unreleased version from this page: Code >
Download ZIP, unzip it, and copy the `crossdeck.koplugin` folder from inside.

Then open the top menu, go to the Tools tab (the crossed tools), and pick
**CrossDeck** at the end of it (on its second page). That opens the CrossDeck
menu: nine tiles, one per tool, each showing where you are (cards left, the
last roll, the nearest clock and so on). Tap a tile to open the tool; the back
key in the bottom corner takes you back to the menu, and from the menu back to
your book.

Inside a tool, tap its name at the top (the one with the small triangle) for a
**Go to** list: the CrossDeck menu or any other tool, without going back first.

Each tool, and the menu itself, can also be put on a gesture: Settings (the
cog) > Taps and gestures > Gesture manager, pick a gesture (a corner tap, say),
then General, where "CrossDeck: menu", "CrossDeck: Dice", "CrossDeck: Oracle"
and the rest are listed. A tool opened from a gesture goes straight back to
your book when you close it.

What you roll is kept in `settings/crossdeck.lua` in KOReader's folder, so it
is still there next time.

**Readers with buttons** (PocketBook Basic Lux, older Kindles and others): a
ring shows which key is chosen. The D-pad moves it, OK presses that key, and
the page buttons turn pages where a tool has them (the oracle's log, your
tables, prompts) and pass the turn in Turns. Menu closes a tool (back to the
CrossDeck menu if you came from there), and so does Back where there is one; on
readers with only a few buttons, Left also closes it once there is nothing
further left. On a touch screen the ring stays hidden until an arrow key is
pressed.

## Credits

Ironsworn's oracle tables by Shawn Tomkin (CC BY 4.0); the One Page Solo Engine
by Karl Hendricks (CC BY-SA 4.0); Recluse by Graven Utterance (CC BY 4.0);
Mythic Game Master Emulator Second Edition by Tana Pigeon, Word Mill Games
([www.wordmillgames.com](https://www.wordmillgames.com), CC BY-NC 4.0); the
tarot by Pamela Colman Smith (public domain); suits and the joker from
game-icons.net (CC BY 3.0); Map Crawl's marks and the menu's icons from Lucide (ISC). Full credits in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md), and in the plugin
under ABOUT on the CrossDeck menu. The code is MIT.

### Mythic is not MIT

The text and numbers of *Mythic Game Master Emulator Second Edition* by Tana
Pigeon, Word Mill Games ([www.wordmillgames.com](https://www.wordmillgames.com)),
are used under [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/).
They are in a folder of their own, `crossdeck.koplugin/mythic/`, with its
license note beside them.

**That folder is not covered by this plugin's MIT license, and may not be sold.**
The plugin and its release zip contain it, so those may not be sold either, or
put on a device for sale. To build something you can sell, take Mythic out first.

This plugin is unofficial, and is not made or endorsed by Word Mill Games. None
of the book's art, layout or design is used. If you like it, get the book: it
explains how to play with all of this, and has a good deal more in it.

## Working on it

- `tools/emu.sh start [W H]` runs KOReader's Linux AppImage (unpacked; set
  `KOREADER` to its `usr/lib/koreader`) in a virtual screen with the plugin
  installed; `tools/xdo.py` taps and takes screenshots; `tools/shots.sh`
  photographs each tool at six screen sizes from a busy saved state.
- `tests/check_oracle.sh`, `tests/check_story.sh`, `tests/check_tables.sh`,
  `tests/check_mythic.sh`, `tests/check_dicelog.sh` and
  `tests/check_tracks.sh`, each with
  `/path/to/crossdeck`, compare the Oracle, Turns, Map Crawl, Prompts, My tables,
  Mythic, the dice log and Clocks with CrossDeck's C++; `luajit` with the `_test.lua`
  files in `tests/` checks the rest.
- `tools/gen_oracle_tables.py` copies CrossDeck's `OracleTables.h` into
  `oracle_tables.lua`, `tools/gen_mythic.py` makes `mythic/` from its
  `mythic.txt`, and `tools/gen_art.py` makes the card art from
  CrossDeck's; run them again when CrossDeck's change.
