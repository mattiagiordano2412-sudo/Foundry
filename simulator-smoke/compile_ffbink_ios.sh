#!/usr/bin/env bash
# Independent public-only Bink codec archive; no game data or input binaries.
# Usage: bash compile_ffbink_ios.sh /path/to/pinned/upstream/vendor/ffmpeg /path/to/new/output
set -euo pipefail
[[ $# == 2 ]] || { echo "usage: $0 PINNED_FFMPEG_DIR OUTPUT_DIR" >&2; exit 2; }
source_dir=$(cd "$1" && pwd)
mkdir -p "$2"; out=$(cd "$2" && pwd)
[[ ! -e "$out/ffmpeg-build-source" && ! -e "$out/libffbink_ios.a" ]] || { echo 'Choose a clean output directory' >&2; exit 2; }
sdk=$(xcrun --sdk iphoneos --show-sdk-path)
cp -R "$source_dir" "$out/ffmpeg-build-source"
ff="$out/ffmpeg-build-source"
# Same Darwin overrides already used by the R11 source-only build.
cat >> "$ff/config.h" <<'APPLE'
#ifdef __APPLE__
#undef HAVE_MALLOC_H
#define HAVE_MALLOC_H 0
#undef HAVE_MEMALIGN
#define HAVE_MEMALIGN 0
#undef HAVE_POSIX_MEMALIGN
#define HAVE_POSIX_MEMALIGN 1
#endif
APPLE
mkdir "$out/objects"
objects=()
while IFS= read -r item || [[ -n "$item" ]]; do
 [[ -z "$item" ]] && continue
 [[ "$item" =~ ^libav(util|codec)/[A-Za-z0-9_/-]+\.c$ && "$item" != *..* ]] || { echo "Unexpected public source path $item" >&2; exit 2; }
 obj="$out/objects/${item//\//_}"; obj="${obj%.c}.o"
 xcrun --sdk iphoneos clang -target arm64-apple-ios18.0 -isysroot "$sdk" -O2 -std=gnu17 -w -fno-strict-aliasing -fno-math-errno -Wno-error=implicit-function-declaration -Wno-error=int-conversion -Wno-error=incompatible-pointer-types -DHAVE_AV_CONFIG_H -D_ISOC11_SOURCE -D_FILE_OFFSET_BITS=64 -D_LARGEFILE_SOURCE -I "$ff" -c "$ff/$item" -o "$obj"
 objects+=("$obj")
done < "$ff/sources.txt"
[[ ${#objects[@]} == 143 ]] || { echo "Unexpected pinned source count ${#objects[@]}" >&2; exit 2; }
xcrun libtool -static -o "$out/libffbink_ios.a" "${objects[@]}"
xcrun nm -gU "$out/libffbink_ios.a" > "$out/ffbink_symbols.txt"
for sym in av_channel_layout_default av_frame_alloc av_frame_free av_mallocz av_packet_alloc av_packet_free avcodec_alloc_context3 avcodec_find_decoder avcodec_free_context avcodec_open2 avcodec_receive_frame avcodec_send_packet; do
 grep -Eq "[[:space:]]_${sym}$" "$out/ffbink_symbols.txt" || { echo "Missing required Bink API $sym" >&2; exit 1; }
done
xcrun otool -l "$out/libffbink_ios.a" > "$out/ffbink_platform.txt"
cp "$ff/COPYING.LGPLv2.1" "$out/FFMPEG-LICENSE.txt"
echo "Apple iOS Bink decoder static archive, 143 objects; all 12 required APIs defined (not a game runtime test)."
