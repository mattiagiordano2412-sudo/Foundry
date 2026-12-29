// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "Dex3Phone", platforms: [.iOS(.v16)],
 products: [.library(name: "Dex3Phone", targets: ["DexLinkBluetooth"])],
 targets: [.target(name: "CDexVoice"), .target(name: "DexLinkBluetooth", dependencies: ["CDexVoice"]),
 .testTarget(name: "DexLinkBluetoothTests", dependencies: ["DexLinkBluetooth", "CDexVoice"], resources: [.copy("fixture.json"), .copy("batch.json")])])
