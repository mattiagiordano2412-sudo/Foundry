# R9 signed game-data patch channel (iOS + Android)
Not a native executable updater. A new app installation/signature is always required when translated game code, Mach-O/ELF, shaders-as-code, scripts, native hooks, permissions, manifest, ABI or keys change. This channel intentionally only handles data. Private user copy and all owner assets stay private. No remote service or public key is provisioned in this source-only bundle.

## Canonical envelope
One HTTPS response or locally imported `.usmpatch` binary is the signed release manifest and payload. Header: 8 ASCII USMDATA2; LE32 ABI=9, monotonic version>9, record count 1–32. Each record LE32 ID/hash, LE32 size, payload. All ordered ascending, unique. Final 256 bytes RSA2048 PKCS1v1.5 SHA256 signature over every prior byte. Max aggregate 64 MiB. No paths, zip archives, URLs, scripts, executable blobs or dynamic dispatch. DDS restricted to exact existing allowlist dimensions / 32-bit BGRA8 / single level size; same decoder used by game. Six typed LE32 fields:
1 camera sensitivity 50–150% absolute;
2 invert X 0/1; 3 invert Y 0/1;
4 touch opacity 35–100% (held remains full; never makes active unclickable);
5 color grade 0–3 actual existing palette selections;
6 contextual opacity policy 0 usual, 1 stronger minimum visibility. No gameplay logic changes.
Camera position/distance omitted until validated safe native seam; no fake implementation.
Each pack is complete cumulative overlay; omitted fields restore installed binary/personal settings fallback, omitted DDS restore packaged textures. Do not send incremental delta unless merging previous settings first. User-provided graphics only where authorized.

Private store: candidate staged via atomic file rename, on next app boot loads signed active then pending, records watermark and attempt marker, immutable for this entire process. Confirm only after 3 seconds continuously visible native title. On interruption before confirmation, next launch removes pending, returns to last active pack/binary, and high-water prevents reinstalling failed version. This is boot rollback, not a proof of all later gameplay; a later faulty active texture needs newer signed remediation. All actual changes take effect after fully closing/reopening app; no live renderer reload.

## Integration
`python apply_platform.py android <isolated src/android> <.../java/com/usm/android>` copies and patches native and Java sources. CMake existing wildcard sources includes C parser, store, JNI. Android SDK uses pinned X.509 SPKI DER public key under assets/usm-update-release-key.der; add existing INTERNET permission (v82 already present). Title badge only if pinned 2048-bit RSA key validates. JNI public key verification uses JCA SHA256withRSA, and store/parser rejects anything else. Native bridge must load libusm first (current GameActivity does). No auth or TLS override. Document picker and optional direct HTTPS download URL (no redirects; 64MiB, 10s/20s timeout, platform CA chain). User-entered URL not logged or persisted. Private endpoint should use HTTPS and authenticated, short-lived bearer URL if required; do not put URL in public source. No remote availability claim.

`python apply_platform.py ios <isolated ios-runtime-draft> <port-input> <port-runtime/update-native>`. The existing USM_UPDATE_ENABLED integration and texmod hooks remain. Ensure include paths point to replaced updater folder and copy same files to simulator-smoke/update-native if building via alternate source location. In bundle `usm-update-release-key.der` must be RSA PKCS#1 DER (not Android SPKI). Existing title renderer callback gates badge. Native DocumentPicker and ephemeral NSURLSession HTTPS require OS default TLS verification, no redirects and bounded bytes. Same signed pack accepted across both OSes. No release key => button remains hidden. 
Provision one dedicated RSA2048 release key outside source and backups; publish only pubkeys: 
`openssl pkey -in PRIVATE -pubout -outform DER -out ANDROID_PUBLIC`
`openssl rsa -in PRIVATE -RSAPublicKey_out -outform DER -out IOS_PUBLIC`.
Never archive PRIVATE or upload it with game/source. Patch creation:
`python pack.py --key PRIVATE --version 10 --config settings.json release.usmpatch`.
Packer produces signed canonical envelope, consumer is final authority on exact DDS allowlist/headers and aggregate size.
No physical iOS/Android UI/network run yet; Android ARM64 C compile/link and Java entire app compile tested. iOS Objective-C remote coordinator requires actual Apple SDK build; no local Apple SDK.

## Reproducible tests
`bash test.sh`: real ephemeral RSA signing, ASan/UBSan, known-good patch, each byte corrupt+each truncation, valid signature on illegal value, duplicate pending rejection, active commit, simulated boot interruption rollback, replay watermark. No test private key persists.

For easier private release checking, optionally provision a short non-secret HTTPS endpoint in signed private release resources, usm-update-endpoint.txt (Android assets / iOS bundle). The check dialog prefills this URL; no embedded credential or public source URL. If absent, the user supplies a private HTTPS link on demand. A deployed endpoint and authentication service remain distinct from the tested code.

Final title UI: with private endpoint resource present, primary Check Update button starts fetch immediately on first tap; separate accessible ⋯ Advanced opens custom URL or import. The shared store now distinguishes valid already-installed signed release (up to date), same staged release (restart), and invalid/failed-version replay. No unverified remote key replacement or trust-on-first-use is supported. Loss of release signing key requires a new signed app with replacement pinned key; the safer future rotation protocol is separately signed by the previous key while it still exists.
