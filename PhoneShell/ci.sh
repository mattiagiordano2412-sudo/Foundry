#!/bin/sh
set -eu
cd "$(dirname "$0")"
test -f ../Package.swift
plutil -lint DexRelay.xcodeproj/project.pbxproj
build=$(mktemp -d)
xcodebuild -project DexRelay.xcodeproj -scheme DexRelay -configuration Release -destination 'generic/platform=iOS' -derivedDataPath "$build" CODE_SIGNING_ALLOWED=NO build
app="$build/Build/Products/Release-iphoneos/DexRelay.app"
test -x "$app/DexRelay"
python3 - "$app/Info.plist" <<'PY'
import sys,plistlib
p=plistlib.load(open(sys.argv[1],"rb"))
assert all(p.get(k) for k in ('NSCameraUsageDescription','NSBluetoothAlwaysUsageDescription','NSSpeechRecognitionUsageDescription'))
assert not p.get('UIBackgroundModes') and not p.get('NSMicrophoneUsageDescription')
print("PASS foreground-only iOS target and permission strings")
PY
