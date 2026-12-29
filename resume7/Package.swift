// swift-tools-version: 5.9
import PackageDescription
let package=Package(name:"Dex7Resume",platforms:[.iOS(.v16),.macOS(.v13)],
 products:[.library(name:"Dex7Resume",targets:["Dex7Resume"])],
 targets:[.target(name:"Dex7Resume"),.testTarget(name:"Dex7ResumeTests",dependencies:["Dex7Resume"])])
