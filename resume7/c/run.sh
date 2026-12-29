#!/bin/sh
set -eu
cd "$(dirname "$0")"
build=$(mktemp -d);trap 'rm -rf "$build"' EXIT
for hmac in p114_hmac_original.c p114_hmac_small.c;do
 for n in test test_ram;do
  cc -std=c11 -O2 -Wall -Wextra -Werror "$n.c" dex7_resume.c dex7_ram_pair.c "$hmac" p114_keywipe.c -o "$build/$n"
  "$build/$n" > "$build/$n.$hmac.log"
  tail -1 "$build/$n.$hmac.log"
 done
done
cmp "$build/test.p114_hmac_original.c.log" "$build/test.p114_hmac_small.c.log"
cmp "$build/test_ram.p114_hmac_original.c.log" "$build/test_ram.p114_hmac_small.c.log"
printf 'PASS original + small-stack HMAC V7 vectors identical\n'
