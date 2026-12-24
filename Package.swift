// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PomodoroBar",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "PomodoroBar", targets: ["PomodoroBar"]),
        .library(name: "PomodoroCore", targets: ["PomodoroCore"])
    ],
    targets: [
        .target(name: "PomodoroCore"),
        .executableTarget(name: "PomodoroBar", dependencies: ["PomodoroCore"]),
        .testTarget(name: "PomodoroCoreTests", dependencies: ["PomodoroCore"])
    ]
)
