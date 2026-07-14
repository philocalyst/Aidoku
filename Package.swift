// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Aidoku",
    defaultLocalization: "en",
    platforms: [.macOS(.v12), .iOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", .upToNextMajor(from: "0.9.9")),
        .package(url: "https://github.com/kean/Nuke", .upToNextMajor(from: "13.0.0")),
        .package(url: "https://github.com/Skittyblock/Texture.git", .upToNextMajor(from: "3.1.1")),
        .package(url: "https://github.com/gonzalezreal/swift-markdown-ui", .upToNextMajor(from: "2.4.1")),
        .package(url: "https://github.com/Aidoku/AidokuRunner", branch: "main"),
        .package(url: "https://github.com/kaishin/Gifu.git", .upToNextMajor(from: "3.4.0")),
        .package(url: "https://github.com/siteline/swiftui-introspect", revision: "d2987affc5482a94d94aa730914aa26b124648a6"),
        .package(url: "https://github.com/scinfu/SwiftSoup", .upToNextMajor(from: "2.10.1")),
        .package(url: "https://github.com/Skittyblock/Wasm3", branch: "main")
    ],
    targets: [
        .target(
            name: "Aidoku",
            dependencies: [
                .product(name: "ZIPFoundation", package: "ZIPFoundation"),
                .product(name: "Nuke", package: "Nuke"),
                .product(name: "NukeUI", package: "Nuke"),
                .product(name: "AsyncDisplayKit", package: "Texture"),
                .product(name: "MarkdownUI", package: "swift-markdown-ui"),
                .product(name: "AidokuRunner", package: "AidokuRunner"),
                .product(name: "Gifu", package: "Gifu"),
                .product(name: "SwiftUIIntrospect", package: "swiftui-introspect"),
                .product(name: "SwiftSoup", package: "SwiftSoup"),
                .product(name: "Wasm3", package: "Wasm3")
            ],
            path: "Sources/Aidoku",
            resources: [
                .copy("Shared/Assets.xcassets"),
                .copy("Shared/Localization/InfoPlist.strings"),
                .copy("Shared/Localization/Localizable.strings"),
                .copy("Shared/AppIcon.icon")
            ],
            swiftSettings: [
                .define("CANONICAL_BUILD")
            ]
        ),
        .executableTarget(
            name: "AidokuApp",
            dependencies: [
                .target(name: "Aidoku")
            ],
            path: "Sources/AidokuExec"
        ),
        .executableTarget(
            name: "Aidoku (macOS)",
            dependencies: [
                .product(name: "AidokuRunner", package: "AidokuRunner")
            ],
            path: "Sources/Aidoku_MacOS"
        ),
        .testTarget(
            name: "AidokuTests",
            dependencies: [
                .target(name: "Aidoku")
            ],
            path: "Sources/AidokuTests"
        )
    ]
)
