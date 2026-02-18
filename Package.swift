// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "FETAppPackages",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v17),
        .macOS(.v13)
    ],
    products: [
        .library(name: "DeviceKit", targets: ["DeviceKit"]),
        .library(name: "StreamKit", targets: ["StreamKit"]),
        .library(name: "Domain", targets: ["Domain"]),
        .library(name: "Persistence", targets: ["Persistence"]),
        .library(name: "ChartsUI", targets: ["ChartsUI"]),
        .library(name: "Reports", targets: ["Reports"]),
        .library(name: "AppUI", targets: ["AppUI"])        
    ],
    targets: [
        .target(name: "DeviceKit", dependencies: ["Domain"]),
        .testTarget(name: "DeviceKitTests", dependencies: ["DeviceKit"]),

        .target(name: "StreamKit", dependencies: ["Domain"]),
        .testTarget(name: "StreamKitTests", dependencies: ["StreamKit"]),

        .target(name: "Domain", dependencies: []),
        .testTarget(name: "DomainTests", dependencies: ["Domain"]),

        .target(name: "Persistence", dependencies: ["Domain"]),
        .testTarget(name: "PersistenceTests", dependencies: ["Persistence"]),

        .target(name: "ChartsUI", dependencies: ["Domain", "StreamKit"]),
        .testTarget(name: "ChartsUITests", dependencies: ["ChartsUI"]),

        .target(name: "Reports", dependencies: ["ChartsUI", "Domain"]),
        .testTarget(name: "ReportsTests", dependencies: ["Reports"]),

        .target(name: "AppUI", dependencies: ["DeviceKit", "StreamKit", "Domain", "Persistence", "ChartsUI", "Reports"]) ,
        .testTarget(name: "AppUITests", dependencies: ["AppUI"])        
    ]
)
