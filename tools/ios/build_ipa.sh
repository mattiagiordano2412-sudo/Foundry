#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."

work=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/alpha-ios.XXXXXXXX")
keychain=""
profile=""
cleanup() {
  if [[ -n "$keychain" ]]; then security delete-keychain "$keychain" || true; fi
  if [[ -n "$profile" ]]; then rm -f "$profile"; fi
  rm -rf "$work"
}
trap cleanup EXIT

export IOS_BUNDLE_ID="${IOS_BUNDLE_ID:-org.sandbox.alpha01}"
kind=unsigned
signing=(CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM=)
if [[ "${SIGNED_BUILD:-false}" == true ]]; then
  : "${APPLE_TEAM_ID:?Set the APPLE_TEAM_ID repository variable}"
  : "${IOS_CERTIFICATE_BASE64:?Set the IOS_CERTIFICATE_BASE64 secret}"
  : "${IOS_CERTIFICATE_PASSWORD:?Set the IOS_CERTIFICATE_PASSWORD secret}"
  : "${IOS_PROFILE_BASE64:?Set the IOS_PROFILE_BASE64 secret}"
  printf '%s' "$IOS_PROFILE_BASE64" | base64 -D > "$work/profile.mobileprovision"
  security cms -D -i "$work/profile.mobileprovision" > "$work/profile.plist"
  plist=/usr/libexec/PlistBuddy
  team=$("$plist" -c 'Print :TeamIdentifier:0' "$work/profile.plist")
  app_id=$("$plist" -c 'Print :Entitlements:application-identifier' "$work/profile.plist")
  if [[ "$team" != "$APPLE_TEAM_ID" || "$app_id" != "$APPLE_TEAM_ID.$IOS_BUNDLE_ID" ]]; then
    echo 'The provisioning profile must match APPLE_TEAM_ID and IOS_BUNDLE_ID.' >&2
    exit 1
  fi
  "$plist" -c 'Print :ProvisionedDevices:0' "$work/profile.plist" >/dev/null
  uuid=$("$plist" -c 'Print :UUID' "$work/profile.plist")
  profile_name=$("$plist" -c 'Print :Name' "$work/profile.plist")
  profile_dir="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
  mkdir -p "$profile_dir"
  profile="$profile_dir/$uuid.mobileprovision"
  cp "$work/profile.mobileprovision" "$profile"
  keychain="$work/signing.keychain-db"
  password=$(openssl rand -hex 24)
  security create-keychain -p "$password" "$keychain"
  security unlock-keychain -p "$password" "$keychain"
  printf '%s' "$IOS_CERTIFICATE_BASE64" | base64 -D > "$work/certificate.p12"
  security import "$work/certificate.p12" -k "$keychain" -P "$IOS_CERTIFICATE_PASSWORD" -T /usr/bin/codesign >/dev/null
  security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$keychain" >/dev/null
  security list-keychains -d user -s "$keychain"
  identity=$(security find-identity -v -p codesigning "$keychain" | awk '/^[[:space:]]*[0-9]+\)/ { print $2; exit }')
  test -n "$identity"
  signing=(CODE_SIGN_STYLE=Manual "DEVELOPMENT_TEAM=$APPLE_TEAM_ID"
    "PROVISIONING_PROFILE_SPECIFIER=$profile_name" "CODE_SIGN_IDENTITY=$identity"
    "OTHER_CODE_SIGN_FLAGS=--keychain $keychain")
  kind=signed
fi

godot --version
xcodebuild -version
python3 tools/ios/export_xcode.py "$work/export"
xcodebuild -project "$work/export/AlphaSandbox.xcodeproj" -scheme AlphaSandbox \
  -configuration Debug -sdk iphoneos -destination 'generic/platform=iOS' \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO "CONFIGURATION_BUILD_DIR=$work/products" "${signing[@]}" build

app="$work/products/AlphaSandbox.app"
info="$app/Info.plist"
plist=/usr/libexec/PlistBuddy
python3 tools/ios/landscape_plist.py "$info"
executable=$("$plist" -c 'Print :CFBundleExecutable' "$info")
version=$("$plist" -c 'Print :CFBundleShortVersionString' "$info")
test "$("$plist" -c 'Print :CFBundleIdentifier' "$info")" = "$IOS_BUNDLE_ID"
test "$("$plist" -c 'Print :DTPlatformName' "$info")" = iphoneos
xcrun lipo "$app/$executable" -verify_arch arm64
test -n "$(find "$app" -name '*.pck' -type f -print -quit)"
if [[ "$kind" == signed ]]; then
  test -f "$app/embedded.mobileprovision"
  codesign --verify --deep --strict "$app"
fi
mkdir -p "$work/package/Payload" "$PWD/build/ios-artifacts"
ditto "$app" "$work/package/Payload/AlphaSandbox.app"
ipa="$PWD/build/ios-artifacts/Alpha-Sandbox-$version-$kind.ipa"
(cd "$work/package" && zip -qry "$ipa" Payload)
unzip -tq "$ipa"
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  printf 'ipa=%s\n' "$ipa" >> "$GITHUB_OUTPUT"
fi
printf 'IPA verified: %s\n' "$ipa"
