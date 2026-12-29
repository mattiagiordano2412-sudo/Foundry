#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/simulator-smoke/out/shell"
app="$out/USM.app"
mkdir -p "$app"
cp port-app/Info.plist "$app/Info.plist"
 /usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier org.usm.shelltest' -c 'Set :CFBundleSupportedPlatforms:0 iPhoneSimulator' "$app/Info.plist"
cc -std=c11 -Wall -Wextra -Werror -pthread port-input/pad.c port-input/tests/menu_touch.c -lm -o "$out/menu_touch_test"
"$out/menu_touch_test"
cc -std=c11 -Wall -Wextra -Werror port-input/tests/menu_geometry.c -lm -o "$out/menu_geometry_test"
"$out/menu_geometry_test"
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
xcrun --sdk iphonesimulator clang -target "$(uname -m)-apple-ios18.0-simulator" -isysroot "$sdk" -fobjc-arc -O1 -Wno-deprecated-declarations \
-I port-input -I port-runtime/ios -I port-runtime/mods -I port-runtime/integration \
port-app/USMApp.m simulator-smoke/shell_fixture.m port-input/USMTouchView.m port-input/pad.c port-runtime/ios/USMGLSurface.m port-runtime/mods/mod_preset.c \
-framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework OpenGLES -o "$app/USM"
xcrun simctl list devices available -j > "$out/devices.json"
sim=$(python3 - "$out/devices.json" <<'PY'
import json,sys
d=[x for k,ls in json.load(open(sys.argv[1]))['devices'].items() if '.iOS-' in k for x in ls if x.get('isAvailable') and x['name'].startswith('iPhone')]
assert d;print(next((x['udid'] for x in d if x['state']=='Booted'),d[0]['udid']))
PY
)
xcrun simctl boot "$sim" || true
xcrun simctl bootstatus "$sim" -b
for mode in missing fixture; do
  if [[ "$mode" == fixture ]]; then
    mkdir -p "$app/game/Data" "$app/touch-icons"
    # Synthetic PNG fixtures; actual generated game artwork is kept in the private package.
    python3 - "$app/touch-icons" <<'PYPNG'
import struct,zlib,sys
from pathlib import Path
def chunk(t,d):
 return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
p=Path(sys.argv[1])
for i,name in enumerate(('jump','action','punch','kick','zip','swing','pause','map','center','options')):
 raw=b''.join(b'\0'+bytes([210,30+i*20,80,255])*8 for _ in range(8))
 png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',8,8,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(raw))+chunk(b'IEND',b'')
 (p/(name+'.png')).write_bytes(png)
PYPNG
    printf 'SYNTHETIC TEST FIXTURE' > "$app/game/USM.exe"
  fi
  codesign --force --sign - "$app"
  xcrun simctl uninstall "$sim" org.usm.shelltest || true
  xcrun simctl install "$sim" "$app"
  xcrun simctl launch "$sim" org.usm.shelltest
  container=$(xcrun simctl get_app_container "$sim" org.usm.shelltest data)
  for i in {1..30}; do test -f "$container/Documents/shell-test.json" && break;sleep 1;done
  cp "$container/Documents/shell-test.json" "$out/$mode.json"
  if [[ -f "$container/Documents/touch-controls.png" ]];then cp "$container/Documents/touch-controls.png" "$out/touch-controls.png";fi
  xcrun simctl io "$sim" screenshot "$out/$mode.png"
  xcrun simctl terminate "$sim" org.usm.shelltest || true
done
python3 - "$out" <<'PY'
import json,sys
from pathlib import Path
p=Path(sys.argv[1])
m=json.loads((p/'missing.json').read_text());f=json.loads((p/'fixture.json').read_text())
print(m,f)
assert all(m.get(k) is True for k in ('controls','missing_rejected','system_restored'))
assert all(f.get(k) is True for k in ('controls','fixture_start','preset','surface','pause','resume','end_session','icons_loaded','context_visibility','active_system_policy'))
PY
