// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "AgentCurtain",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "AgentCurtainCore", targets: ["AgentCurtainCore"]),
        .executable(name: "agent-curtain", targets: ["agent-curtain"]),
        .executable(name: "agent-curtain-clamshell-helper", targets: ["ClamshellHelper"]),
        .executable(name: "AgentCurtain", targets: ["AgentCurtainApp"])
    ],
    targets: [
        .target(name: "LidCore"),
        .executableTarget(name: "ClamshellHelper", dependencies: ["LidCore"]),
        .target(name: "AgentCurtainCore", dependencies: ["LidCore"], linkerSettings: [.linkedLibrary("sqlite3")]),
        .executableTarget(name: "agent-curtain", dependencies: ["AgentCurtainCore"]),
        .target(name: "CurtainArt", dependencies: ["AgentCurtainCore"]),
        .executableTarget(name: "AgentCurtainApp", dependencies: ["AgentCurtainCore", "CurtainArt", "LidCore"]),
        .testTarget(name: "AgentCurtainTests", dependencies: ["AgentCurtainCore", "CurtainArt", "LidCore"])
    ]
)
