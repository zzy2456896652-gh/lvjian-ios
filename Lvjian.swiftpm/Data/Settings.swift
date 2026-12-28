import Foundation

/// 百度网盘连接状态（界面展示用）。
struct BaiduSession: Equatable {
    var authorized: Bool = false
    var userName: String = ""
    var lastSyncMs: Int = 0
}

/// 百度网盘授权信息（仅存在本机应用私有 UserDefaults 中，不上传、不写日志）。
struct BaiduAuth: Equatable {
    var accessToken: String
    var refreshToken: String
    var expiresAtMs: Int
    var userName: String
}

struct ContentError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

/// 轻量设置：主题模式、每组张数、减少动画与百度网盘授权（与安卓版 DataStore 字段对应）。
final class Settings {
    private let d = UserDefaults.standard

    private enum Keys {
        static let themeMode = "themeMode"
        static let groupSize = "groupSize"
        static let reduceMotion = "reduceMotion"
        static let baiduAccessToken = "baiduAccessToken"
        static let baiduRefreshToken = "baiduRefreshToken"
        static let baiduExpiresAt = "baiduExpiresAt"
        static let baiduUserName = "baiduUserName"
        static let baiduLastSync = "baiduLastSync"
        static let baiduAutoSync = "baiduAutoSync"
        static let zeroUi = "zeroUi"
        static let ttsEnabled = "ttsEnabled"
    }

    /// 首次安装默认白天；手动切换后锁定并持久化。
    var themeMode: ThemeMode {
        get { ThemeMode.fromKey(d.string(forKey: Keys.themeMode)) }
        set { d.set(newValue.key, forKey: Keys.themeMode) }
    }

    var groupSize: Int {
        get {
            let n = d.object(forKey: Keys.groupSize) as? Int ?? 15
            return [10, 15, 20].contains(n) ? n : 15
        }
        set { d.set(min(max(newValue, 10), 20), forKey: Keys.groupSize) }
    }

    var reduceMotion: Bool {
        get { d.bool(forKey: Keys.reduceMotion) }
        set { d.set(newValue, forKey: Keys.reduceMotion) }
    }

    var baiduSession: BaiduSession {
        let token = d.string(forKey: Keys.baiduAccessToken) ?? ""
        return BaiduSession(
            authorized: !token.isEmpty,
            userName: d.string(forKey: Keys.baiduUserName) ?? "",
            lastSyncMs: d.integer(forKey: Keys.baiduLastSync)
        )
    }

    func baiduAuth() -> BaiduAuth? {
        guard let token = d.string(forKey: Keys.baiduAccessToken), !token.isEmpty else { return nil }
        return BaiduAuth(
            accessToken: token,
            refreshToken: d.string(forKey: Keys.baiduRefreshToken) ?? "",
            expiresAtMs: d.integer(forKey: Keys.baiduExpiresAt),
            userName: d.string(forKey: Keys.baiduUserName) ?? ""
        )
    }

    func saveBaiduAuth(accessToken: String, refreshToken: String, expiresAtMs: Int, userName: String) {
        d.set(accessToken, forKey: Keys.baiduAccessToken)
        d.set(refreshToken, forKey: Keys.baiduRefreshToken)
        d.set(expiresAtMs, forKey: Keys.baiduExpiresAt)
        d.set(userName, forKey: Keys.baiduUserName)
    }

    func saveBaiduTokens(accessToken: String, refreshToken: String, expiresAtMs: Int) {
        d.set(accessToken, forKey: Keys.baiduAccessToken)
        d.set(refreshToken, forKey: Keys.baiduRefreshToken)
        d.set(expiresAtMs, forKey: Keys.baiduExpiresAt)
    }

    func setBaiduLastSync(_ ms: Int) {
        d.set(ms, forKey: Keys.baiduLastSync)
    }

    /// 自动同步（默认开启）：打开 App 自动拉取、学习后自动上传。
    var baiduAutoSync: Bool {
        get {
            if d.object(forKey: Keys.baiduAutoSync) == nil { return true }
            return d.bool(forKey: Keys.baiduAutoSync)
        }
        set { d.set(newValue, forKey: Keys.baiduAutoSync) }
    }

    /// 零界面模式（默认开启）：打开即入背卡、只有内容没有按钮；关闭回到经典界面。
    var zeroUi: Bool {
        get {
            if d.object(forKey: Keys.zeroUi) == nil { return true }
            return d.bool(forKey: Keys.zeroUi)
        }
        set { d.set(newValue, forKey: Keys.zeroUi) }
    }

    /// 耳语朗读（默认关闭）：零界面下自动朗读题目与释义。
    var ttsEnabled: Bool {
        get { d.bool(forKey: Keys.ttsEnabled) }
        set { d.set(newValue, forKey: Keys.ttsEnabled) }
    }

    func clearBaiduAuth() {
        d.removeObject(forKey: Keys.baiduAccessToken)
        d.removeObject(forKey: Keys.baiduRefreshToken)
        d.removeObject(forKey: Keys.baiduExpiresAt)
        d.removeObject(forKey: Keys.baiduUserName)
        d.removeObject(forKey: Keys.baiduLastSync)
    }
}
