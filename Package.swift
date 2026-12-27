// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "claudemonit",
  platforms: [.macOS(.v14)],
  targets: [
    .executableTarget(name: "claudemonit", dependencies: ["ClaudemonitCore"]),
    .target(name: "ClaudemonitCore"),
    .testTarget(name: "ClaudemonitCoreTests", dependencies: ["ClaudemonitCore"]),
  ]
)
