#!/usr/bin/env bash
# Source-only experimental 3-player bridge. No original executable or assets.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/simulator-smoke/out/coop4"
mkdir -p "$out"
sdk=$(xcrun --sdk iphoneos --show-sdk-path)
net="$PWD/simulator-smoke/online-prep/native-wire"
coop="$PWD/experiments/coop4"
ui="$PWD/experiments/three_ui"
flags=(-target arm64-apple-ios18.0 -isysroot "$sdk" -O1 -Wall -Wextra -Werror -Wno-deprecated-declarations -I"$net" -I"$coop")
objects=()
for file in uso4_wire uso4_rig shared_objective coop_session coop_render_bridge; do
  xcrun --sdk iphoneos clang "${flags[@]}" -std=c11 -c "$coop/$file.c" -o "$out/$file.o"
  objects+=("$out/$file.o")
done
xcrun --sdk iphoneos clang "${flags[@]}" -fobjc-arc -c "$ui/USMThreeLobby.m" -o "$out/USMThreeLobby.o"
objects+=("$out/USMThreeLobby.o")
# Do not duplicate the original USO2/palette/pose symbols provided by the
# project's existing libduo_transport.a. This is not a standalone executable.
xcrun libtool -static -o "$out/libusm_coop4_experimental.a" "${objects[@]}"
xcrun nm -u "$out/libusm_coop4_experimental.a" > "$out/undefined_symbols.txt"
xcrun otool -l "$out/libusm_coop4_experimental.a" > "$out/object_platforms.txt"
echo "USM experimental host-authority, full-rig session and UIKit source compiled for iPhone; not enabled, linked game or physical-device proof."
