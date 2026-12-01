// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "hash-table",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [

        .library(
            name: "Hash Table Primitive",
            targets: ["Hash Table Primitive"]
        ),
        .library(
            name: "Hash Table",
            targets: ["Hash Table"]
        ),

        .library(
            name: "Hash Indexed Primitive",
            targets: ["Hash Indexed Primitive"]
        ),

        .library(
            name: "Hash Table Test Support",
            targets: ["Hash Table Test Support"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/store",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/index",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/property",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/ownership",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/ordinal",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/affine",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/cardinal",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/finite",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/buffer",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/buffer-slots",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/buffer-linear",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/storage",
            branch: "main",
            traits: ["Generational", "Memory"]
        ),
        .package(
            url: "https://github.com/rule-codes/memory-allocation",
            branch: "main",
            traits: ["MemorySmall", "MemoryAllocatorArena", "MemoryInline"]
        ),
        .package(
            url: "https://github.com/rule-codes/memory",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/tagged",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/cyclic", branch: "main", traits: ["Index", "Tagged"]),
    ],
    targets: [

        .target(
            name: "Hash Table Primitive",
            dependencies: [
                .product(name: "Standard Library Extensions Span", package: "standard-library-extensions"),
                .product(name: "Ownership", package: "ownership"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Ordinal", package: "ordinal"),
                .product(name: "Store", package: "store"),
                .product(name: "Index", package: "index"),
                .product(name: "Property", package: "property"),
                .product(
                    name: "Affine",
                    package: "affine"
                ),
                .product(name: "Finite", package: "finite"),
                .product(name: "Buffer", package: "buffer"),
                .product(name: "Buffer Slots", package: "buffer-slots"),
                .product(
                    name: "Buffer Linear Primitive",
                    package: "buffer-linear"
                ),
                .product(name: "Storage", package: "storage"),
                .product(name: "Memory", package: "memory"),
                .product(
                    name: "Memory Allocator",
                    package: "memory-allocation"
                ),
                .product(
                    name: "Memory Allocator Protocol",
                    package: "memory-allocation"
                ),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Cyclic", package: "cyclic"),
                .product(name: "Memory Small", package: "memory-allocation"),
            ]
        ),

        .target(
            name: "Hash Indexed Primitive",
            dependencies: [
                .product(name: "Buffer", package: "buffer"),
                .product(name: "Ownership", package: "ownership"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Ordinal", package: "ordinal"),
                .product(name: "Store", package: "store"),
                .target(name: "Hash Table Primitive"),
                .product(name: "Storage", package: "storage"),
                .product(
                    name: "Buffer Linear Primitive",
                    package: "buffer-linear"
                ),
                .product(
                    name: "Buffer Linear",
                    package: "buffer-linear"
                ),
                .product(name: "Memory", package: "memory"),
                .product(
                    name: "Memory Allocator",
                    package: "memory-allocation"
                ),
                .product(
                    name: "Memory Allocator Protocol",
                    package: "memory-allocation"
                ),
                .product(name: "Index", package: "index"),
                .product(name: "Tagged", package: "tagged"),
                .product(
                    name: "Affine",
                    package: "affine"
                ),
                .product(name: "Memory Small", package: "memory-allocation"),
            ]
        ),

        .target(
            name: "Hash Table",
            dependencies: [
                .product(name: "Ownership", package: "ownership"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Ordinal", package: "ordinal"),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Index", package: "index"),
                .product(name: "Store", package: "store"),
                .target(name: "Hash Table Primitive"),
                .target(name: "Hash Indexed Primitive"),
            ]
        ),

        .target(
            name: "Hash Table Test Support",
            dependencies: [
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Ownership", package: "ownership"),
                .product(name: "Ordinal", package: "ordinal"),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Store", package: "store"),
                .target(name: "Hash Table"),
                .product(name: "Buffer", package: "buffer"),
                .product(
                    name: "Buffer Linear Primitive",
                    package: "buffer-linear"
                ),
                .product(name: "Index", package: "index"),
                .product(name: "Storage", package: "storage"),
                .product(name: "Memory", package: "memory"),
                .product(
                    name: "Memory Allocator",
                    package: "memory-allocation"
                ),
                .product(name: "Memory Small", package: "memory-allocation"),
            ],
            path: "Tests/Support"
        ),

        .testTarget(
            name: "Hash Table Primitive Tests",
            dependencies: [
                .product(name: "Ownership", package: "ownership"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Ordinal", package: "ordinal"),
                .product(name: "Store", package: "store"),
                .target(name: "Hash Table"),
                .target(name: "Hash Table Test Support"),
                .product(name: "Buffer", package: "buffer"),
                .product(name: "Buffer Test Support", package: "buffer"),
                .product(
                    name: "Buffer Linear Primitive",
                    package: "buffer-linear"
                ),
                .product(name: "Storage", package: "storage"),
                .product(name: "Memory", package: "memory"),
                .product(
                    name: "Memory Allocator",
                    package: "memory-allocation"
                ),
                .product(name: "Index", package: "index"),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Memory Small", package: "memory-allocation"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
