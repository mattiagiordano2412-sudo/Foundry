#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# This build compiles only the public compatibility-layer sources. It never uses the original game executable or generated code.
git clone --depth 1 --filter=blob:none --no-checkout https://github.com/suzuya-akari/Ultimate-Spider-Man.git upstream
cd upstream
git fetch --depth 1 origin 6a400c34d961136130b5cdc5237336f87fc0f2f5
git checkout FETCH_HEAD -- src/android src/recomp LICENSE
cd ..
python3 port-runtime/integration/adapt.py
python3 port-runtime/adapt_rt_header.py upstream/src/recomp/rt.h port-runtime/rt.h
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
arch=$(uname -m)
mkdir -p simulator-smoke/out/runtime
failed=0;ok=0
for p in ios-runtime-draft/*.c; do
 f=$(basename "$p" .c)
 # Movie decoder uses FFmpeg build configuration; handled in a separate target.
 [[ "$f" == bink ]] && continue
 if xcrun --sdk iphonesimulator clang -target "$arch-apple-ios18.0-simulator" -isysroot "$sdk" -DUSM_IOS=1 -DRC_RELEASE -DUSM_OPENGL -O1 -g0 -w -fno-strict-aliasing -fwrapv -funsigned-char -include ios-runtime-draft/android_compat.h -I ios-runtime-draft -I port-runtime -I port-runtime/integration -I port-runtime/sync -I port-runtime/audio -I port-runtime/egl/compat -I upstream/src/recomp -I port-input -I perf -c "$p" -o "simulator-smoke/out/runtime/$f.o" > "simulator-smoke/out/runtime/$f.log" 2>&1; then echo "OK $f"; ((ok+=1)); else echo "FAIL $f"; head -25 "simulator-smoke/out/runtime/$f.log"; ((failed+=1)); fi
done
# Native graphics/audio adapters compile with Apple SDK independently, no game functions linked.
for p in port-runtime/egl/ios_egl.m port-runtime/ios/USMGLSurface.m port-runtime/audio/USMAudio.m; do
 f=$(basename "$p" .m)
 if xcrun --sdk iphonesimulator clang -target "$arch-apple-ios18.0-simulator" -isysroot "$sdk" -fobjc-arc -O1 -g0 -Wno-deprecated-declarations -I port-runtime/egl/compat -I port-runtime/ios -I port-runtime/audio -c "$p" -o "simulator-smoke/out/runtime/$f.o" > "simulator-smoke/out/runtime/$f.log" 2>&1; then echo "OK $f"; ((ok+=1)); else echo "FAIL $f"; head -25 "simulator-smoke/out/runtime/$f.log"; ((failed+=1)); fi
done
printf '{"apple_ios_simulator_compile_success":%d,"failed":%d,"scope":"Public runtime sources only; no linkage or game execution"}\n' "$ok" "$failed" > simulator-smoke/out/runtime_compile.json
[[ $failed -eq 0 ]]
