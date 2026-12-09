import ProjectDescription

let appVersion = "2026.4"
// Baseline only — must be numeric (CFBundleVersion can't be "dev"). The release
// lane overrides this per build via CURRENT_PROJECT_VERSION (see fastlane/Fastfile).
let appBuildNumber = "1"
let uiTestVersion = "1.0"
let uiTestBuildNumber = "1"

let developmentTeam = "HU85FER47E"
let swiftVersion = "6.0"

let appBundleId = "io.kilian.MensaDresden"
let watchBundleId = "\(appBundleId).watchkitapp"
let widgetsBundleId = "\(appBundleId).widgets"

let appDeploymentTarget = "18.0"
let watchDeploymentTarget = "10.0"

let sharedSettings: SettingsDictionary = [
  "DEVELOPMENT_TEAM": .string(developmentTeam),
  "SWIFT_VERSION": .string(swiftVersion),
  // Lets Xcode add the strings used in code to the String Catalogs.
  "SWIFT_EMIT_LOC_STRINGS": "YES",
  "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
  "SWIFT_APPROACHABLE_CONCURRENCY": "YES",
]

let appSettings = sharedSettings.merging([
  "ASSETCATALOG_COMPILER_APPICON_NAME": "Icon",
  "ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS": "YES",
  "CURRENT_PROJECT_VERSION": .string(appBuildNumber),
  "IPHONEOS_DEPLOYMENT_TARGET": .string(appDeploymentTarget),
  "LD_RUNPATH_SEARCH_PATHS": [
    "$(inherited)",
    "@executable_path/Frameworks",
  ],
  "MARKETING_VERSION": .string(appVersion),
  "PRODUCT_BUNDLE_IDENTIFIER": .string(appBundleId),
  "PRODUCT_NAME": "Mensa Dresden",
  "SUPPORTS_MACCATALYST": "NO",
  "TARGETED_DEVICE_FAMILY": "1,2",
]) { _, new in new }

let watchSettings = sharedSettings.merging([
  "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
  "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
  "CURRENT_PROJECT_VERSION": .string(appBuildNumber),
  "MARKETING_VERSION": .string(appVersion),
  "PRODUCT_BUNDLE_IDENTIFIER": .string(watchBundleId),
  "PRODUCT_NAME": "MensaDD",
  "SDKROOT": "watchos",
  "SKIP_INSTALL": "YES",
  "TARGETED_DEVICE_FAMILY": "4",
  "WATCHOS_DEPLOYMENT_TARGET": .string(watchDeploymentTarget),
]) { _, new in new }

let widgetsSettings = sharedSettings.merging([
  "CURRENT_PROJECT_VERSION": .string(appBuildNumber),
  "MARKETING_VERSION": .string(appVersion),
  "PRODUCT_BUNDLE_IDENTIFIER": .string(widgetsBundleId),
  "TARGETED_DEVICE_FAMILY": "1,2",
]) { _, new in new }

let uiTestSettings = sharedSettings.merging([
  "CURRENT_PROJECT_VERSION": .string(uiTestBuildNumber),
  "IPHONEOS_DEPLOYMENT_TARGET": .string(appDeploymentTarget),
  "MARKETING_VERSION": .string(uiTestVersion),
  // XCTestCase's initializers are nonisolated, so a main actor test class can't inherit them.
  "SWIFT_DEFAULT_ACTOR_ISOLATION": "nonisolated",
  "SWIFT_EMIT_LOC_STRINGS": "NO",
  "TARGETED_DEVICE_FAMILY": "1,2",
]) { _, new in new }

/// Packages the code in MensaCore/Common/ uses, which every target compiling it has to link.
let commonDependencies: [TargetDependency] = [
  .package(product: "EmealKit"),
  .package(product: "KeychainAccess"),
]

/// Packages the code in all of MensaCore/ uses.
let coreDependencies: [TargetDependency] =
  commonDependencies + [
    .package(product: "TelemetryDeck")
  ]

