// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "Dex4Poll", platforms: [.iOS(.v16), .macOS(.v13)],
 products: [.library(name: "Dex4Poll", targets: ["Dex4Poll"])],
 targets: [.target(name: "Dex4Poll"), .testTarget(name: "Dex4PollTests", dependencies: ["Dex4Poll"])])
