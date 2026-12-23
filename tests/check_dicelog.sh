#!/bin/sh
# Checks the dice log against CrossDeck's own DiceLog.cpp, built with g++: the
# same rolls of every kind of die give the same log, totals, parts and save, and
# damaged saves read alike.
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
    char t[128], u[128], f[256];
    tt::grouped(d, t, sizeof t);
    tt::result(d, true, u, sizeof u);
    tt::formula(d, f, sizeof f);
    printf("%d|%s|%s|%s\n", tt::total(d), t, u, f);
    for (int totals = 0; totals < 2; ++totals)
      for (int k = 0; k < tt::groups(d, totals); ++k) {
        tt::groupValue(d, totals, k, "  ", t, sizeof t);
        tt::groupName(d, totals, k, f, sizeof f);
        printf("%s = %s\n", t, f);
      }
  }
}
int main(int, char** v) {
  static tt::Table table;
  static const int kBy[] = {-100, -10, -1, 1, 10, 100}, kOther[] = {2, 13, 1000};
  for (int i = 0; i < 20000; ++i) { tt::resizeDie(table, kBy[rnd(6)]); printf("%d\n", table.dieSize); }
  for (int run = atoi(v[1]); run > 0; --run) {
    static dl::Log log;
    log = dl::Log{};
    for (int k = rnd(70); k > 0; --k) {
      tt::Dice d;
      d.rolled = rnd(9) > 0;
      d.count = rnd(13);
      for (int i = 0; i < d.count; ++i) {
        const int which = rnd(12);
        d.pick[i] = (uint16_t)(which < 9 ? which : (int)tt::dieOf(kOther[which - 9]));
        d.value[i] = (uint16_t)(1 + rnd(tt::sidesOf((tt::Die)d.pick[i])));
      }
      dl::add(log, d);
      printf("%d\n", dl::onTable(log, d));
    }
    show(log);
    dl::serialize(log, save, sizeof save);
    std::string text = save;
    for (int k = 1 + rnd(40); k > 0; --k) { const int at = rnd((int)text.size()); text[at] = "0123456789: \n\r\x01\xff" "F+-66"[rnd(21)]; }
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
