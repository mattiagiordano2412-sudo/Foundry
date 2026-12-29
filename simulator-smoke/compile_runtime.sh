#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Public GPL compatibility code only. No game executable, data or generated game code.
git clone --depth 1 --filter=blob:none --no-checkout https://github.com/suzuya-akari/Ultimate-Spider-Man.git upstream
cd upstream
git fetch --depth 1 origin 6a400c34d961136130b5cdc5237336f87fc0f2f5
git checkout FETCH_HEAD -- src/android src/recomp LICENSE vendor/ffmpeg
cd ..
python3 port-runtime/integration/adapt.py
cat >> upstream/vendor/ffmpeg/config.h <<'APPLE'
#ifdef __APPLE__
#undef HAVE_MALLOC_H
#define HAVE_MALLOC_H 0
#undef HAVE_MEMALIGN
#define HAVE_MEMALIGN 0
#undef HAVE_POSIX_MEMALIGN
#define HAVE_POSIX_MEMALIGN 1
#endif
APPLE

python3 port-runtime/adapt_rt_header.py upstream/src/recomp/rt.h port-runtime/rt.h
mkdir -p simulator-smoke/out
cc -std=c11 -Wall -Wextra -Werror perf/frame_metrics.c perf/tests/frame_metrics_test.c -o simulator-smoke/out/frame-metrics-test
simulator-smoke/out/frame-metrics-test
cc -std=c11 -Wall -Wextra -Werror port-input/tests/menu_geometry.c -lm -o simulator-smoke/out/menu-geometry-test
simulator-smoke/out/menu-geometry-test
cc -std=c11 -Wall -Wextra -Werror port-input/tests/menu_touch.c port-input/pad.c -pthread -lm -o simulator-smoke/out/menu-touch-test
simulator-smoke/out/menu-touch-test
cc -std=c11 -Wall -Wextra -Werror port-input/tests/tutorial_prompts.c -o simulator-smoke/out/tutorial-prompts-test
simulator-smoke/out/tutorial-prompts-test
xcrun --sdk macosx clang -fobjc-arc -Wno-deprecated-declarations -I port-runtime/video port-runtime/video/native_movie.m simulator-smoke/native_movie_test.m -framework Foundation -framework AVFoundation -framework CoreMedia -framework CoreVideo -framework AudioToolbox -o simulator-smoke/out/native-movie-test
simulator-smoke/out/native-movie-test "$PWD/simulator-smoke/fixtures/synthetic-hevc-alac.mp4" | tee simulator-smoke/out/native-movie-test.log
cat > simulator-smoke/out/abi.c <<'C'
#include <stddef.h>
#include <pthread.h>
#include "rt.h"
_Static_assert(sizeof(Ctx)==9488 && _Alignof(Ctx)==8,"Ctx ABI");
_Static_assert(sizeof(rc_jmprec)==244 && offsetof(rc_jmprec,buf)==52,"jmp record ABI");
_Static_assert(sizeof(jmp_buf)==192 && _Alignof(jmp_buf)==4,"jmp_buf ABI");
_Static_assert(sizeof(pthread_mutex_t)==64 && sizeof(pthread_cond_t)==48,"pthread ABI");
C
compile_target() {
 local name="$1" sdkname="$2" target="$3" sdk out f p failed=0 ok=0
 sdk=$(xcrun --sdk "$sdkname" --show-sdk-path)
 out="simulator-smoke/out/$name"; mkdir -p "$out"; cp simulator-smoke/out/native-movie-test.log "$out/native_movie_test.log"
 local flags=(-target "$target" -isysroot "$sdk" -DUSM_IOS=1 -DRC_RELEASE -DUSM_OPENGL -O1 -g0 -w -fno-strict-aliasing -fwrapv -funsigned-char -I ios-runtime-draft -I port-runtime -I port-runtime/integration -I port-runtime/sync -I port-runtime/audio -I port-runtime/video -I port-runtime/egl/compat -I upstream/src/recomp -I port-input -I perf -I port-runtime/mods -I upstream/vendor/ffmpeg)
 for p in ios-runtime-draft/*.c; do
  f=$(basename "$p" .c)
  if xcrun --sdk "$sdkname" clang "${flags[@]}" -include ios-runtime-draft/android_compat.h -c "$p" -o "$out/$f.o" > "$out/$f.log" 2>&1; then echo "OK $name $f"; ((ok+=1)); else echo "FAIL $name $f"; head -25 "$out/$f.log"; ((failed+=1)); fi
 done
 for p in port-runtime/sync/platform_sync.c port-runtime/audio/pcm_ring.c port-input/pad.c perf/frame_metrics.c port-runtime/mods/mod_preset.c upstream/src/recomp/fpu_port.c simulator-smoke/out/abi.c; do
  f=$(basename "$p" .c)
  if xcrun --sdk "$sdkname" clang "${flags[@]}" -c "$p" -o "$out/$f.o" > "$out/$f.log" 2>&1; then echo "OK $name $f"; ((ok+=1)); else echo "FAIL $name $f"; head -25 "$out/$f.log"; ((failed+=1)); fi
 done
 for p in port-runtime/egl/ios_egl.m port-runtime/ios/USMGLSurface.m port-runtime/audio/USMAudio.m port-runtime/video/native_movie.m port-input/USMTouchView.m port-app/USMApp.m; do
  f=$(basename "$p" .m)
  if xcrun --sdk "$sdkname" clang "${flags[@]}" -fobjc-arc -Wno-deprecated-declarations -I port-runtime/ios -c "$p" -o "$out/$f.o" > "$out/$f.log" 2>&1; then echo "OK $name $f"; ((ok+=1)); else echo "FAIL $name $f"; head -25 "$out/$f.log"; ((failed+=1)); fi
 done
 # Compile only the vendored generic Bink decoder and required FFmpeg C support sources.
 local ff="$PWD/upstream/vendor/ffmpeg" ffout="$out/ffmpeg"
 mkdir -p "$ffout"
 local ffok=0 fffail=0
 while IFS= read -r p || [[ -n "$p" ]]; do
  [[ -z "$p" ]] && continue
  f="ff_${p//\//_}"; f="${f%.c}"
  if xcrun --sdk "$sdkname" clang -target "$target" -isysroot "$sdk" -I "$ff" -DHAVE_AV_CONFIG_H -D_ISOC11_SOURCE -D_FILE_OFFSET_BITS=64 -D_LARGEFILE_SOURCE -O2 -std=gnu17 -w -fno-strict-aliasing -fno-math-errno -c "$ff/$p" -o "$ffout/$f.o" > "$ffout/$f.log" 2>&1; then ((ffok+=1)); else echo "FAIL $name $f"; head -20 "$ffout/$f.log"; ((fffail+=1)); fi
 done < "$ff/sources.txt"
 printf '{"target":"%s","ffmpeg_compiled":%d,"ffmpeg_failed":%d}\n' "$target" "$ffok" "$fffail" > "$out/ffmpeg_compile.json"
 if [[ $fffail -eq 0 ]]; then
   xcrun libtool -static -o "$out/libffbink.a" "$ffout"/*.o || return 1
   cp "$ff/COPYING.LGPLv2.1" "$out/FFMPEG-LICENSE.txt"
 else
   failed=$((failed+fffail))
 fi
 printf '{"target":"%s","compile_success":%d,"failed":%d,"scope":"Public runtime only; no linkage or game execution"}\n' "$target" "$ok" "$failed" > "$out/runtime_compile.json"
 if [[ $failed -eq 0 ]]; then
   xcrun libtool -static -o "$out/libusm_public_runtime.a" "$out"/*.o || return 1
   xcrun nm -u "$out/libusm_public_runtime.a" "$out/libffbink.a" > "$out/undefined_symbols.txt" || return 1
   xcrun otool -l "$out/libusm_public_runtime.a" "$out/libffbink.a" > "$out/object_platforms.txt" || return 1
   cp upstream/LICENSE "$out/LICENSE" || return 1
   python3 simulator-smoke/sdk_symbols.py "$sdk" "$out/apple_api_symbols.json" || return 1
 fi
 [[ $failed -eq 0 ]]
}
result=0
compile_target runtime iphonesimulator "arm64-apple-ios18.0-simulator" || result=1
compile_target device iphoneos "arm64-apple-ios18.0" || result=1
exit "$result"
