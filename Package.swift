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
        .target(name: "PomodoroUI", dependencies: ["PomodoroCore"]),
        .executableTarget(name: "PomodoroBar", dependencies: ["PomodoroCore", "PomodoroUI"]),
        .executableTarget(name: "LoginItemCheck", dependencies: ["PomodoroCore", "PomodoroUI"]),
        .executableTarget(name: "LanguageCheck", dependencies: ["PomodoroCore"]),
        .executableTarget(name: "SpeedCheck", dependencies: ["PomodoroCore", "PomodoroUI"]),
        .executableTarget(name: "AppWindowCheck", dependencies: ["PomodoroCore"]),
        .target(name: "ScreenText"),
        .executableTarget(name: "ReadText", dependencies: ["ScreenText"]),
        .testTarget(name: "PomodoroCoreTests", dependencies: ["PomodoroCore"]),
        .testTarget(name: "PomodoroUITests", dependencies: ["PomodoroCore", "PomodoroUI", "ScreenText"])
    ]
)
