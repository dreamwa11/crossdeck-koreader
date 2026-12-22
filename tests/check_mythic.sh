#!/bin/sh
# Checks Mythic GME 2e against CrossDeck's own: that mythic/ holds what its
# mythic.txt says, and, building its Mythic.cpp with g++, that the same dice
# give the same rolls, words, lists and saves, damaged saves too.
# Usage: tests/check_mythic.sh /path/to/crossdeck
set -e
CROSSDECK=${1:?path to a crossdeck checkout}
LUAJIT=${LUAJIT:-luajit}
S="$CROSSDECK/src/apps_local/tabletop"
cd "$(dirname "$0")/.."
python3 tools/gen_mythic.py "$CROSSDECK" --check
WORK=$(mktemp -d)
cat > "$WORK/mythic.cpp" <<'CPP'
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include "Mythic.h"
using namespace mythic;
static long long x = 12345;
static int rnd(int n) { x = x * 16807 % 2147483647; return (int)(x % n); }
static int die(void*, int n) { return rnd(n); }
static const char* kNames[6] = {"Mira", "  Old mill \n", "\xC3\x85ke Sj\xC3\xB6" "berg",
                                "\xCE\x9C\xCE\xB1\xCF\x81\xCE\xAF\xCE\xB1", "", "   "};
static char save[kSaveBytes];
static void show(const State& s) {
  serialize(s, save, sizeof save);
  fputs(save, stdout);
  using Say = void (*)(const Reading&, char*, int);
  for (int i = 0; i < s.len; ++i) {
    char t[400];
    const Say say[] = {heading, title, body, focus, who, meaning, meta, brief, detail};
    for (int k = 0; k < 9; ++k) { say[k](s.log[i], t, sizeof t); printf("%s%s", k ? "|" : "", t); }
    puts("");
  }
}
int main(int, char** v) {
  char t[64];
  for (int i = 0; i < kTables; ++i) { tableKey(i, t, sizeof t); puts(t); }
  for (int o = 0; o < 9; ++o) for (int c = 1; c <= 9; ++c) printf("%d\n", chanceOf(o, c));
  const Dice d{nullptr, die};
  for (int run = atoi(v[1]); run > 0; --run) {
    static State s;
    s = State{};
    for (int m = 0; m < 120; ++m) {
      const int a = rnd(14);
      if (a < 2) { const int o = rnd(9); ask(s, d, o); }
      else if (a == 2) scene(s, d);
      else if (a == 3) event(s, d);
      else if (a == 4) { const int k = rnd(kTables); words(s, d, k); }
      else if (a == 5) stepChaos(s, rnd(2) == 1);
      else if (a < 8) {
        const int which = rnd(2), k = rnd(9);
        std::string name;
        if (k < 6) name = kNames[k];
        else { name = std::string(rnd(45), 'w') + "\xC3\xA5\xE2\x82\xAC"; name += std::to_string(rnd(20)); }
        printf("%d\n", (int)add(s, (List)which, name.c_str()));
      } else if (a == 8) { const int w = rnd(2); printf("%d\n", pickLine(s, d, (List)w)); }
      else if (a == 9) { const int w = rnd(2), l = rnd(25); remove(s, (List)w, l); }
      else if (a == 10) { const int w = rnd(2), l = rnd(25); rename(s, (List)w, l, kNames[rnd(6)]); }
      else if (a == 11) again(s, d);
      else if (a == 12) readingLogged(s);
      else if (rnd(30) == 0) clearList(s, (List)rnd(2));
      else rollLogged(s);
    }
    show(s);
    serialize(s, save, sizeof save);
    std::string text = save;
    static State back;
    parse(text.c_str(), back);
    show(back);
    for (int hit = 0; hit < 12; ++hit) {
      const int at = rnd((int)text.size());
      text[at] = rnd(3) == 0 ? (char)(rnd(255) + 1) : "0123456789\n "[rnd(12)];
    }
    parse(text.c_str(), back);
    show(back);
  }
}
CPP
g++ -std=c++17 -O1 -w -I"$S" "$WORK/mythic.cpp" "$S/Mythic.cpp" -o "$WORK/mythic"
"$WORK/mythic" 1500 > "$WORK/c.txt"
"$LUAJIT" tests/mythic_dump.lua 1500 > "$WORK/lua.txt"
cmp "$WORK/c.txt" "$WORK/lua.txt" || { echo "mythic: differs, see $WORK"; exit 1; }
echo "mythic: 1500 sessions of 120 moves, $(wc -l < "$WORK/c.txt") lines, all the same as CrossDeck's"
rm -r "$WORK"
