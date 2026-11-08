// swift-tools-version: 5.9
import PackageDescription

// The Watch app's pure logic (plan stepping, zone alerts, wire messages) as a package, so it can be unit-tested on the Mac with
// `swift test` (cd ios/SpotterWatch). The Watch app target compiles the same files from `Core/` directly.
let package = Package(
  name: "WatchCore",
  platforms: [.macOS(.v13), .watchOS(.v10), .iOS(.v17)],
  products: [.library(name: "WatchCore", targets: ["WatchCore"])],
  targets: [
    .target(name: "WatchCore", path: "Core"),
    .testTarget(name: "WatchCoreTests", dependencies: ["WatchCore"], path: "Tests/WatchCoreTests"),
  ]
)
