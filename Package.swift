// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "erwin",
  platforms: [.macOS(.v14)],
  products: [
    .executable(name: "erwin", targets: ["erwin"]),
    .executable(name: "erwind", targets: ["erwind"]),
  ],
  targets: [
    .target(name: "ErwinRuntime"),
    .target(name: "ErwinCore"),
    .target(
      name: "ErwinConfig", dependencies: ["ErwinRuntime", "ErwinCore"],
      resources: [.embedInCode("Sample/erwin.toml")]),
    .target(
      name: "ErwinProtocol",
      dependencies: ["ErwinRuntime", "ErwinCore", "ErwinConfig"]),
    .target(
      name: "ErwinServer",
      dependencies: [
        "ErwinRuntime", "ErwinCore", "ErwinConfig", "ErwinProtocol",
      ]),
    .target(
      name: "ErwinPlatform",
      dependencies: [
        "ErwinRuntime", "ErwinCore", "ErwinConfig", "ErwinProtocol",
        "ErwinServer",
      ]),
    .target(
      name: "ErwinIndicators",
      dependencies: [
        "ErwinRuntime", "ErwinCore", "ErwinConfig", "ErwinProtocol",
      ]),
    .target(
      name: "ErwinClient",
      dependencies: ["ErwinRuntime", "ErwinCore", "ErwinConfig", "ErwinProtocol"]),
    .executableTarget(
      name: "erwind",
      dependencies: [
        "ErwinRuntime", "ErwinCore", "ErwinConfig", "ErwinProtocol",
        "ErwinServer",
        "ErwinPlatform", "ErwinIndicators",
      ]),
    .executableTarget(
      name: "erwin",
      dependencies: ["ErwinRuntime", "ErwinProtocol", "ErwinClient"]),

    // What the server test targets share: the fakes and ManagerHarness.
    .target(
      name: "ErwinTestSupport",
      dependencies: [
        "ErwinRuntime", "ErwinCore", "ErwinConfig", "ErwinProtocol",
        "ErwinServer",
      ],
      path: "Tests/ErwinTestSupport"),

    .testTarget(name: "ErwinRuntimeTests", dependencies: ["ErwinRuntime"]),
    .testTarget(name: "ErwinCoreTests", dependencies: ["ErwinCore"]),
    .testTarget(
      name: "ErwinConfigTests",
      dependencies: ["ErwinRuntime", "ErwinCore", "ErwinConfig"]),
    .testTarget(
      name: "ErwinProtocolTests",
      dependencies: [
        "ErwinRuntime", "ErwinCore", "ErwinConfig", "ErwinProtocol",
      ]),
    .testTarget(
      name: "ErwinServerTests",
      dependencies: [
        "ErwinRuntime", "ErwinCore", "ErwinConfig", "ErwinProtocol",
        "ErwinServer",
        "ErwinClient", "ErwinTestSupport",
      ]),
    .testTarget(
      name: "ErwinScenarioTests",
      dependencies: [
        "ErwinRuntime", "ErwinCore", "ErwinConfig", "ErwinProtocol", "ErwinServer",
        "ErwinClient", "ErwinTestSupport",
      ]),
    .testTarget(
      name: "ErwinPlatformTests",
      dependencies: [
        "ErwinRuntime", "ErwinCore", "ErwinServer", "ErwinPlatform", "ErwinTestSupport",
      ]),
    .testTarget(
      name: "ErwinIndicatorsTests",
      dependencies: [
        "ErwinRuntime", "ErwinCore", "ErwinConfig", "ErwinProtocol",
        "ErwinIndicators",
      ]),
    .testTarget(
      name: "ErwinClientTests",
      dependencies: [
        "ErwinRuntime", "ErwinCore", "ErwinProtocol", "ErwinClient",
      ]),
  ]
)
