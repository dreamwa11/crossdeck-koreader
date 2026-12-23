# CrossDeck for KOReader

A KOReader plugin with the tabletop tools of CrossDeck
(github.com/dreamwa11/crossdeck). The owner is not a programmer and has no
e-reader: explain in plain words, and show screenshots.

## Always

- Ask before every push, and end the question with the exact line to answer
  with, e.g. "Push the Turns commit to main on dreamwa11/crossdeck-koreader."
- No Claude attribution in commits.
- The crossdeck repository is only read here. Never change it.
- Saves from older versions must keep working (`crossdeck/store.lua`).
- Keep the credits and licences right: `THIRD-PARTY-NOTICES.md`,
  `crossdeck/credits.lua`, README. Add no game's tables without permission.
- Mythic GME 2e is in by permission, CC BY-NC 4.0, as long as the plugin stays
  free. Its text stays in `crossdeck.koplugin/mythic/` with its LICENSE.md,
  credited and called unofficial, and comes only from `tools/gen_mythic.py`;
  never type or change it by hand. None of the book's art, layout or design.

## "Sync with CrossDeck"

When the owner says "sync with CrossDeck":

1. **Pull both repositories.** CrossDeck needs its history back to the commit
   recorded in [SYNC.md](SYNC.md); if the clone is shallow,
   `git fetch --unshallow`.
2. **Read what changed** since that commit in the files SYNC.md lists:

   ```sh
   git log --oneline RECORDED..origin/main
   git diff --stat RECORDED origin/main
   git diff RECORDED origin/main -- src/apps_local/tabletop src/apps_local/story \
     lib/I18n/translations/english.yaml README.md examples \
     ':!src/apps_local/tabletop/art' ':!*Art.h' ':!*Rws.h' ':!*Icon*.h'
   ```

   The files left out are pictures packed as numbers, too long to read; look at
   their commits instead. Look through the whole `--stat` too: a new tool or a
   moved file will not be in SYNC.md's table yet.
3. **Port it**, with CrossDeck's rules and wording. Keep what SYNC.md lists as
   different on purpose. Skip what only concerns the firmware, the web version
   (`web/`) or the Dessen version (`dessen/`), and note each one skipped.
4. **Run the tests** (below), adding to them for what is new.
5. **Show screenshots** of every screen that changed, at 600x800, 1072x1448 and
   1448x1072, and look at each one first. Try the new keys by tapping, and
   once with buttons only.
6. **Update SYNC.md**: the commit, the versions, the table if files were added
   or moved, and a line in the log. Update the README and, for a release, the
   version in `_meta.lua`.
7. **Commit here, then ask before pushing.** Say what was ported, and list what
   was skipped and why.

If nothing that concerns the plugin changed, say so, list what was skipped, and
only move the commit in SYNC.md.

## Tests

`luajit` is in KOReader's own folder; put it on the PATH.

```sh
luajit tests/dice_test.lua
luajit tests/tools_test.lua
luajit tests/mythic_test.lua
luajit tests/dicelog_test.lua
luajit tests/tracks_test.lua
tests/check_oracle.sh /path/to/crossdeck
tests/check_story.sh /path/to/crossdeck
tests/check_tables.sh /path/to/crossdeck
tests/check_mythic.sh /path/to/crossdeck
tests/check_dicelog.sh /path/to/crossdeck
tests/check_tracks.sh /path/to/crossdeck
```

The `check_*` scripts build CrossDeck's C++ with g++ and compare it with the
Lua. Each prints one line for each thing checked, ending in "the same as
CrossDeck's".

## Screenshots

KOReader's Linux AppImage (a release of github.com/koreader/koreader that has
an `x86_64.AppImage` file; 2026.07.1 does) unpacked with `--appimage-extract`,
in a virtual screen. Needs Xvfb, ImageMagick and python-xlib. Set `KOREADER` to
its `usr/lib/koreader`.

- `tools/shots.sh OUT turns clocks` photographs tools from a busy state;
  `SIZES="600x800 1072x1448"` picks the screens, and `SEED=mine,clocks4` the
  state (the words are listed in `tests/seed_state.lua`).
- `CROSSDECK_OPEN=turns tools/emu.sh start 600 800`, then `tools/xdo.py tap X Y
  wait 1 shot a.png`, then `tools/emu.sh stop`. Stop one before starting the
  next, or the pictures are of both.
- `DISABLE_TOUCH=1 CROSSDECK_FEWKEYS=1` acts as a reader with buttons only.

## Releases

The owner makes the release and attaches the zip. The zip is one folder,
`crossdeck.koplugin`, taken with `git archive` from the pushed commit, with
`LICENSE` and `THIRD-PARTY-NOTICES.md` inside it, named
`crossdeck-koreader-vX.Y.Z.zip`. Check afterwards that the attached file is the
same and that the tag is on the right commit.
