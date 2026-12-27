// swift-tools-version:5.9
import PackageDescription

// The Watch app's logic on its own, so it can be tested on the Mac: cd ios/SpotterWatchApp && swift test
let package = Package(
  name: "WatchCore",
  platforms: [.macOS(.v13), .watchOS(.v10)],
  targets: [
    .target(name: "WatchCore", path: "Core"),
    .testTarget(name: "WatchCoreTests", dependencies: ["WatchCore"], path: "Tests/WatchCoreTests"),
  ]
)
