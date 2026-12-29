#!/bin/sh
set -eu
cd "$(dirname "$0")"
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
xcodebuild -project DexRelay.xcodeproj -scheme DexRelay -configuration Release -destination 'generic/platform=iOS' -derivedDataPath "$build" CODE_SIGNING_ALLOWED=NO build
app="$build/Build/Products/Release-iphoneos/DexRelay.app"
test -x "$app/DexRelay"
python3 - "$app/Info.plist" <<'PY'
import sys,plistlib
p=plistlib.load(open(sys.argv[1],"rb"))
assert p.get('NSBluetoothAlwaysUsageDescription') and p.get('NSSpeechRecognitionUsageDescription')
assert not p.get('NSMicrophoneUsageDescription') and not p.get('NSCameraUsageDescription')
assert p.get('UIBackgroundModes')==['bluetooth-central'],p.get('UIBackgroundModes')
print("PASS explicit Bluetooth-central background mode; no phone mic or camera permission")
PY
mkdir "$build/Payload";cp -R "$app" "$build/Payload/"
(cd "$build" && ditto -c -k --keepParent Payload DexOS-V6-HELD-UNSIGNED.ipa)
python3 - "$build/DexOS-V6-HELD-UNSIGNED.ipa" <<'PY'
import zipfile,sys,os
with zipfile.ZipFile(sys.argv[1]) as z:
 assert z.testzip() is None
 assert 'Payload/DexRelay.app/DexRelay' in z.namelist()
print("PASS unsigned held application archive",os.path.getsize(sys.argv[1]),"bytes; not installed")
PY
