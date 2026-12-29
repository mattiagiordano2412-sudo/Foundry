#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
root=$(cd .. && pwd)
app="$PWD/out/USMSmoke.app"
mkdir -p "$app"
cp Info.plist "$app/Info.plist"
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
arch=$(uname -m)
[[ "$arch" == arm64 || "$arch" == x86_64 ]]
xcrun --sdk iphonesimulator clang -target "$arch-apple-ios18.0-simulator" -isysroot "$sdk" -fobjc-arc -O1 -g0 -Wno-deprecated-declarations \
 -I "$root/port-input" -I "$root/port-runtime/ios" -I "$root/port-runtime/audio" \
 main.m "$root/port-input/USMTouchView.m" "$root/port-input/pad.c" "$root/port-runtime/ios/USMGLSurface.m" "$root/port-runtime/audio/pcm_ring.c" "$root/port-runtime/audio/USMAudio.m" \
 -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework OpenGLES -framework AudioToolbox -framework AVFAudio -o "$app/USMSmoke"
codesign --force --sign - "$app"
xcrun simctl list devices available -j > "$PWD/out/devices.json"
if [[ -z "${SIM_UDID:-}" ]]; then SIM_UDID=$(python3 - "$PWD/out/devices.json" <<'PY'
import json,sys
j=json.load(open(sys.argv[1]));d=[x for k,ls in j['devices'].items() if '.iOS-' in k for x in ls if x.get('isAvailable') and x['name'].startswith('iPhone')];assert d,'no installed iPhone simulator';print(next((x['udid'] for x in d if x['state']=='Booted'),d[0]['udid']))
PY
); fi
xcrun simctl boot "$SIM_UDID" || true
xcrun simctl bootstatus "$SIM_UDID" -b
xcrun simctl install "$SIM_UDID" "$app"
xcrun simctl launch "$SIM_UDID" org.usm.smoketest
container=$(xcrun simctl get_app_container "$SIM_UDID" org.usm.smoketest data)
for i in {1..30}; do test -f "$container/Documents/smoke.json" && break;sleep 1;done
cp "$container/Documents/smoke.json" "$PWD/out/smoke.json"
xcrun simctl io "$SIM_UDID" screenshot "$PWD/out/smoke.png"
python3 - "$PWD/out/smoke.json" <<'PY'
import json,sys
j=json.load(open(sys.argv[1]));print(j);assert j['input'] and j['pcm'] and j['gl_surface'],'one or more smoke tests failed'
PY
