import Foundation

/// 统一资源定位：
/// - Xcode 工程（.xcodeproj）：资源直接进主 bundle → 命中 Bundle.main；
/// - Swift Playgrounds（.swiftpm 包）：资源可能平铺进主 bundle，也可能进 SwiftPM 的资源分包
///   （Lvjian_Lvjian.bundle）→ 依次查找，避免依赖 Bundle.module 造成编译差异。
enum ResourceBundle {
    static let bundle: Bundle = {
        if Bundle.main.url(forResource: "cards_v1", withExtension: "json") != nil {
            return Bundle.main
        }
        for name in ["Lvjian_Lvjian.bundle", "Lvjian_Lvjian", "Lvjian.bundle"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "bundle"),
               let b = Bundle(url: url),
               b.url(forResource: "cards_v1", withExtension: "json") != nil {
                return b
            }
        }
        return Bundle.main
    }()
}
