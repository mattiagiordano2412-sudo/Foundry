# DexLinkBridge v2 — private, source-only

This Swift 5.9 package implements the **new** DexOS custom watch voice protocol, matching core_r7's original DX v2 packet format and ADPCM. It is not a stock MoYoung/Da Fit protocol, no firmware is flashed, no audio is collected before owner-selected device and mutual-auth proof, and no OpenAI or email credential is included. Real iPhone/watch compilation and execution remain unverified. The cloud has GCC/Python but no Swift compiler or Xcode. Run `swift test` on macOS, then build for iPhone through the real integration project. Apple-specific tests require CryptoKit/Security and the adapter requires CoreBluetooth.

## Files
- `DexLinkCore/DexPacket.swift`: strict one-packet framing, CRC-8, per-kind size checks, exact byte-compatible 80-sample IMA ADPCM v2 frames, PCM16LE.
- `DexLinkCore/DexSession.swift`: deterministic per-link gating, start/sequence checks, stale/replay rejection, cancellation/timeout/maximum buffer limits, generation ticket for asynchronous workers, 5 ms audio pacing, fail-closed backpressure.
- `DexLinkCore/DexCoordinator.swift`: main-queue integration, async provider cancellation, bounded pending (4 packets), one acknowledged write outstanding.
- `DexLinkBluetooth/DexAuth.swift`: fresh 16-byte nonce, owner-provisioned 32-byte key, SHA-256 HMAC challenge-response, constant-time tag comparison using CryptoKit. No default key or automatic enrollment.
- `DexLinkBluetooth/DexBluetooth.swift`: custom GATT selection and discovery, subscription-before-auth, final authenticated peer ACK plus ATT write acknowledgment before readiness, reconnect with fresh auth and bounded retry, exact packet transmission. 
- `Tests`: XCTest parity against 106 original C ADPCM encoded/decoded golden vectors; 110 original C packet fixtures. Covers auth test vector, malformed packet/frame, capture start/finish/cancel, fresh/duplicate/stale/gap handling, bounds, stale completion and playback drift. **Tests are supplied; Swift execution not verified here.** `tools/generate_vectors.py` regenerated fixtures against `../core_r7/dexlink.c` using local GCC/Python and checked each C result.

## GATT contract — future firmware only
These are newly assigned UUIDs, not observed on the present P114. The custom board port MUST expose only after implementation:

| role | UUID | properties |
|--|--|--|
| service | `7D9E5F10-4C1B-4A38-91E8-68B5A10FDE01` | primary custom service |
| PHONE_TO_WATCH | `7D9E5F10-4C1B-4A38-91E8-68B5A10FDE02` | write with response |
| WATCH_TO_PHONE | `7D9E5F10-4C1B-4A38-91E8-68B5A10FDE03` | notify |
| AUTH | `7D9E5F10-4C1B-4A38-91E8-68B5A10FDE04` | write with response, notify |

- Exactly one complete DX v2 packet per value. No fragmentation/reassembly. 54-byte maximum DX audio packet, 52-byte maximum auth packet. ATT MTU >=57; iOS conservatively checks both with-response and without-response maximumWriteValueLength (the latter avoids mistaking prepared/long writes for MTU). Watch also must independently enforce negotiated notify/write capacity. If incompatible, fail closed. No stock UUID writes.
- Audio at 200 packets/sec, 54 bytes/packet = **10.8 kB/s per active direction** plus ~10 energy updates/sec on playback. Acknowledged writes allow only one outstanding; if link can't sustain 5 ms frame timing and exceeds 400 ms drift, reset rather than silently drop or submit partial audio. Actual throughput/MTU and speaker buffering are board-port requirements, not established here. Reliable playback may require a future negotiated batching/credit-window protocol if the actual link cannot handle this rate. No pretended support.
- Auth frames (`D`,`A`, version `01`, type): phone HELLO type 1 + C (16-byte secure random challenge); watch type 2 + W (16-byte fresh challenge) + HMAC-SHA256(key, ASCII `DEXOS-AUTH-V1-WATCH` || C || W); phone type 3 + HMAC(key, ASCII `DEXOS-AUTH-V1-PHONE` || C || W); watch ACK type 4 + HMAC(key, ASCII `DEXOS-AUTH-V1-ACK` || C || W). 20/52/36/36 bytes respectively. No NUL terminator. Firmware authenticates phone proof before sending ACK; phone enables data only after validating ACK and ATT acknowledgment of phone proof. Both notification subscriptions must already be confirmed.
- HMAC handshake proves key possession but **does not encrypt or individually authenticate subsequent DX packets**. CRC is corruption detection, not a MAC. The firmware BLE port MUST enforce encrypted authenticated link permissions (incl. notifications), refuse data before handshake and when transport security is lost. CoreBluetooth central APIs do not expose a reliable explicit link encryption check; do not activate this client until the firmware board port has validated secure characteristics and transport. A future protocol with per-frame MAC/AEAD is preferable if BLE link-level security cannot be ensured. Provision keys only via trusted owner-confirmed process; retain in Keychain/secure watch storage; never print them, commit them or derive from predictable hardware ID.

## Integrate in iPhone application
Call from a visible, owner-confirmed selection/pairing screen. Keep both objects strongly owned; coordinator keeps wire weak. Provide your own `DexSpeechProvider` that transcribes **received watch PCM**, calls only an approved backend, synthesizes the response to bounded PCM16LE 16kHz mono, and implements cancellation. Existing `bridge_ios/DexSpeech.swift` exposes `transcribe` and `synthesize` for this path; the plan client is a standalone generic model and not the personal Dot API. No API billing/authorization is attempted by this package.

```swift
let wire = DexBluetooth(loadPairingKey: loadAuthorized32ByteKeyFromKeychain)
let coordinator = DexCoordinator(wire: wire, provider: approvedProvider)
wire.onLink = { [weak coordinator] ready in coordinator?.authenticatedLink(ready) }
wire.onData = { [weak coordinator] data in _ = coordinator?.receive(data) }
wire.onReady = { [weak coordinator] in coordinator?.writeAcknowledged() }
wire.onFault = { message in /* show fault, never log secrets or voice */ }
coordinator.onPhase = { phase in /* update visible app status */ }
wire.start(ownerConfirmedPeripheral: selectedUUID)
```

Integration order: test pure package on Mac; verify end-to-end transcript with known fixture and mock provider; compile real iOS target; owner-approved selection + keys; test encrypted GATT proof/negative cases; 30s real 200 Hz audio capture and playback, corruption/disconnect/cancel including while provider in flight; only then test locked-screen/resume and OS interruptions. No background restoration is enabled here; modern iOS may require AccessorySetupKit for restoration and explicit foreground launch after force-quit. Do not promise screen-locked operation. No `Info.plist` changes in this package; application target requires appropriate Bluetooth, Speech and any justified background capability permissions.
