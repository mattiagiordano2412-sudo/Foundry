// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "DexLinkBridge", platforms: [.iOS(.v15), .macOS(.v12)],
    products: [.library(name: "DexLinkCore", targets: ["DexLinkCore"]),
               .library(name: "DexLinkBluetooth", targets: ["DexLinkBluetooth"])],
    targets: [.target(name: "DexLinkCore"),
              .target(name: "DexLinkBluetooth", dependencies: ["DexLinkCore"]),
              .testTarget(name: "DexLinkTests", dependencies: ["DexLinkCore", "DexLinkBluetooth"], resources: [.process("Fixtures")])]
)
