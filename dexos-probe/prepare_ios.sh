#!/usr/bin/env bash
set -euo pipefail
if [[ "$(uname -s)" != Darwin ]]; then
  echo 'iOS build requires macOS and Xcode; this is source, not a signed IPA.' >&2
  exit 1
fi
for tool in flutter xcodebuild pod python3 ditto; do
  command -v "$tool" >/dev/null || { echo "Missing required tool: $tool" >&2; exit 1; }
done
SRC="$(cd "$(dirname "$0")" && pwd)"
OUT="${1:-$SRC/dist}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
BUILD="$(mktemp -d "${TMPDIR:-/tmp}/dex_p114_probe.XXXXXX")"
# Retain the temporary build on failure for diagnostics; remove only on success.
trap 'rc=$?; if [[ $rc -eq 0 ]]; then rm -rf "$BUILD"; else echo "Build diagnostics retained: $BUILD" >&2; fi' EXIT
flutter --version
xcodebuild -version
pod --version
flutter create --no-pub --platforms ios --org it.dexos --project-name dex_p114_probe "$BUILD"
cp "$SRC/pubspec.yaml" "$BUILD/pubspec.yaml"
cp "$SRC/lib/main.dart" "$BUILD/lib/main.dart"
cp "$SRC/lib/r7_held.dart" "$BUILD/lib/r7_held.dart"
mkdir -p "$BUILD/tool"
cp "$SRC/tool/r7_model_test.dart" "$BUILD/tool/r7_model_test.dart"
cd "$BUILD"
python3 - <<'PY'
import pathlib, plistlib
p=pathlib.Path('ios/Runner/Info.plist')
with p.open('rb') as f: d=plistlib.load(f)
d['CFBundleDisplayName']='DexOS P114'
d['NSBluetoothAlwaysUsageDescription']='Collega il P114 selezionato per leggere versione e batteria.'
d['NSBluetoothPeripheralUsageDescription']='Collega il P114 selezionato.'
with p.open('wb') as f: plistlib.dump(d,f)
# The vendor plugin exposes a podspec and native vendored frameworks, not SPM.
# Scope the CocoaPods choice to the generated project.
p=pathlib.Path('pubspec.yaml')
s=p.read_text()
if 'enable-swift-package-manager:' not in s:
    s=s.replace('\nflutter:\n','\nflutter:\n  config:\n    enable-swift-package-manager: false\n')
    p.write_text(s)
