// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "AgentCurtain",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "AgentCurtainCore", targets: ["AgentCurtainCore"]),
        .executable(name: "agent-curtain", targets: ["agent-curtain"]),
        .executable(name: "AgentCurtainGuardian", targets: ["AgentCurtainGuardian"])
    ],
    targets: [
        .target(name: "AgentCurtainCore"),
        .executableTarget(name: "agent-curtain", dependencies: ["AgentCurtainCore"]),
        .executableTarget(name: "AgentCurtainGuardian", dependencies: ["AgentCurtainCore"]),
        .testTarget(name: "AgentCurtainTests", dependencies: ["AgentCurtainCore"])
    ]
)
