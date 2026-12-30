# USO3: three-participant transport experiment

**A source-only experiment, not an enabled multiplayer feature.** Inspired by the R11 experimental USO2 LAN room relay, this separate protocol intentionally carries only a 32-bit synthetic sample marker and JOIN/BYE events. No game state, poses, assets, renderer integration, executable signing, matchmaking or production code changes.

## Reproduce

Run `./verify-uso3.sh` (C11 compiler, OpenSSL libcrypto on Linux or CommonCrypto on Apple). The test binds three participant UDP sockets to independently allocated ports on loopback. A fourth socket is the host router (the host's local participant is one of the three players). A temporary attacker socket is used only for negative tests. The test exchanges 300 samples with exactly 600 verified recipient deliveries; JOIN/BYE and rejection tests are additional. Time is injected as deterministic monotonic test values; waiting 2 real seconds is unnecessary.

## Protocol

72 bytes, network byte order, all header bytes covered by full HMAC-SHA-256.

| Offset | Bytes | Contents |
| --- | ---: | --- |
| 0 | 4 | ASCII USO3 |
| 4 | 1 | Version 3 |
| 5 | 1 | JOIN=1, SAMPLE=2, BYE=3 |
| 6 | 1 | Origin slot 0–2 |
| 7 | 1 | Target 255 for upstream; 0–2 for recipient-specific fan-out |
| 8 | 16 | Random nonzero room/session identifier |
| 24 | 8 | Strictly increasing nonzero unsigned sequence, never wraps |
| 32 | 4 | Synthetic sample (0 on JOIN/BYE) |
| 36 | 4 | Reserved zero |
| 40 | 32 | HMAC-SHA-256 |

The host starts with three fixed, distinct participant IPv4 address/port pairs and independent 256-bit secret keys. Provision each slot's key privately; only the trusted host has all keys. No shared group key or packet-provided endpoint. The host checks real datagram origin, room/version/length, HMAC, target direction, per-slot monotonic sequence and liveness. It requires JOIN before samples, expires a member after 2 seconds of accepted inactivity, handles BYE, and retains sequence high-water across rejoin. It generates at most two recipient-specific HMACs using the recipient keys. Receiver accepts traffic only from provisioned host address/port, directed to its slot, within its local room lifetime and newer per independent remote origin. No authenticated packet may extend the configured hard room lifetime. Fresh keys and room ID are mandatory on each new session; reset only on new session.

USO2 is not modified, and USO3 is deliberately incompatible on the wire. There is no automatic negotiation or downgrade.

## Limits

This validates a synthetic message router and receiver over actual local UDP sockets, not actual three-player online play. HMAC authenticates integrity but does not encrypt data or guarantee sender identity against a malicious trusted host; private slot keys and endpoint trust depend on a future secure pairing mechanism. Endpoint pinning is not full anti-spoof protection against an on-path attacker. Strict high-water replay policy discards reordered packets. No NAT traversal, peer discovery, network matchmaking, remote-device tests, packet-loss recovery, latency/load measurement, renderer, animation, game replication, world/mission synchronization, late-join roster snapshot, input authority, reconciliation or session UI. Timeout prevents forwarding to inactive participants but does not implement expiry notifications or reconnect migration. Fixed IP/port is not stable across actual mobile reconnects. A client cannot establish a trusted fresh room by itself. Existing production Duo remains two-player only.

No binaries are distributed; the verifier uses a temporary executable and deletes it.
