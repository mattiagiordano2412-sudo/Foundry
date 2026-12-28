# DexOS P114 · R5 read-only fingerprint (source only)

Independent copy of the R4 diagnostic source. R5 adds two user-triggered **Leggi piattaforma / chip** and **Leggi versione UI** controls. On the existing selected/verified P114 Jieli connection the two independent controls read only `getDevicePlatformInfo` (raw platform/chip) and `getUIVersion`. R4’s per-query timeout isolation is preserved. No OTA start, firmware file selection, upload, reset or additional personal data operations are added.

Native guards verify the active discovery identity is the explicit P114 address and the selected name and advertised platform match. A timed-out fingerprint query blocks further native queries until user disconnects and reconnects. A negative/empty result is shown as unsupported or unconfirmed; raw IDs are not decoded as board revisions. These queries do not prove backup mode, loader reachability or recovery.

Evidence: vendor public arm64 Swift interface of `moyoung_ble_plugin` prerelease `1.2.54-norealtek-itouch-2026.12.4`, `CRPSmartBandSDK.getDevicePlatformInfo` (line 1639), `getUIVersion` (1612), `CRPPlatformModel` (2652–2655). No vendor binary internals modified or inspected.

Build with the existing macOS/Xcode/Flutter/CocoaPods path, `bash prepare_ios.sh` emits unsigned R5 IPA. Source validated statically only, not compiled nor tested on hardware; no publishing.
