// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DeepSeekBar",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "DeepSeekBar",
            path: ".",
            exclude: ["README.md", "Info.plist", "build-and-run.sh", "scripts", "npm", ".github", ".gitignore", ".build", "release-artifacts", "DeepSeek Bar.app", "assets"],
            sources: ["DeepSeekBar.swift"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("WebKit"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
