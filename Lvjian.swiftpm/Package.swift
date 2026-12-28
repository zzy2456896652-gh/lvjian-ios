// swift-tools-version: 5.9
// 律笺 iPad 原生版 · Swift Playgrounds App 包
// 在 iPad 上用「Swift Playgrounds」打开本文件夹（Lvjian.swiftpm）即可直接点 ▶ 运行。

import PackageDescription
import AppleProductTypes

let package = Package(
    name: "Lvjian",
    platforms: [
        .iOS("17.0")
    ],
    products: [
        .iOSApplication(
            name: "律笺",
            targets: ["Lvjian"],
            displayVersion: "1.3.1",
            bundleVersion: "7",
            appIcon: .placeholder(icon: .pencil),
            accentColor: .presetColor(.red),
            supportedDeviceFamilies: [
                .pad,
                .phone
            ],
            supportedInterfaceOrientations: [
                .portrait,
                .landscapeRight,
                .landscapeLeft,
                .portraitUpsideDown(.when(deviceFamilies: [.pad]))
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "Lvjian",
            path: ".",
            exclude: [
                "Resources/Assets.xcassets"
            ],
            resources: [
                .process("Resources")
            ]
        )
    ]
)
