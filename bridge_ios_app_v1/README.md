# DexOS Bridge iOS app (private prototype)
This is a new, unsigned app target using the adjacent bridge_ios_v2 Swift package. It does NOT install firmware. The UI scans only the new custom GATT UUID, requires owner selection and a random 32-byte key previously provisioned on the watch, stores that key in device-only Keychain, allows explicit local diagnostic mode only, and wires authenticated watch audio through the session coordinator, on-device Italian speech recognition, fake offline inference, and local TTS back to the watch. No phone microphone/call, Siri/Shortcuts, actual model call, credentials, or external publication. App does not ask for OpenAI credentials. Test mode replies with a fixed diagnostic phrase and is labeled accordingly.

The official Sign in with ChatGPT native-mobile project partner flow requires an approved registered client, verified HTTPS callback domain, and enrollment; none is available in this prototype. The public open-source local project loopback callback is not verified on iOS, which may suspend this app while Safari is open. We therefore do not implement a fake login or accept arbitrary tokens from the UI. AuthorizedPlanInference and ChatPlanClient are ready for a future validated grant and model catalog selection, but aren't constructed by the app. No separate paid API fallback. The restricted unsupported max_output_tokens setting was removed. Generic inference is not personal Dot access.

## Build
Sibling directory must be named bridge_ios_v2. From this folder on macOS:
    brew install xcodegen
    xcodegen generate
    xcodebuild -project DexOSBridge.xcodeproj -scheme DexOSBridge -destination 'generic/platform=iOS' -derivedDataPath "$PWD/build" CODE_SIGNING_ALLOWED=NO build
    xcrun simctl list devices available
    xcodebuild -project DexOSBridge.xcodeproj -scheme DexOSBridge -destination 'platform=iOS Simulator,id=SIMULATOR_UUID' -derivedDataPath "$PWD/build-sim" CODE_SIGNING_ALLOWED=NO test
Set SIMULATOR_UUID to an actual available iPhone simulator. CI build is not installation or real Bluetooth validation. Sign with owner's authorized workflow; no credentials included.

## Device criteria
Requires encrypted authenticated BLE permissions, matching mutual HMAC key provisioned by trusted firmware process, tested ATT MTU and audio cadence. This app cannot unlock/flash stock firmware, assign unknown board pins, or provision the watch key itself. Keep screen foreground during first test. bluetooth-central background capability is declared, but locked-phone BLE timing/STT/TTS and relaunch are not validated; no guarantee. Pairing code is cleared from the UI on connection/background. Explicit stop cancels active turn. No audio/transcript disk storage. Local test performs no inference network request. No background-mode abuse.
