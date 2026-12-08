// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "restez",
    platforms: [.macOS("26.0")],
    products: [
        .executable(name: "restez", targets: ["restez"]),
        .library(name: "RestezCore", targets: ["RestezCore"])
    ],
    targets: [
        .target(name: "RestezCore", path: "Sources/RestezCore"),
        .executableTarget(
            name: "restez",
            dependencies: ["RestezCore"],
            path: "Sources/restez"
        ),
        // Command line tools ship neither XCTest nor Swift Testing, so the
        // checks are a tiny executable of their own.
        .executableTarget(
            name: "restez-checks",
            dependencies: ["RestezCore"],
            path: "Tests/RestezChecks"
        )
    ]
)
