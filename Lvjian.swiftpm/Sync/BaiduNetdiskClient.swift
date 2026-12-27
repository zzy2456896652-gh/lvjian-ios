import CryptoKit
import Foundation

// MARK: - 凭证

/// 百度网盘开放平台凭证：从 App 包内 Secrets.plist 读取（键：BAIDU_APP_ID / BAIDU_APP_KEY / BAIDU_SECRET_KEY）。
/// Secrets.plist 不提交到公开仓库；未配置时同步页会给出提示，其余功能完全离线可用。
struct BaiduCredentials {
    let appId: String
    let appKey: String
    let secretKey: String

    var isConfigured: Bool {
        !appKey.isEmpty && !secretKey.isEmpty
    }

    static func load() -> BaiduCredentials {
        guard let url = ResourceBundle.bundle.url(forResource: "Secrets", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let obj = plist as? [String: Any]
        else {
            return BaiduCredentials(appId: "", appKey: "", secretKey: "")
        }
        return BaiduCredentials(
            appId: (obj["BAIDU_APP_ID"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            appKey: (obj["BAIDU_APP_KEY"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            secretKey: (obj["BAIDU_SECRET_KEY"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}

// MARK: - 错误

class BaiduSyncError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

/// access_token 失效 / refresh_token 失效：需要用户重新连接。
final class BaiduAuthExpiredError: BaiduSyncError {
    override init(_ message: String = "百度网盘授权已过期，请重新连接") {
        super.init(message)
    }
}

struct BaiduDeviceCode {
    let deviceCode: String
    let userCode: String
    let verificationUrl: String
    let qrcodeUrl: String
    let expiresIn: Int
    let interval: Int
}

struct BaiduToken {
    let accessToken: String
    let refreshToken: String?
    let expiresIn: Int
}

enum BaiduPollResult {
    case pending
    case success(BaiduToken)
    case failed(String)
}

/// 百度网盘开放平台最小客户端（设备码模式，无服务端）。接口与安卓版 BaiduNetdiskClient.kt 一一对应。
/// 安全注意：任何异常信息都不包含 URL / token / secret。
final class BaiduNetdiskClient {
    private let appKey: String
    private let secretKey: String
    private let configured: Bool

    private static let oauth = "https://openapi.baidu.com"
    private static let pan = "https://pan.baidu.com"
    private static let pcs = "https://d.pcs.baidu.com"

    /// 控制台应用名称（路径 /apps/{appname} 必须与控制台一致）
    static let appName = "律笺"
    static let syncDir = "/apps/\(appName)/lvjian"
    static let syncPath = "\(syncDir)/sync.json"

    private static let authErrnos: Set<Int> = [-6, 110, 111]
    private static let notFoundErrnos: Set<Int> = [-9, 31066]

    private let urlSession: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 20
        cfg.timeoutIntervalForResource = 90
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }()

    init(credentials: BaiduCredentials = BaiduCredentials.load()) {
        appKey = credentials.appKey
        secretKey = credentials.secretKey
        configured = credentials.isConfigured
    }

    // MARK: - 授权（设备码模式）

    func requestDeviceCode() async throws -> BaiduDeviceCode {
        guard configured else {
            throw BaiduSyncError("未配置百度网盘凭证（缺少 Secrets.plist），无法连接同步")
        }
        let url = "\(Self.oauth)/oauth/2.0/device/code?response_type=device_code" +
            "&client_id=\(enc(appKey))&scope=\(enc("basic,netdisk"))"
        let text = try await requestText(url)
        guard let obj = parseObj(text) else { throw BaiduSyncError("百度网盘返回异常，请稍后重试") }
        if let err = str(obj, "error") {
            throw BaiduSyncError("无法发起授权：\(str(obj, "error_description") ?? err)")
        }
        guard let deviceCode = str(obj, "device_code"), let userCode = str(obj, "user_code") else {
            throw BaiduSyncError("获取授权码失败，请稍后重试")
        }
        return BaiduDeviceCode(
            deviceCode: deviceCode,
            userCode: userCode,
            verificationUrl: str(obj, "verification_url") ?? "https://openapi.baidu.com/device",
            qrcodeUrl: str(obj, "qrcode_url") ?? "",
            expiresIn: max(long(obj, "expires_in") ?? 300, 60),
            interval: max(long(obj, "interval") ?? 5, 5)
        )
    }

    func pollToken(deviceCode: String) async throws -> BaiduPollResult {
        let url = "\(Self.oauth)/oauth/2.0/token?grant_type=device_token&code=\(enc(deviceCode))" +
            "&client_id=\(enc(appKey))&client_secret=\(enc(secretKey))"
        let text: String
        do {
            text = try await requestText(url, timeout: 15)
        } catch is CancellationError {
            throw CancellationError()
        } catch let e as BaiduSyncError {
            return .failed(e.message)
        }
        guard let obj = parseObj(text) else {
            return .failed("百度网盘返回异常，请稍后重试")
        }
        if let token = str(obj, "access_token") {
            return .success(BaiduToken(
                accessToken: token,
                refreshToken: str(obj, "refresh_token"),
                expiresIn: long(obj, "expires_in") ?? 2_592_000
            ))
        }
        let err = str(obj, "error") ?? str(obj, "error_code") ?? ""
        if err.isEmpty { return .failed("授权失败，请重试") }
        switch err {
        case "authorization_pending", "slow_down":
            return .pending
        case "authorization_declined", "access_denied":
            return .failed("你已取消授权")
        case "expired_token":
            return .failed("授权码已过期，请重新连接")
        case "invalid_client":
            return .failed("应用凭证校验失败，请检查应用配置")
        case "invalid_grant":
            return .failed("授权码已过期，请重新发起连接")
        default:
            let desc = str(obj, "error_description") ?? err
            let lower = desc.lowercased()
            if lower.contains("expired") || lower.contains("invalid code") {
                return .failed("授权码已过期，请重新发起连接")
            }
            return .failed("授权失败（\(desc)）")
        }
    }

    /// refresh_token 一次性使用：成功后会返回新的 refresh_token，调用方需保存。
    func refreshToken(_ refreshToken: String) async throws -> BaiduToken {
        guard !refreshToken.isEmpty else { throw BaiduAuthExpiredError() }
        guard configured else {
            throw BaiduSyncError("未配置百度网盘凭证（缺少 Secrets.plist），无法刷新授权")
        }
        let url = "\(Self.oauth)/oauth/2.0/token?grant_type=refresh_token&refresh_token=\(enc(refreshToken))" +
            "&client_id=\(enc(appKey))&client_secret=\(enc(secretKey))"
        let text = try await requestText(url, timeout: 15)
        guard let obj = parseObj(text), let token = str(obj, "access_token") else {
            throw BaiduAuthExpiredError()
        }
        return BaiduToken(
            accessToken: token,
            refreshToken: str(obj, "refresh_token") ?? refreshToken,
            expiresIn: long(obj, "expires_in") ?? 2_592_000
        )
    }

    /// 百度账号显示名（baidu_name / netdisk_name），取不到返回空串。
    func userInfo(accessToken: String) async throws -> String {
        let obj = try await apiGetJson("\(Self.pan)/rest/2.0/xpan/nas?method=uinfo&access_token=\(enc(accessToken))")
        try checkErrno(obj, "获取账号信息")
        return str(obj, "baidu_name") ?? str(obj, "netdisk_name") ?? ""
    }

    // MARK: - 同步文件

    /// 下载云端 sync.json 原文；文件或目录不存在返回 nil。
    func fetchSyncJson(accessToken: String) async throws -> String? {
        let listUrl = "\(Self.pan)/rest/2.0/xpan/file?method=list&access_token=\(enc(accessToken))&dir=\(enc(Self.syncDir))"
        let obj = try await apiGetJson(listUrl)
        let errno = long(obj, "errno") ?? 0
        if Self.notFoundErrnos.contains(errno) { return nil }
        if errno != 0 { throw mapErrno(errno, "读取云端目录", str(obj, "errmsg")) }
        guard let list = obj["list"] as? [[String: Any]] else { return nil }
        let matched = list.first { item in
            let path = str(item, "path") ?? ""
            let name = str(item, "server_filename") ?? ""
            return (path == Self.syncPath || name == "sync.json") && (long(item, "isdir") ?? 0) == 0
        }
        guard let file = matched, let fsId = long(file, "fs_id") else { return nil }

        let metaUrl = "\(Self.pan)/rest/2.0/xpan/multimedia?method=filemetas&fsids=\(enc("[\(fsId)]"))&dlink=1&access_token=\(enc(accessToken))"
        let meta = try await apiGetJson(metaUrl)
        try checkErrno(meta, "获取下载链接")
        guard let list2 = meta["list"] as? [[String: Any]], let first = list2.first, let dlink = str(first, "dlink") else {
            throw BaiduSyncError("获取下载链接失败")
        }
        let sep = dlink.contains("?") ? "&" : "?"
        let text = try await requestText(dlink + sep + "access_token=" + enc(accessToken), timeout: 30)
        // 正常情况下返回同步文件原文；若被拒绝会返回带 errno 的 JSON
        if let maybe = parseObj(text), long(maybe, "errno") != nil {
            try checkErrno(maybe, "下载同步文件")
            throw BaiduSyncError("下载同步文件失败")
        }
        return text
    }

    /// 覆盖上传 sync.json（预上传 → 分片上传 → 创建文件），文件需 ≤ 4MB。
    func uploadSyncJson(accessToken: String, content: String) async throws {
        let data = Data(content.utf8)
        if data.count > 4 * 1024 * 1024 { throw BaiduSyncError("同步数据超过 4MB，无法上传") }
        let md5 = Self.md5Hex(data)

        // 说明：precreate 会自动创建缺失的中间目录（/apps/律笺/lvjian），无需也不允许手动 mkdir
        let pre = try await apiPostForm(
            "\(Self.pan)/rest/2.0/xpan/file?method=precreate&access_token=\(enc(accessToken))",
            [
                ("path", Self.syncPath),
                ("size", "\(data.count)"),
                ("isdir", "0"),
                ("block_list", "[\"\(md5)\"]"),
                ("rtype", "3"),
                ("autoinit", "1"),
            ]
        )
        try checkErrno(pre, "预上传")
        guard let uploadId = str(pre, "uploadid") else {
            throw BaiduSyncError("预上传失败：未返回 uploadid")
        }

        let partUrl = "\(Self.pcs)/rest/2.0/pcs/superfile2?method=upload&access_token=\(enc(accessToken))" +
            "&type=tmpfile&path=\(enc(Self.syncPath))&uploadid=\(enc(uploadId))&partseq=0"
        let part = try await parseMultipart(partUrl, field: "file", fileName: "sync.json", fileContentType: "application/json", fileData: data)
        if let code = str(part, "error_code"), code != "0" {
            throw BaiduSyncError("上传分片失败：\(str(part, "error_msg") ?? code)")
        }
        let partMd5 = str(part, "md5") ?? md5

        let created = try await apiPostForm(
            "\(Self.pan)/rest/2.0/xpan/file?method=create&access_token=\(enc(accessToken))",
            [
                ("path", Self.syncPath),
                ("size", "\(data.count)"),
                ("isdir", "0"),
                ("uploadid", uploadId),
                ("block_list", "[\"\(partMd5)\"]"),
                ("rtype", "3"),
            ]
        )
        try checkErrno(created, "创建云端文件")
    }

    // MARK: - HTTP / JSON 基础

    private func apiGetJson(_ url: String) async throws -> [String: Any] {
        let text = try await requestText(url)
        guard let obj = parseObj(text) else { throw BaiduSyncError("百度网盘返回异常，请稍后重试") }
        return obj
    }

    private func apiPostForm(_ url: String, _ form: [(String, String)]) async throws -> [String: Any] {
        let body = form.map { "\(enc($0.0))=\(enc($0.1))" }.joined(separator: "&")
        let text = try await requestText(url, method: "POST", body: Data(body.utf8), contentType: "application/x-www-form-urlencoded")
        guard let obj = parseObj(text) else { throw BaiduSyncError("百度网盘返回异常，请稍后重试") }
        return obj
    }

    private func requestText(
        _ urlString: String,
        method: String = "GET",
        body: Data? = nil,
        contentType: String? = nil,
        timeout: TimeInterval = 20
    ) async throws -> String {
        guard let url = URL(string: urlString) else { throw BaiduSyncError("请求参数无效") }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = timeout
        req.setValue("pan.baidu.com", forHTTPHeaderField: "User-Agent")
        req.setValue("application/json, */*", forHTTPHeaderField: "Accept")
        if let body = body {
            req.httpBody = body
            if let ct = contentType { req.setValue(ct, forHTTPHeaderField: "Content-Type") }
        }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await urlSession.data(for: req)
        } catch is CancellationError {
            throw CancellationError()
        } catch let e as URLError where e.code == .cancelled || Task.isCancelled {
            throw CancellationError()
        } catch {
            throw BaiduSyncError("网络连接失败，请检查网络后重试")
        }
        guard let http = response as? HTTPURLResponse else {
            throw BaiduSyncError("百度网盘服务返回异常，请稍后重试")
        }
        if http.statusCode == 401 || http.statusCode == 403 {
            throw BaiduAuthExpiredError()
        }
        let text = String(data: data, encoding: .utf8) ?? ""
        if text.isEmpty {
            if (200...299).contains(http.statusCode) { return "" }
            throw BaiduSyncError("百度网盘服务返回异常（HTTP \(http.statusCode)）")
        }
        return text
    }

    private func parseMultipart(
        _ url: String,
        field: String,
        fileName: String,
        fileContentType: String,
        fileData: Data
    ) async throws -> [String: Any] {
        let boundary = "----lvjian" + String(UInt64(DateUtil.nowMs()), radix: 16)
        var body = Data()
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"\(field)\"; filename=\"\(fileName)\"\r\n".utf8))
        body.append(Data("Content-Type: \(fileContentType)\r\n\r\n".utf8))
        body.append(fileData)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        let text = try await requestText(url, method: "POST", body: body, contentType: "multipart/form-data; boundary=\(boundary)", timeout: 60)
        guard let obj = parseObj(text) else { throw BaiduSyncError("上传返回异常，请稍后重试") }
        return obj
    }

    private func parseObj(_ text: String) -> [String: Any]? {
        guard let data = text.data(using: .utf8) else { return nil }
        guard let any = try? JSONSerialization.jsonObject(with: data, options: []) else { return nil }
        return any as? [String: Any]
    }

    private func checkErrno(_ obj: [String: Any], _ context: String) throws {
        guard let errno = long(obj, "errno") else { return }
        if errno != 0 {
            throw mapErrno(errno, context, str(obj, "errmsg") ?? str(obj, "show_msg") ?? str(obj, "error_msg"))
        }
    }

    private func mapErrno(_ errno: Int, _ context: String, _ msg: String? = nil) -> BaiduSyncError {
        if Self.authErrnos.contains(errno) { return BaiduAuthExpiredError() }
        let desc: String?
        switch errno {
        case -9, 31066: desc = "云端文件或目录不存在"
        case 31061, -8: desc = "文件已存在"
        case -7: desc = "路径无效（请确认控制台应用名是否为「\(Self.appName)」）"
        case 31023, 2: desc = "参数错误"
        case 31064: desc = "上传分片不存在"
        case -1: desc = "百度网盘服务异常"
        default: desc = msg
        }
        var text = context + " 失败"
        if let d = desc, !d.isEmpty { text += "：" + d }
        return BaiduSyncError(text + "（errno=\(errno)）")
    }

    /// 与 java.net.URLEncoder 对齐：只保留字母、数字与 `-_.*`，其余全部百分号编码。
    private func enc(_ s: String) -> String {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.*")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    private static func md5Hex(_ data: Data) -> String {
        Insecure.MD5.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func str(_ obj: [String: Any], _ key: String) -> String? {
        if let s = obj[key] as? String { return s }
        if let n = obj[key] as? NSNumber { return n.stringValue }
        return nil
    }

    private func long(_ obj: [String: Any], _ key: String) -> Int? {
        guard let raw = str(obj, key) else { return nil }
        if let i = Int(raw) { return i }
        if let d = Double(raw), d.isFinite { return Int(d) }
        return nil
    }
}
