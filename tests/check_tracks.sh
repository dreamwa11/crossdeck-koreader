#!/bin/sh
# Checks clocks and tracks against CrossDeck's own TabletopCore.cpp, built with
# g++: the same random moves give the same trackers, names, words and rolls.
# Usage: tests/check_tracks.sh /path/to/crossdeck
set -e
CROSSDECK=${1:?path to a crossdeck checkout}
LUAJIT=${LUAJIT:-luajit}
S="$CROSSDECK/src/apps_local/tabletop"
cd "$(dirname "$0")/.."
WORK=$(mktemp -d)
# The words on the screen are CrossDeck's own statusLine and noteLine, from its source.
{
cat <<'CPP'
#include <cstdio>
#include <cstdlib>
#include "TabletopCore.h"
namespace tt = tabletop;
CPP
sed -n '/^void statusLine(/,/^}/p; /^void noteLine(/,/^}/p' "$S/TabletopScreens.cpp"
cat <<'CPP'
static long long x = 12345;
static int rnd(int n) { x = x * 16807 % 2147483647; return (int)(x % n); }
// A generator whose next two dice are these.
static tt::Rng rigged(int a, int b) {
  tt::Rng r;
  for (uint32_t s = 1;; ++s) {
    r.seed(s);
    tt::Rng t = r;
    if (t.below(10) == a && t.below(10) == b) return r;
  }
}
int main(int, char** v) {
  for (int run = atoi(v[1]); run > 0; --run) {
    tt::Trackers t;
    for (int s = 0; s < 60; ++s) {
      const int move = rnd(10), i = rnd(4), by = rnd(4);
      const bool there = i < t.n;
      if (move == 0) {
        if (by == 0) tt::addTracker(t, tt::TrackKind::Clock);
        else tt::addTracker(t, tt::TrackKind::Track, (tt::Rank)rnd(6));
      } else if (move == 1) {
        if (there && by == 0) tt::removeTracker(t, i);
      } else if (move <= 3) {
        tt::tickTracker(t, i, by == 0 ? -1 : 1);
      } else if (move == 4) {
        constexpr int kBy[4] = {-4, 4, -1, 1};
        tt::adjustTrack(t, i, kBy[by]);
      } else if (move == 5) {
        tt::cycleSize(t, i);
      } else if (move == 6) {
        tt::cycleName(t, i);
      } else if (move >= 8) {
        tt::stretchTrack(t, i, by < 2 ? 1 : -1);
      } else if (there && tt::canRoll(t.item[i])) {
        const int a = rnd(10), b = rnd(10);
        tt::Rng r = rigged(a, b);
        tt::progressRoll(t, r, i);
      }
      for (int j = 0; j < t.n; ++j) {
        const tt::Tracker& k = t.item[j];
        int n;
        const bool clock = k.kind == tt::TrackKind::Clock;
        char line[48];
        statusLine(k, line, sizeof line);
        printf("%d %d %d %d %s %s", (int)k.kind, k.size, k.filled, (int)k.result,
               (clock ? tt::clockNames(n) : tt::trackNames(n))[k.name], line);
        noteLine(k, line, sizeof line);
        if (!clock) printf(" %d%s%s %s", k.length, tt::hasRoll(k) ? " roll" : "", tt::canStretch(k) ? " key" : "", line);
        printf("|");
      }
      printf("\n");
    }
  }
}
CPP
} > "$WORK/tracks.cpp"
g++ -std=c++20 -O1 -w -I"$S" "$WORK/tracks.cpp" "$S/TabletopCore.cpp" "$S/TabletopOracle.cpp" \
    "$S/TabletopEngines.cpp" -o "$WORK/tracks"
"$WORK/tracks" 3000 > "$WORK/c.txt"
"$LUAJIT" tests/tracks_dump.lua 3000 > "$WORK/lua.txt"
cmp "$WORK/c.txt" "$WORK/lua.txt" || { echo "tracks: differs, see $WORK"; exit 1; }
echo "tracks: $(wc -l < "$WORK/c.txt") moves, all the same as CrossDeck's"
rm -r "$WORK"
