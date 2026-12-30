#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Public GPL compatibility code only. No game executable, data or generated game code.
# Fetch one pinned source pack in one Git operation: avoid hundreds of slow lazy-blob requests.
git init -q upstream
cd upstream
git remote add origin https://github.com/suzuya-akari/Ultimate-Spider-Man.git
git fetch --depth 1 --no-tags origin 6a400c34d961136130b5cdc5237336f87fc0f2f5
test "$(git rev-parse FETCH_HEAD)" = 6a400c34d961136130b5cdc5237336f87fc0f2f5
git checkout FETCH_HEAD -- src/android src/recomp LICENSE vendor/ffmpeg
cd ..
python3 port-runtime/integration/adapt.py
# Interpreter-only Lua, exact official release checksum; no JIT or OS binding.
mkdir -p simulator-smoke/lua-source
curl -fsSL https://www.lua.org/ftp/lua-5.4.9.tar.gz -o simulator-smoke/lua-source/lua.tar.gz
(cd simulator-smoke/lua-source && printf '%s  %s\n' 2335b6c582a52654f94612bf10d2f4672805d05329aa6568b1d8cd9e5c6fb8e6 lua.tar.gz | shasum -a 256 -c - && tar xf lua.tar.gz)
lua_src="$PWD/simulator-smoke/lua-source/lua-5.4.9/src"
logic_src="$PWD/port-runtime/integration/r10-logic"
lua_core=(lapi lcode lctype ldebug ldo ldump lfunc lgc llex lmem lobject lopcodes lparser lstate lstring ltable ltm lundump lvm lzio lauxlib lmathlib)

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
# R11 device-first SDK compile; separate exact host QA has already run, do not imply this job does gameplay QA.
mkdir -p simulator-smoke/out
test_failed=0
# Prove the disabled math configuration can link without private descriptors
# and rejects mixed aggregates as a whole; legacy-only remains accepted.
xcrun --sdk macosx clang -std=c11 -O1 -DUSM_CORE_MATH_ENABLE=0 -I port-runtime/integration/r9-update simulator-smoke/core-fixtures/math_disabled_link_test.c port-runtime/integration/r9-update/core_aggregate.c port-runtime/integration/r9-update/dispatch_vm.c -o simulator-smoke/out/math-disabled-test
simulator-smoke/out/math-disabled-test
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
# Experimental multiplayer source is emitted independently, never incorporated
# into the ordinary single-player runtime archive. No owner game data.
duo_src=simulator-smoke/online-prep/duo-integration
(
 export USM_DUO_BASE="$PWD/ios-runtime-draft" USM_DUO_APP="$PWD/port-app/USMApp.m"
 cd "$duo_src"
 python3 wire.py && python3 draw.py && python3 apple_customize.py
 python3 integrate_web_hook.py hud.c hud-r9.c && mv hud-r9.c hud.c
 python3 integrate_objective_ui.py .
)
python3 r11-overrides/apply.py pre
python3 r11-overrides/apply.py post
compile_target() {
 local name="$1" sdkname="$2" target="$3" sdk out f p failed=0 ok=0
 sdk=$(xcrun --sdk "$sdkname" --show-sdk-path)
 out="simulator-smoke/out/$name"; mkdir -p "$out"; cp simulator-smoke/out/native-movie-test.log "$out/native_movie_test.log"
 local flags=(-target "$target" -isysroot "$sdk" -DUSM_IOS=1 -DUSM_UPDATE_ENABLED=1 -DUSM_STREAM_LARGE_PACKS=1 -DUSM_LOGIC_MODULES=1 -DUSM_EXPERIMENTAL_SWING_MODULE=1 -DUSM_CORE_LEGACY_ENABLE=1 -DUSM_CORE_SWING_ENABLE=1 -DUSM_CORE_MATH_ENABLE=0 -DRC_RELEASE -DUSM_OPENGL -O1 -g0 -w -fno-strict-aliasing -fwrapv -funsigned-char -I "$logic_src" -I "$lua_src" -I ios-runtime-draft -I port-runtime -I port-runtime/integration -I port-runtime/update-native -I port-runtime/sync -I port-runtime/audio -I port-runtime/video -I port-runtime/egl/compat -I upstream/src/recomp -I port-input -I perf -I port-runtime/mods -I upstream/vendor/ffmpeg)
 for f in "${lua_core[@]}"; do
  xcrun --sdk "$sdkname" clang -target "$target" -isysroot "$sdk" -std=c99 -O2 -I "$lua_src" -c "$lua_src/$f.c" -o "$out/lua_$f.o" || return 1
 done
 for f in logic_vm logic_bridge; do
  xcrun --sdk "$sdkname" clang "${flags[@]}" -c "$logic_src/$f.c" -o "$out/$f.o" || return 1
 done

 for p in ios-runtime-draft/*.c; do
  f=$(basename "$p" .c)
  # Match the bit-exact synthetic PCM mixer contract: do not let the
  # optimizer fuse multiply/add selectively across old/new mixer shapes.
  local mixer_flags=()
  if [[ "$f" == sound ]]; then mixer_flags=(-ffp-contract=off); fi
  if xcrun --sdk "$sdkname" clang "${flags[@]}" "${mixer_flags[@]+${mixer_flags[@]}}" -include ios-runtime-draft/android_compat.h -c "$p" -o "$out/$f.o" > "$out/$f.log" 2>&1; then echo "OK $name $f"; ((ok+=1)); else echo "FAIL $name $f"; head -25 "$out/$f.log"; ((failed+=1)); fi
 done
 # Math contracts are explicitly disabled by the flags above; no private math objects in either archive.
 for p in port-runtime/sync/platform_sync.c port-runtime/audio/pcm_ring.c port-input/pad.c perf/frame_metrics.c port-runtime/mods/mod_preset.c port-runtime/integration/freeroam_session_mode.c port-runtime/integration/session_paths.c port-runtime/integration/mode_vars.c port-runtime/integration/mode_vars_runtime_release.c port-runtime/integration/free_profile_auto.c port-runtime/update-native/usm_update.c port-runtime/update-native/duo_rules.c port-runtime/update-native/objective_store.c port-runtime/update-native/objective_runtime.c port-runtime/update-native/update_store.c port-runtime/update-native/content_overlay.c port-runtime/update-native/external_catalog.c port-runtime/update-native/shard_manifest.c port-runtime/update-native/shard_store.c port-runtime/update-native/script_guard.c port-runtime/update-native/wbk_validate.c port-runtime/update-native/script_record.c port-runtime/update-native/resource_overlay.c port-runtime/update-native/shard_url.c port-runtime/update-native/dispatch_vm.c port-runtime/update-native/dispatch_guest.c port-runtime/update-native/core_aggregate.c port-runtime/update-native/core_startup.c port-runtime/update-native/core_host.c port-runtime/update-native/dispatch_host.c port-runtime/update-native/dispatch_build_id.c port-runtime/update-native/swing_gate.c port-runtime/update-native/swing_contract.c port-runtime/update-native/update_status.c upstream/src/recomp/fpu_port.c simulator-smoke/out/abi.c; do
  f=$(basename "$p" .c)
  local extras=(); if [[ "$f" == swing_gate ]];then extras=(-include ios-runtime-draft/android_compat.h);fi
  if xcrun --sdk "$sdkname" clang "${flags[@]}" "${extras[@]+${extras[@]}}" -c "$p" -o "$out/$f.o" > "$out/$f.log" 2>&1; then echo "OK $name $f"; ((ok+=1)); else echo "FAIL $name $f"; head -25 "$out/$f.log"; ((failed+=1)); fi
 done
 for p in port-runtime/egl/ios_egl.m port-runtime/ios/USMGLSurface.m port-runtime/audio/USMAudio.m port-runtime/video/native_movie.m port-input/USMTouchView.m port-app/USMApp.m port-runtime/update-native/ios_verify.m port-runtime/update-native/UpdateBadge.m port-runtime/update-native/UpdateCoordinator.m port-runtime/update-native/ShardFetch.m; do
  f=$(basename "$p" .m)
  if xcrun --sdk "$sdkname" clang "${flags[@]}" -fobjc-arc -Wno-deprecated-declarations -I port-runtime/ios -c "$p" -o "$out/$f.o" > "$out/$f.log" 2>&1; then echo "OK $name $f"; ((ok+=1)); else echo "FAIL $name $f"; head -25 "$out/$f.log"; ((failed+=1)); fi
 done
 # The private optional density AOT patch can reference this bounded native thunk.
 xcrun --sdk "$sdkname" clang -target "$target" -isysroot "$sdk" -c port-runtime/integration/pool_thunk.S -o "$out/pool_thunk.o" > "$out/pool_thunk.log" 2>&1 || { cat "$out/pool_thunk.log"; return 1; }
 # FFmpeg source and configuration are untouched; reuse prior verified SDK archive privately.
 # This compile-only artifact contains the changed platform runtime, never the owner's game data.
 printf '{"target":"%s","compile_success":%d,"failed":%d,"scope":"Public runtime only; no linkage or game execution"}\n' "$target" "$ok" "$failed" > "$out/runtime_compile.json"
 if [[ $failed -eq 0 ]]; then
   xcrun libtool -static -o "$out/libusm_public_runtime.a" "$out"/*.o || return 1
   xcrun nm -u "$out/libusm_public_runtime.a" > "$out/undefined_symbols.txt" || return 1
   xcrun otool -l "$out/libusm_public_runtime.a" > "$out/object_platforms.txt" || return 1
   # Keep the experimental transport separate from the game archive.
   local net=simulator-smoke/online-prep/native-wire
   mkdir -p "$out/duo"
   for f in lan uso2_wire pose_extract palette_math pairing duo_link duo_config test_playout_dex; do
     xcrun --sdk "$sdkname" clang -target "$target" -isysroot "$sdk" -O2 -std=c11 -D_DARWIN_C_SOURCE -Wall -Wextra -Werror -Wno-deprecated-declarations -c "$net/$f.c" -o "$out/duo/$f.o" || return 1
   done
   xcrun --sdk "$sdkname" clang -target "$target" -isysroot "$sdk" -O2 -fobjc-arc -D_DARWIN_C_SOURCE -Werror -Wno-deprecated-declarations -c "$net/USMDuoLobby.m" -o "$out/duo/USMDuoLobby.o" || return 1
   xcrun libtool -static -o "$out/libduo_transport.a" "$out"/duo/{lan,uso2_wire,pose_extract,palette_math,pairing,duo_link,duo_config,USMDuoLobby}.o || return 1
   # Real source compatibility archive for the isolated Duo build. Private
   # link still requires exact owner AOT and validated private symbol rename.
   mkdir -p "$out/duo-runtime"
   local duo_flags=("${flags[@]}" -DUSM_DUO_EXPERIMENTAL=1 -D_DARWIN_C_SOURCE -I "$net")
   local entry src dst
   for entry in hud:hud_fix draw:gl options:options_menu; do
     src=${entry%%:*};dst=${entry#*:}
     xcrun --sdk "$sdkname" clang "${duo_flags[@]}" -include ios-runtime-draft/android_compat.h -c "$duo_src/$src.c" -o "$out/duo-runtime/$dst.o" > "$out/duo_$dst.log" 2>&1 || { cat "$out/duo_$dst.log"; return 1; }
   done
   # The standard USER32 shim must not refer to Duo; the experimental
   # archive compiles its own variant so the native confirmation hook remains.
   xcrun --sdk "$sdkname" clang "${duo_flags[@]}" -include ios-runtime-draft/android_compat.h -c ios-runtime-draft/shims_user32.c -o "$out/duo-runtime/shims_user32.o" > "$out/duo_shims_user32.log" 2>&1 || { cat "$out/duo_shims_user32.log"; return 1; }
   # Inspect the real target Mach-O objects, not a source-text heuristic.
   xcrun nm -u "$out/shims_user32.o" > "$out/shims_user32_undefined.txt" || return 1
   xcrun nm -u "$out/duo-runtime/shims_user32.o" > "$out/duo_shims_user32_undefined.txt" || return 1
   if grep -Eq '(^|[[:space:]])_usm_duo_confirm_tick$' "$out/shims_user32_undefined.txt"; then
     echo "Standard runtime unexpectedly references experimental Duo confirmation" >&2; return 1
   fi
   grep -Eq '(^|[[:space:]])_usm_duo_confirm_tick$' "$out/duo_shims_user32_undefined.txt" || { echo "Experimental runtime lost Duo confirmation hook" >&2; return 1; }
   for f in menu live remote_web duo_rule_session; do
     local extra=()
     if [[ "$f" == remote_web ]]; then extra=(-include ios-runtime-draft/android_compat.h); fi
     xcrun --sdk "$sdkname" clang "${duo_flags[@]}" "${extra[@]+${extra[@]}}" -c "$duo_src/$f.c" -o "$out/duo-runtime/$f.o" > "$out/duo_$f.log" 2>&1 || { cat "$out/duo_$f.log"; return 1; }
   done
   xcrun --sdk "$sdkname" clang "${duo_flags[@]}" -fobjc-arc -Wno-deprecated-declarations -I port-runtime/ios -c "$duo_src/USMApp.m" -o "$out/duo-runtime/USMApp.o" > "$out/duo_USMApp.log" 2>&1 || { cat "$out/duo_USMApp.log"; return 1; }
   xcrun --sdk "$sdkname" clang "${duo_flags[@]}" -DUSM_DUO_RULES_DEV_ENABLE=1 -c port-runtime/update-native/usm_update.c -o "$out/duo-runtime/usm_update.o" > "$out/duo_usm_update.log" 2>&1 || { cat "$out/duo_usm_update.log"; return 1; }
   local base_objects=()
   for p in "$out"/*.o; do
     case "$(basename "$p")" in hud_fix.o|gl.o|options_menu.o|USMApp.o|usm_update.o|shims_user32.o) ;; *) base_objects+=("$p");; esac
   done
   xcrun libtool -static -o "$out/libusm_duo_runtime.a" "${base_objects[@]}" "$out"/duo-runtime/*.o "$out"/duo/{lan,uso2_wire,pose_extract,palette_math,pairing,duo_link,duo_config,USMDuoLobby}.o || return 1
   xcrun nm -u "$out/libusm_duo_runtime.a" > "$out/duo_undefined_symbols.txt" || return 1
   echo "Experimental Duo runtime source compiled on $sdkname; no private game link or physical execution claim."
   cp upstream/LICENSE "$out/LICENSE" || return 1
   python3 simulator-smoke/sdk_symbols.py "$sdk" "$out/apple_api_symbols.json" || return 1
 fi
 [[ $failed -eq 0 ]]
}
result=$test_failed
echo "R9 device-first: host gates preserved; simulator runtime archive deferred"
compile_target device iphoneos "arm64-apple-ios18.0" || result=1
exit "$result"

