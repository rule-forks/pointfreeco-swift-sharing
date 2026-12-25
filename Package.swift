// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "pointfreeco-swift-sharing",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(
            name: "Sharing",
            targets: ["Sharing"]
        )
    ],
    traits: [
        .default(enabledTraits: ["CustomDump", "IdentifiedCollections"]),
        .trait(
            name: "CasePaths",
            description: "Derive Shared cases from Shared enums using CasePaths"
        ),
        .trait(
            name: "CustomDump",
            description: "Pretty-print and diff Sharing's data types using CustomDump"
        ),
        .trait(
            name: "IdentifiedCollections",
            description: "Derive Shared elements from Shared collections using IdentifiedCollections"
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/lock", branch: "main"),
        .package(url: "https://github.com/rule-forks/pointfreeco-combine-schedulers", branch: "main"),
        .package(url: "https://github.com/rule-forks/pointfreeco-swift-case-paths", branch: "main"),
        .package(url: "https://github.com/rule-forks/pointfreeco-swift-concurrency-extras", branch: "main"),
        .package(url: "https://github.com/rule-forks/pointfreeco-swift-custom-dump", branch: "main"),
        .package(url: "https://github.com/rule-forks/pointfreeco-swift-dependencies", branch: "main"),
        .package(url: "https://github.com/rule-forks/pointfreeco-swift-identified-collections", branch: "main"),
        .package(url: "https://github.com/rule-forks/pointfreeco-swift-issue-reporting", branch: "main"),
        .package(url: "https://github.com/rule-forks/pointfreeco-swift-perception", branch: "main"),
    ],
    targets: [
        .target(
            name: "Sharing",
            dependencies: [
                .target(name: "Sharing1"),
                .target(name: "Sharing2"),
                .product(
                    name: "CasePaths",
                    package: "pointfreeco-swift-case-paths",
                    condition: .when(
                        traits: ["CasePaths"]
                    )
                ),
                .product(name: "ConcurrencyExtras", package: "pointfreeco-swift-concurrency-extras"),
                .product(
                    name: "CustomDump",
                    package: "pointfreeco-swift-custom-dump",
                    condition: .when(
                        traits: ["CustomDump"]
                    )
                ),
                .product(name: "Dependencies", package: "pointfreeco-swift-dependencies"),
                .product(
                    name: "IdentifiedCollections",
                    package: "pointfreeco-swift-identified-collections",
                    condition: .when(
                        traits: ["IdentifiedCollections"]
                    )
                ),
                .product(name: "IssueReporting", package: "pointfreeco-swift-issue-reporting"),
                .product(name: "Lock", package: "lock"),
                .product(name: "PerceptionCore", package: "pointfreeco-swift-perception"),
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        ),
        .testTarget(
            name: "SharingTests",
            dependencies: [
                .target(name: "Sharing"),
                .product(
                    name: "CasePaths",
                    package: "pointfreeco-swift-case-paths",
                    condition: .when(
                        traits: ["CasePaths"]
                    )
                ),
                .product(name: "CombineSchedulers", package: "pointfreeco-combine-schedulers"),
                .product(name: "CustomDump", package: "pointfreeco-swift-custom-dump"),
                .product(name: "DependenciesTestSupport", package: "pointfreeco-swift-dependencies"),
            ],
            exclude: ["Sharing.xctestplan"]
        ),
        .target(
            name: "Sharing1",
            path: "Sources/VersionMarkerModules/Sharing1"
        ),
        .target(
            name: "Sharing2",
            path: "Sources/VersionMarkerModules/Sharing2"
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets {
    target.swiftSettings = target.swiftSettings ?? []
    target.swiftSettings?.append(contentsOf: [
        .enableUpcomingFeature("ExistentialAny"),
        .enableUpcomingFeature("ImmutableWeakCaptures"),
        .enableUpcomingFeature("InferIsolatedConformances"),
        .enableUpcomingFeature("InternalImportsByDefault"),
        .enableUpcomingFeature("MemberImportVisibility"),
        .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    ])
}
