// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "AgentCurtain",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "AgentCurtainCore", targets: ["AgentCurtainCore"]),
        .executable(name: "agent-curtain", targets: ["agent-curtain"]),
        .executable(name: "AgentCurtain", targets: ["AgentCurtainApp"])
    ],
    targets: [
        .target(name: "AgentCurtainCore"),
        .executableTarget(name: "agent-curtain", dependencies: ["AgentCurtainCore"]),
        .target(name: "CurtainArt", dependencies: ["AgentCurtainCore"]),
        .executableTarget(name: "AgentCurtainApp", dependencies: ["AgentCurtainCore", "CurtainArt"]),
        .testTarget(name: "AgentCurtainTests", dependencies: ["AgentCurtainCore", "CurtainArt"])
    ]
)
