#!/bin/bash
set -euo pipefail
# Run only inside already authorized Apple CI, with full prepared source stage.
# Pass the parent stage directory containing port-input and port-runtime/update-native.
root="$(cd "$1" && pwd)"
here="$(cd "$(dirname "$0")" && pwd)"
out="$root/simulator-smoke/out/id14-ui-smoke"
app="$out/ID14Smoke.app"
mkdir -p "$app/touch-icons"
python3 "$here/inject_probe.py" "$root/port-input/USMTouchView.m" "$out/USMTouchView.test.m"
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>ID14Smoke</string>
<key>CFBundleIdentifier</key><string>org.usm.id14smoke</string>
<key>CFBundleName</key><string>ID14 Smoke</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleSupportedPlatforms</key><array><string>iPhoneSimulator</string></array>
<key>MinimumOSVersion</key><string>18.0</string>
<key>UIDeviceFamily</key><array><integer>1</integer></array>
<key>UISupportedInterfaceOrientations</key><array><string>UIInterfaceOrientationLandscapeLeft</string><string>UIInterfaceOrientationLandscapeRight</string></array>
<key>UILaunchScreen</key><dict/>
</dict></plist>
PLIST
python3 - "$app/touch-icons" <<'PY'
import struct,zlib,sys
from pathlib import Path
p=Path(sys.argv[1])
def c(t,d):return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
for i,n in enumerate(('jump','action','punch','kick','zip','swing','pause','map','center','options','qte-hand','qte-burst','qte-pulse','qte-arrow','qte-trail','qte-target')):
 raw=b''.join(b'\0'+bytes([180,(i*23)%256,90,255])*8 for _ in range(8))
 (p/(n+'.png')).write_bytes(b'\x89PNG\r\n\x1a\n'+c(b'IHDR',struct.pack('>IIBBBBB',8,8,8,6,0,0,0))+c(b'IDAT',zlib.compress(raw))+c(b'IEND',b''))
PY
u="$root/port-runtime/update-native"
sdk="$(xcrun --sdk iphonesimulator --show-sdk-path)"
target="$(uname -m)-apple-ios18.0-simulator"
flags=(-target "$target" -isysroot "$sdk" -O1 -DUSM_UPDATE_ENABLED -DUSM_UI_TEST_ONLY -D_DARWIN_C_SOURCE -DUSM_CORE_SOURCE_TEST_EMPTY=1 -DUSM_IOS=1 -Wno-deprecated-declarations -I"$root/port-input" -I"$root/port-runtime" -I"$root/upstream/src/recomp" -I"$root/port-runtime/integration" -I"$root/port-runtime/integration/r10-logic" -I"$u")
# If the parent signed parser gains new mandatory implementations, append
# those same source files here (no fake verifier or graph runtime needed).
src=("$root/port-input/pad.c" "$u/usm_update.c" "$u/duo_rules.c" "$u/update_store.c" "$u/content_overlay.c" "$u/dispatch_vm.c" "$u/dispatch_build_id.c" "$u/update_status.c" "$u/core_aggregate.c" "$u/math_contract.c" "$u/external_catalog.c" "$u/resource_overlay.c" "$u/shard_manifest.c" "$u/shard_store.c" "$u/shard_url.c" "$u/script_guard.c" "$u/script_record.c" "$u/wbk_validate.c" "$root/simulator-smoke/core-fixtures/source_test_empty.c")
objs=()
for f in "${src[@]}"; do
 o="$out/$(basename "$f").o";xcrun --sdk iphonesimulator clang "${flags[@]}" -c "$f" -o "$o";objs+=("$o")
done
for f in "$out/USMTouchView.test.m" "$here/id14_smoke.m" "$u/ios_verify.m" "$u/UpdateBadge.m"; do
 o="$out/$(basename "$f").o";xcrun --sdk iphonesimulator clang "${flags[@]}" -fobjc-arc -c "$f" -o "$o";objs+=("$o")
done
xcrun --sdk iphonesimulator clang -target "$target" -isysroot "$sdk" "${objs[@]}" -framework UIKit -framework Foundation -framework QuartzCore -framework CoreGraphics -framework Security -o "$app/ID14Smoke"
codesign --force --sign - "$app"
xcrun simctl list devices available -j > "$out/devices.json"
sim="$(python3 - "$out/devices.json" <<'PY'
import json,sys
d=[x for k,ls in json.load(open(sys.argv[1]))['devices'].items() for x in ls if '.iOS-' in k and x.get('isAvailable') and x['name'].startswith('iPhone')]
assert d;print(next((x['udid'] for x in d if x['state']=='Booted'),d[0]['udid']))
PY
)"
xcrun simctl boot "$sim" || true
xcrun simctl bootstatus "$sim" -b
xcrun simctl uninstall "$sim" org.usm.id14smoke || true
xcrun simctl install "$sim" "$app"
xcrun simctl launch "$sim" org.usm.id14smoke
container="$(xcrun simctl get_app_container "$sim" org.usm.id14smoke data)"
for i in {1..30}; do test -f "$container/Documents/id14-ui-smoke.json" && break;sleep 1;done
cp "$container/Documents/id14-ui-smoke.json" "$out/result.json"
xcrun simctl terminate "$sim" org.usm.id14smoke || true
python3 - "$out/result.json" <<'PY'
import json,sys
d=json.load(open(sys.argv[1]));print(d)
assert all(d[k] is True for k in ('signed_parser','actual_view_geometry','rollback','badge'))
assert d['cases']==8 and d['icons']==10
PY
