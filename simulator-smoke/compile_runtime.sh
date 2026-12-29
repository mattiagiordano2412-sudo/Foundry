#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Public GPL compatibility code only. No game executable, data or generated game code.
git clone --depth 1 --filter=blob:none --no-checkout https://github.com/suzuya-akari/Ultimate-Spider-Man.git upstream
cd upstream
git fetch --depth 1 origin 6a400c34d961136130b5cdc5237336f87fc0f2f5
git checkout FETCH_HEAD -- src/android src/recomp LICENSE
cd ..
python3 port-runtime/integration/adapt.py
python3 port-runtime/adapt_rt_header.py upstream/src/recomp/rt.h port-runtime/rt.h
mkdir -p simulator-smoke/out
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
 out="simulator-smoke/out/$name"; mkdir -p "$out"
 local flags=(-target "$target" -isysroot "$sdk" -DUSM_IOS=1 -DRC_RELEASE -DUSM_OPENGL -O1 -g0 -w -fno-strict-aliasing -fwrapv -funsigned-char -I ios-runtime-draft -I port-runtime -I port-runtime/integration -I port-runtime/sync -I port-runtime/audio -I port-runtime/egl/compat -I upstream/src/recomp -I port-input -I perf)
 for p in ios-runtime-draft/*.c; do
  f=$(basename "$p" .c)
  [[ "$f" == bink ]] && continue
  if xcrun --sdk "$sdkname" clang "${flags[@]}" -include ios-runtime-draft/android_compat.h -c "$p" -o "$out/$f.o" > "$out/$f.log" 2>&1; then echo "OK $name $f"; ((ok+=1)); else echo "FAIL $name $f"; head -25 "$out/$f.log"; ((failed+=1)); fi
 done
 for p in port-runtime/sync/platform_sync.c port-runtime/audio/pcm_ring.c port-input/pad.c perf/frame_metrics.c simulator-smoke/out/abi.c; do
  f=$(basename "$p" .c)
  if xcrun --sdk "$sdkname" clang "${flags[@]}" -c "$p" -o "$out/$f.o" > "$out/$f.log" 2>&1; then echo "OK $name $f"; ((ok+=1)); else echo "FAIL $name $f"; head -25 "$out/$f.log"; ((failed+=1)); fi
 done
 for p in port-runtime/egl/ios_egl.m port-runtime/ios/USMGLSurface.m port-runtime/audio/USMAudio.m port-input/USMTouchView.m; do
  f=$(basename "$p" .m)
  if xcrun --sdk "$sdkname" clang "${flags[@]}" -fobjc-arc -Wno-deprecated-declarations -I port-runtime/ios -c "$p" -o "$out/$f.o" > "$out/$f.log" 2>&1; then echo "OK $name $f"; ((ok+=1)); else echo "FAIL $name $f"; head -25 "$out/$f.log"; ((failed+=1)); fi
 done
 printf '{"target":"%s","compile_success":%d,"failed":%d,"scope":"Public runtime only; no linkage or game execution"}\n' "$target" "$ok" "$failed" > "$out/runtime_compile.json"
 if [[ $failed -eq 0 ]]; then
   xcrun libtool -static -o "$out/libusm_public_runtime.a" "$out"/*.o || return 1
   xcrun nm -u "$out/libusm_public_runtime.a" > "$out/undefined_symbols.txt" || return 1
   xcrun otool -l "$out/libusm_public_runtime.a" > "$out/object_platforms.txt" || return 1
   cp upstream/LICENSE "$out/LICENSE" || return 1
 fi
 [[ $failed -eq 0 ]]
}
result=0
compile_target runtime iphonesimulator "arm64-apple-ios18.0-simulator" || result=1
compile_target device iphoneos "arm64-apple-ios18.0" || result=1
exit "$result"
