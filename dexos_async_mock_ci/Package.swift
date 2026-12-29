// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "DexAsyncRelay", platforms: [.iOS(.v16), .macOS(.v12)], products: [.library(name: "DexAsyncRelay", targets: ["DexAsyncRelay"])], targets: [.target(name: "DexAsyncRelay"), .testTarget(name: "DexAsyncRelayTests", dependencies: ["DexAsyncRelay"])])
