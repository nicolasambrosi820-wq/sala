// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SalaCore",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [.library(name: "SalaCore", targets: ["SalaCore"])],
    targets: [
        .target(name: "SalaCore", path: ".", exclude: ["Tests", "Verification", "README.md"],
                sources: ["SweepDSP.swift", "CalibrationParser.swift", "RoomImportValidator.swift", "KnockClassifier.swift"]),
        .testTarget(name: "SalaCoreTests", dependencies: ["SalaCore"], path: "Tests",
                    resources: [.copy("Fixtures")])
    ]
)
