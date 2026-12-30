#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d);trap 'rm -rf "$tmp"' EXIT
cc -std=c11 -O2 -Wall -Wextra -Werror -pedantic test_three_ui_state.c -o "$tmp/state"
"$tmp/state"
if command -v xcrun >/dev/null 2>&1 && sdk=$(xcrun --sdk iphoneos --show-sdk-path 2>/dev/null); then
  xcrun --sdk iphoneos clang -target arm64-apple-ios18.0 -isysroot "$sdk" -fobjc-arc -Wall -Wextra -Werror -c USMThreeLobby.m -o "$tmp/lobby.o"
  echo 'Native UIKit experimental lobby/HUD compiled with actual iPhone SDK; not a runtime integration.'
else
  echo 'Apple SDK unavailable; UIKit compile not run.'
fi