PY
flutter pub get
# Extend the GPL Flutter adapter only; leave the vendor native framework untouched.
python3 - <<'PY'
import json, pathlib, urllib.parse
cfg=pathlib.Path('.dart_tool/package_config.json').resolve()
packages=json.loads(cfg.read_text())['packages']
uri=next(x['rootUri'] for x in packages if x['name']=='moyoung_ble_plugin')
root=pathlib.Path(urllib.parse.unquote(urllib.parse.urlparse(urllib.parse.urljoin(cfg.as_uri(),uri)).path))
p=root/'ios/Classes/MYScanPlugin.swift'
s=p.read_text()
anchor='        case "queryDeviceOtaStatus":'
assert s.count(anchor)==1, 'Unexpected adapter source; refuse to patch'
cases="        // DexOS read-only capability queries. No OTA start, transfer, reset or write calls.\n        case \"dexReadDfu\":\n            guard self.bluetoothState == .poweredOn, self.deviceState == .connected, self.hardWareType.rawValue == 6 else {\n                result(FlutterError(code: \"NOT_CONNECTED\", message: \"P114 not connected\", details: nil)); return\n            }\n            CRPSmartBandSDK.sharedInstance.checkDFUState { value, error in\n                result([\"value\": value, \"error\": error.rawValue])\n            }\n        case \"dexReadScreen\":\n            guard self.bluetoothState == .poweredOn, self.deviceState == .connected, self.hardWareType.rawValue == 6 else {\n                result(FlutterError(code: \"NOT_CONNECTED\", message: \"P114 not connected\", details: nil)); return\n            }\n            CRPSmartBandSDK.sharedInstance.getScreenContent { _, size, _, error in\n                result([\"w\": size.originalWidth, \"h\": size.originalHeight, \"error\": error.rawValue])\n            }\n        case \"dexReadAi\":\n            guard self.bluetoothState == .poweredOn, self.deviceState == .connected, self.hardWareType.rawValue == 6 else {\n                result(FlutterError(code: \"NOT_CONNECTED\", message: \"P114 not connected\", details: nil)); return\n            }\n            CRPSmartBandSDK.sharedInstance.getGPTSupportType { type, stream, error in\n                result([\"type\": type.rawValue, \"stream\": stream, \"error\": error.rawValue])\n            }\n"
fingerprint_cases = """        case "dexReadPlatform":
            guard self.bluetoothState == .poweredOn, self.deviceState == .connected, self.hardWareType.rawValue == 6,
                  let expected = receivedDic["address"] as? String, !expected.isEmpty,
                  self.myDiscovery.mac == expected,
                  self.myDiscovery.localName?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "P114",
                  CRPSmartBandSDK.sharedInstance.currentCRPDiscovery?.mac == expected else {
                result(FlutterError(code: "NOT_CONNECTED", message: "P114 identity not confirmed", details: nil)); return
            }
            CRPSmartBandSDK.sharedInstance.getDevicePlatformInfo { model, error in
                result(["platform": model.platform.rawValue, "chip": model.chip, "error": error.rawValue])
            }
        case "dexReadUiVersion":
            guard self.bluetoothState == .poweredOn, self.deviceState == .connected, self.hardWareType.rawValue == 6,
                  let expected = receivedDic["address"] as? String, !expected.isEmpty,
                  self.myDiscovery.mac == expected,
                  self.myDiscovery.localName?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "P114",
                  CRPSmartBandSDK.sharedInstance.currentCRPDiscovery?.mac == expected else {
                result(FlutterError(code: "NOT_CONNECTED", message: "P114 identity not confirmed", details: nil)); return
            }
            CRPSmartBandSDK.sharedInstance.getUIVersion { value, error in
                result(["value": value, "error": error.rawValue])
            }
"""
p.write_text(s.replace(anchor,cases+fingerprint_cases+anchor,1))
PY
python3 "$SRC/r6_native.py" "$(python3 - <<'PY_R6'
import json,pathlib,urllib.parse
cfg=pathlib.Path('.dart_tool/package_config.json').resolve()
pkg=next(x for x in json.loads(cfg.read_text())['packages'] if x['name']=='moyoung_ble_plugin')
root=pathlib.Path(urllib.parse.unquote(urllib.parse.urlparse(urllib.parse.urljoin(cfg.as_uri(),pkg['rootUri'])).path))
print(root/'ios/Classes/MYScanPlugin.swift')
PY_R6
)"
python3 "$SRC/r7_native.py" "$(python3 - <<'PY_R7'
import json,pathlib,urllib.parse
cfg=pathlib.Path('.dart_tool/package_config.json').resolve()
pkg=next(x for x in json.loads(cfg.read_text())['packages'] if x['name']=='moyoung_ble_plugin')
root=pathlib.Path(urllib.parse.unquote(urllib.parse.urlparse(urllib.parse.urljoin(cfg.as_uri(),pkg['rootUri'])).path))
print(root/'ios/Classes/MYScanPlugin.swift')
PY_R7
)"
python3 "$SRC/r8_gpt_native.py" "$(python3 - <<'PY_R8'
import json,pathlib,urllib.parse
cfg=pathlib.Path('.dart_tool/package_config.json').resolve()
pkg=next(x for x in json.loads(cfg.read_text())['packages'] if x['name']=='moyoung_ble_plugin')
root=pathlib.Path(urllib.parse.unquote(urllib.parse.urlparse(urllib.parse.urljoin(cfg.as_uri(),pkg['rootUri'])).path))
print(root/'ios/Classes/MYScanPlugin.swift')
PY_R8
)"
python3 "$SRC/r9_release_native.py" "$(python3 - <<'PY_R9'
import json,pathlib,urllib.parse
cfg=pathlib.Path('.dart_tool/package_config.json').resolve()
pkg=next(x for x in json.loads(cfg.read_text())['packages'] if x['name']=='moyoung_ble_plugin')
root=pathlib.Path(urllib.parse.unquote(urllib.parse.urlparse(urllib.parse.urljoin(cfg.as_uri(),pkg['rootUri'])).path))
print(root/'ios/Classes/MYScanPlugin.swift')
PY_R9
)"
dart run tool/r7_model_test.dart
python3 "$SRC/tool/test_release_model.py"
flutter analyze --no-fatal-infos lib
# Avoid a Swift compiler object rename failure in the HandyJSON 5.0.2
# dependency (-O whole-module optimization). Use single-file Swift
# compilation without optimization or batch compilation for this diagnostic.
cat > "$BUILD/diagnostic-swift.xcconfig" <<'XCCONFIG'
SWIFT_COMPILATION_MODE = singlefile
SWIFT_OPTIMIZATION_LEVEL = -Onone
SWIFT_ENABLE_BATCH_MODE = NO
SWIFT_ENABLE_EXPLICIT_MODULES = NO
XCCONFIG
XCODE_XCCONFIG_FILE="$BUILD/diagnostic-swift.xcconfig" flutter build ios --release --no-codesign --verbose
APP="$BUILD/build/ios/iphoneos/Runner.app"
test -d "$APP"
EXE="$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$APP/Info.plist")"
xcrun lipo "$APP/$EXE" -verify_arch arm64
xcrun lipo "$APP/Frameworks/App.framework/App" -verify_arch arm64
xcrun lipo "$APP/Frameworks/Flutter.framework/Flutter" -verify_arch arm64
# Verifies these are device binaries and not simulator artifacts.
xcrun vtool -show-build "$APP/$EXE" | grep -Eq 'platform IOS$'
PACK="$BUILD/package"
mkdir -p "$PACK/Payload"
ditto "$APP" "$PACK/Payload/Runner.app"
# Restore executable mode on all bundle executable files before zipping.
python3 - "$PACK/Payload/Runner.app" <<'PY'
import os, pathlib, plistlib, stat, sys
root=pathlib.Path(sys.argv[1])
for bundle in [root,*root.glob('Frameworks/*.framework'),*root.glob('PlugIns/*.appex')]:
    p=bundle/'Info.plist'
    if not p.is_file(): continue
    info=plistlib.loads(p.read_bytes())
    name=info.get('CFBundleExecutable')
    if not name: continue
    exe=bundle/name
    if exe.is_file():
        exe.chmod(exe.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
PY
chmod +x "$PACK/Payload/Runner.app/$EXE" "$PACK/Payload/Runner.app/Frameworks/App.framework/App" "$PACK/Payload/Runner.app/Frameworks/Flutter.framework/Flutter"
IPA="$OUT/DexOS-P114-Probe-R8-unsigned.ipa"
TEMP_IPA="$IPA"
ditto -c -k --keepParent "$PACK/Payload" "$TEMP_IPA"
shasum -a 256 "$IPA" > "$IPA.sha256"
cp pubspec.lock "$OUT/pubspec.lock"
python3 - "$TEMP_IPA" <<'PY'
import pathlib, plistlib, stat, sys, zipfile
p=pathlib.Path(sys.argv[1])
with zipfile.ZipFile(p) as z:
    bad=z.testzip()
    if bad: raise SystemExit(f'Bad ZIP CRC: {bad}')
    names=set(z.namelist()); base='Payload/Runner.app/'
    info=plistlib.loads(z.read(base+'Info.plist'))
    assert info.get('CFBundlePackageType')=='APPL', info
    assert info.get('CFBundleIdentifier','').startswith('it.dexos.'), info
    assert 'NSBluetoothAlwaysUsageDescription' in info
    exe=base+info['CFBundleExecutable']
    for path in [exe,base+'Frameworks/App.framework/App',base+'Frameworks/Flutter.framework/Flutter']:
        entry=z.getinfo(path)
        assert entry.file_size>10000, f'Truncated executable: {path}'
        assert (entry.external_attr>>16)&stat.S_IXUSR, f'No executable permission: {path}'
        with z.open(path) as f: assert f.read(4) in (b'\xcf\xfa\xed\xfe',b'\xca\xfe\xba\xbe',b'\xca\xfe\xba\xbf'), f'Not Mach-O: {path}'
    assert base+'embedded.mobileprovision' not in names, 'Unexpected provisioning profile'
print(f'Validated device IPA structure: {p.stat().st_size:,} bytes (not device tested, requires signing)')
PY
# Preserve dependency resolution and the full source alongside the IPA for GPL wrapper compliance.
cp pubspec.lock "$OUT/pubspec.lock"
shasum -a 256 "$IPA" > "$IPA.sha256"
echo "Unsigned IPA: $IPA"

