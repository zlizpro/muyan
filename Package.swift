// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SlideDeck",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/stackotter/swift-cmark-gfm.git", from: "1.0.2"),
        .package(url: "https://github.com/jpsim/Yams.git", from: "5.0.0"),
    ],
    targets: [
        .target(name: "FSEventsShim"),
        .executableTarget(
            name: "SlideDeck",
            dependencies: [
                "FSEventsShim",
                .product(name: "CMarkGFM", package: "swift-cmark-gfm"),
                .product(name: "Yams", package: "Yams"),
            ]
        ),
        .testTarget(name: "SlideDeckTests", dependencies: ["SlideDeck"]),
    ]
)