let project = Project(
  name: "MensaDresden",
  organizationName: "Kilian Koeltzsch",
  options: .options(
    automaticSchemesOptions: .disabled,
    // Tuist derives regions from .lproj folders, which the String Catalogs replace.
    defaultKnownRegions: [
      "en", "ar", "cs", "de", "es", "fr", "it", "ja", "ko", "pl", "pt", "ru", "tr", "zh-Hans",
    ]
  ),
  packages: [
    .remote(
      url: "https://github.com/TelemetryDeck/SwiftSDK",
      requirement: .upToNextMajor(from: "2.14.2")),
    .remote(
      url: "https://github.com/brightdigit/SyndiKit.git", requirement: .upToNextMajor(from: "0.2.0")
    ),
    .remote(
      url: "https://github.com/MaxHaertwig/SwiftyHolidays",
      requirement: .upToNextMajor(from: "1.0.0")),
    .remote(
      url: "https://github.com/kishikawakatsumi/KeychainAccess.git",
      requirement: .upToNextMajor(from: "4.2.2")),
    .remote(
      url: "https://github.com/kiliankoe/EmealKit.git", requirement: .upToNextMajor(from: "0.14.0")),
  ],
  settings: .settings(
    base: [
      "DEVELOPMENT_TEAM": .string(developmentTeam)
    ],
    defaultSettings: .recommended
  ),
  targets: [
    .target(
      name: "MensaDresden",
      destinations: .iOS,
      product: .app,
      bundleId: appBundleId,
      deploymentTargets: .iOS(appDeploymentTarget),
      infoPlist: .file(path: "MensaDresden/Info.plist"),
      sources: ["MensaDresden/**/*.swift", "MensaCore/**/*.swift"],
      resources: [
        "MensaDresden/Assets.xcassets",
        "MensaDresden/Icon.icon",
        "MensaDresden/Base.lproj/LaunchScreen.storyboard",
        "MensaDresden/InfoPlist.xcstrings",
        "MensaDresden/AppShortcuts.xcstrings",
        "MensaCore/Localizable.xcstrings",
        "MensaCore/PrivacyInfo.xcprivacy",
        .folderReference(path: "MensaDresden/Resources/FixtureMealImages"),
      ],
      entitlements: .file(path: "MensaDresden/Mensa Dresden.entitlements"),
      dependencies: [
        .target(name: "MensaDresdenWatch"),
        .target(name: "MensaWidgets"),
        .package(product: "SwiftyHolidays"),
        .package(product: "SyndiKit"),
      ] + coreDependencies,
      settings: .settings(base: appSettings)
    ),
    .target(
      name: "MensaDresdenWatch",
      destinations: [.appleWatch],
      product: .app,
      bundleId: watchBundleId,
      deploymentTargets: .watchOS(watchDeploymentTarget),
      infoPlist: .extendingDefault(with: [
        // Versions must match the companion app; reference the same build
        // settings instead of Tuist's literal "1.0"/"1" defaults.
        "CFBundleShortVersionString": .string("$(MARKETING_VERSION)"),
        "CFBundleVersion": .string("$(CURRENT_PROJECT_VERSION)"),
        // Single-target watchOS app (no separate WatchKit extension).
        "WKApplication": .boolean(true),
        "WKCompanionAppBundleIdentifier": .string(appBundleId),
        "WKRunsIndependentlyOfCompanionApp": .boolean(true),
      ]),
      sources: [
        "MensaDresdenWatch/**/*.swift",
        "MensaCore/**/*.swift",
      ],
      resources: [
        "MensaDresdenWatch/Assets.xcassets",
        "MensaCore/Localizable.xcstrings",
        "MensaCore/PrivacyInfo.xcprivacy",
        .folderReference(path: "MensaDresden/Resources/FixtureMealImages"),
      ],
      entitlements: .file(path: "MensaDresdenWatch/MensaDresdenWatch.entitlements"),
      dependencies: [
        .package(product: "SwiftyHolidays")
      ] + coreDependencies,
      settings: .settings(base: watchSettings)
    ),
    .target(
      name: "MensaWidgets",
      destinations: .iOS,
      product: .appExtension,
      bundleId: widgetsBundleId,
      deploymentTargets: .iOS(appDeploymentTarget),
      infoPlist: .extendingDefault(with: [
        "CFBundleDisplayName": .string("Mensa Dresden"),
        "CFBundleShortVersionString": .string("$(MARKETING_VERSION)"),
        "CFBundleVersion": .string("$(CURRENT_PROJECT_VERSION)"),
        "NSExtension": .dictionary([
          "NSExtensionPointIdentifier": .string("com.apple.widgetkit-extension")
        ]),
      ]),
      sources: [
        "MensaWidgets/**/*.swift",
        "MensaCore/Common/**/*.swift",
      ],
      resources: [
        "MensaCore/Localizable.xcstrings",
        "MensaCore/PrivacyInfo.xcprivacy",
      ],
      entitlements: .file(path: "MensaWidgets/MensaWidgets.entitlements"),
      dependencies: commonDependencies,
      settings: .settings(base: widgetsSettings)
    ),
    .target(
      name: "MensaDresdenTests",
      destinations: .iOS,
      product: .unitTests,
      bundleId: "io.kilian.MensaDresden.Tests",
      deploymentTargets: .iOS(appDeploymentTarget),
      infoPlist: .default,
      // Compiles the shared code directly instead of hosting the app, so tests run without launching it.
      sources: [
        "MensaDresdenTests/**/*.swift",
        "MensaCore/**/*.swift",
        "MensaWidgets/Shared/**/*.swift",
      ],
      dependencies: coreDependencies,
      settings: .settings(base: sharedSettings)
    ),
    .target(
      name: "UITests",
      destinations: .iOS,
      product: .uiTests,
      bundleId: "io.kilian.MensaDresden.UITests",
      deploymentTargets: .iOS(appDeploymentTarget),
      infoPlist: .default,
      sources: [
        "UITests/UITests.swift",
        "UITests/AdaptiveLayoutTests.swift",
        "UITests/App+Interaction.swift",
      ],
      dependencies: [
        .target(name: "MensaDresden")
      ],
      settings: .settings(base: uiTestSettings)
    ),
    .target(
      name: "Screenshots",
      destinations: .iOS,
      product: .uiTests,
      bundleId: "io.kilian.MensaDresden.Screenshots",
      deploymentTargets: .iOS(appDeploymentTarget),
      infoPlist: .default,
      sources: [
        "Screenshots/Screenshots.swift",
        "SnapshotHelper.swift",
        "UITests/App+Interaction.swift",
      ],
      dependencies: [
        .target(name: "MensaDresden")
      ],
      settings: .settings(base: uiTestSettings)
    ),
    .target(
      name: "WatchScreenshots",
      destinations: [.appleWatch],
      product: .uiTests,
      bundleId: "io.kilian.MensaDresden.WatchScreenshots",
      deploymentTargets: .watchOS(watchDeploymentTarget),
      infoPlist: .default,
      sources: [
        "WatchScreenshots/WatchScreenshots.swift",
        "SnapshotHelper.swift",
      ],
      dependencies: [
        .target(name: "MensaDresdenWatch")
      ],
      settings: .settings(
        base: uiTestSettings.merging(["TARGETED_DEVICE_FAMILY": "4"]) { _, new in new })
    ),
  ],
  schemes: [
    .scheme(
      name: "MensaDresden",
      shared: true,
      buildAction: .buildAction(targets: ["MensaDresden"]),
      testAction: .targets(
        [
          .testableTarget(target: "MensaDresdenTests"),
          .testableTarget(target: "UITests"),
        ],
        options: .options(language: "de", coverage: true, codeCoverageTargets: ["MensaDresden"])
      ),
      runAction: .runAction(
        executable: "MensaDresden",
        options: .options(language: "de")
      ),
      archiveAction: .archiveAction(configuration: .release),
      profileAction: .profileAction(configuration: .release, executable: "MensaDresden"),
      analyzeAction: .analyzeAction(configuration: .debug)
    ),
    .scheme(
      name: "Screenshots",
      shared: true,
      buildAction: .buildAction(targets: ["Screenshots"]),
      testAction: .targets([
        .testableTarget(target: "Screenshots")
      ]),
      archiveAction: .archiveAction(configuration: .release),
      profileAction: .profileAction(configuration: .release, executable: "Screenshots"),
      analyzeAction: .analyzeAction(configuration: .debug)
    ),
    .scheme(
      name: "WatchScreenshots",
      shared: true,
      buildAction: .buildAction(targets: ["WatchScreenshots"]),
      testAction: .targets([
        .testableTarget(target: "WatchScreenshots")
      ])
    ),
  ],
  resourceSynthesizers: []
)
