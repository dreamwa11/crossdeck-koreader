#!/bin/sh
# Checks the dice log against CrossDeck's own DiceLog.cpp, built with g++: the
# same rolls give the same log, totals and save, and damaged saves read alike.
# Usage: tests/check_dicelog.sh /path/to/crossdeck
set -e
CROSSDECK=${1:?path to a crossdeck checkout}
LUAJIT=${LUAJIT:-luajit}
S="$CROSSDECK/src/apps_local/tabletop"
cd "$(dirname "$0")/.."
WORK=$(mktemp -d)
cat > "$WORK/dicelog.cpp" <<'CPP'
#include <cstdio>
#include <cstdlib>
#include <string>
#include "DiceLog.h"
namespace dl = dicelog;
namespace tt = tabletop;
static long long x = 12345;
static int rnd(int n) { x = x * 16807 % 2147483647; return (int)(x % n); }
static char save[dl::kBytes];
static void show(const dl::Log& log) {
  dl::serialize(log, save, sizeof save);
  fputs(save, stdout);
  for (int i = 0; i < log.len; ++i) {
    const tt::Dice d = dl::dice(log.roll[i]);
    char t[128];
    tt::grouped(d, t, sizeof t);
    printf("%d|%s\n", tt::total(d), t);
  }
}
int main(int, char** v) {
  for (int run = atoi(v[1]); run > 0; --run) {
    static dl::Log log;
    log = dl::Log{};
    for (int k = rnd(70); k > 0; --k) {
      tt::Dice d;
      d.rolled = rnd(9) > 0;
      d.count = rnd(13);
      for (int i = 0; i < d.count; ++i) {
        d.pick[i] = (uint8_t)rnd(7);
        d.value[i] = (uint8_t)(1 + rnd(tt::sidesOf((tt::Die)d.pick[i])));
      }
      dl::add(log, d);
      printf("%d\n", dl::onTable(log, d));
    }
    show(log);
    dl::serialize(log, save, sizeof save);
    std::string text = save;
    for (int k = 1 + rnd(40); k > 0; --k) { const int at = rnd((int)text.size()); text[at] = "0123456789: \n\r\x01\xff"[rnd(16)]; }
    dl::parse(text.c_str(), log);
    show(log);
  }
}
CPP
g++ -std=c++20 -O1 -w -I"$S" "$WORK/dicelog.cpp" "$S/DiceLog.cpp" "$S/TabletopCore.cpp" "$S/TabletopOracle.cpp" \
    "$S/TabletopEngines.cpp" -o "$WORK/dicelog"
"$WORK/dicelog" 3000 > "$WORK/c.txt"
"$LUAJIT" tests/dicelog_dump.lua 3000 > "$WORK/lua.txt"
cmp "$WORK/c.txt" "$WORK/lua.txt" || { echo "dice log: differs, see $WORK"; exit 1; }
echo "dice log: 3000 logs, $(wc -l < "$WORK/c.txt") lines, all the same as CrossDeck's"
rm -r "$WORK"
