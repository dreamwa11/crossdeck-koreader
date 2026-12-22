#!/bin/sh
# Checks My tables against CrossDeck's own C++: builds CrossDeck's MyTables.cpp
# with g++, reads about 6000 files with both (the example, every form and
# mistake CrossDeck's tests go through, and random bytes), and compares the
# tables, what is said about mistakes, and the words of every roll.
# Usage: tests/check_tables.sh /path/to/crossdeck
set -e
CROSSDECK=${1:?path to a crossdeck checkout}
LUAJIT=${LUAJIT:-luajit}
S="$CROSSDECK/src/apps_local/tabletop"
cd "$(dirname "$0")/.."
WORK=$(mktemp -d)
mkdir "$WORK/files"
"$LUAJIT" -e 'package.path="crossdeck.koplugin/?.lua;"..package.path io.write(require("crossdeck/mytables").EXAMPLE)' \
    | cmp - "$CROSSDECK/examples/tables/Example tables.txt"
cat > "$WORK/tables.cpp" <<'CPP'
#include <cstdio>
#include <cstring>
#include <iostream>
#include <string>
#include "MyTables.h"
using namespace mytables;
static std::string text;
static int readText(void*, uint32_t at, char* out, int size) {
  if (at >= text.size()) return 0;
  size_t n = std::min((size_t)size, text.size() - at);
  memcpy(out, text.data() + at, n);
  return (int)n;
}
int main() {
  static Library lib; static Reader reader; std::string path; Source src{nullptr, readText};
  while (std::getline(std::cin, path)) {
    text.clear();
    FILE* f = fopen(path.c_str(), "rb"); char b[4096]; size_t n;
    while ((n = fread(b, 1, sizeof b, f)) > 0) text.append(b, n);
    fclose(f);
    clear(lib);
    reader.scan(src, path.substr(path.rfind('/') + 1).c_str(), lib);
    printf("== %d %d %d\n", lib.files, lib.tables, lib.problems);
    char x[256], y[256], z[256], w[512];
    for (int i = 0; i < lib.problems && i < kMaxProblems; ++i) {
      where(lib, lib.problem[i], x, sizeof x); explain(lib.problem[i], y, sizeof y); printf("%s|%s\n", x, y);
    }
    for (int i = 0; i < lib.tables; ++i) {
      const TableInfo& t = lib.table[i]; dieName(t, x, sizeof x);
      printf("%s|%s|%d\n", t.name, x, (int)t.style);
      for (int v = 1; v <= t.sides && v <= 120; ++v) {
        static Roll r; reader.look(src, t, v, r);
        title(r, x, sizeof x); body(r, y, sizeof y); meta(r, z, sizeof z); brief(r, w, sizeof w);
        printf("%s|%s|%s|%s|%s\n", r.text, x, y, z, w);
      }
    }
  }
}
CPP
g++ -std=c++20 -O1 -w -I"$S" "$WORK/tables.cpp" "$S/MyTables.cpp" -o "$WORK/tables"
"$LUAJIT" tests/tables_dump.lua make "$WORK/files"
find "$WORK/files" -name '*.txt' | sort > "$WORK/list"
"$WORK/tables" < "$WORK/list" > "$WORK/c.txt"
"$LUAJIT" tests/tables_dump.lua read < "$WORK/list" > "$WORK/lua.txt"
cmp "$WORK/c.txt" "$WORK/lua.txt" || { echo "my tables: differs, see $WORK"; exit 1; }
echo "my tables: $(wc -l < "$WORK/list") files, $(wc -l < "$WORK/c.txt") lines, all the same as CrossDeck's"
rm -r "$WORK"
