# DexOS iOS loopback proof

A local test app, not an OAuth client. No credentials, OpenAI endpoint, AI request, BLE or firmware communication. No external traffic except the externally chosen system browser opening an explicit 127.0.0.1 URL. Listener uses an ephemeral IPv4 loopback port, cryptographic single-attempt nonce, exact path/host/state, a five-second connection bound and 90-second overall timeout. In-memory status only. The local browser page asks you to deliberately wait and click the callback. Reported success requires actual receipt and logs elapsed time and UIKit application state. An early request is rejected and replay cannot succeed.

Modes:
- System browser: UIApplication.open HTTP localhost, then explicit delayed callback. Optional bounded UIKit background task; expiry cancels rather than forcing background execution.
- Apple's ASWebAuthenticationSession: presents a local HTTP page; no authentication callback matching is requested. Apple supports custom scheme or verified HTTPS callback matchers, not HTTP localhost. This test measures whether the HTTP request independently arrives at the listener. It does NOT prove that Apple intercepts or OpenAI accepts a callback, or that OAuth is available.

Test on a physical iPhone after signing: system browser at 2s, 15s, 45s without extension; repeat with extension; repeat ASWebAuthenticationSession. Record the exact result/app-state. For any consistent failure, stop rather than invent redirect URI or relay tokens. The local test can establish callback feasibility; eligibility, OAuth and real on-device authorization are independent. Simulator XCTest checks strict HTTP parsing only.

Official Apple sources:
- https://developer.apple.com/documentation/authenticationservices/aswebauthenticationsession/callback
- https://developer.apple.com/documentation/network/nwparameters/requiredlocalendpoint
- https://developer.apple.com/documentation/uikit/extending-your-app-s-background-execution-time
- https://developers.openai.com/siwc/token-sharing-open-source/sign-in

Build: command -v xcodegen || brew install xcodegen; xcodegen generate; xcodebuild -project DexLoopbackProof.xcodeproj -scheme DexLoopbackProof -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build.
