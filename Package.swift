// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "Dex5Poll", platforms: [.iOS(.v16), .macOS(.v13)],
 products: [.library(name: "Dex5Poll", targets: ["Dex5Poll"])],
 targets: [.target(name: "Dex5Poll"), .testTarget(name: "Dex5PollTests", dependencies: ["Dex5Poll"])])
