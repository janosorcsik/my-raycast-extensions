// swift-tools-version: 6.0

import PackageDescription

let package = Package(
  name: "iMessage",
  platforms: [
    .macOS(.v15)
  ],
  dependencies: [
    .package(url: "https://github.com/raycast/extensions-swift-tools", from: "1.0.5"),
  ],
  targets: [
    .executableTarget(
      name: "iMessage",
      dependencies: [
        .product(name: "RaycastSwiftMacros", package: "extensions-swift-tools"),
        .product(name: "RaycastSwiftPlugin", package: "extensions-swift-tools"),
        .product(name: "RaycastTypeScriptPlugin", package: "extensions-swift-tools"),
      ],
      path: "Sources"
    )
  ]
)
