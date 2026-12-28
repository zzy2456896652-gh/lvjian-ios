import Foundation

enum AppInfo {
    static let versionName = "1.3.1"
    static let appVersion = "1.3.1-ios"
    /// 与安卓 versionCode 对齐
    static let buildNumber = "7"
}

// MARK: - 四级自评（顺序即评分键从左到右的顺序）

enum Grade: String, CaseIterable, Codable, Hashable {
    case forgot, fuzzy, know, precise

    var key: String { rawValue }

    var label: String {
        switch self {
        case .forgot: return "忘了"
        case .fuzzy: return "模糊"
        case .know: return "会了"
        case .precise: return "精准"
        }
    }

    var symbol: String {
        switch self {
        case .forgot: return "★"
        case .fuzzy: return "△"
        case .know: return "✓"
        case .precise: return "◎"
        }
    }

    /// v0.3 自评基准权重
    var weight: Double {
        switch self {
        case .forgot: return 0.0
        case .fuzzy: return 0.5
        case .know: return 1.0
        case .precise: return 1.0
        }
    }

    /// R/S/D 模型稳定期增长基准 m0
    var m0: Double {
        switch self {
        case .forgot: return 0.4
        case .fuzzy: return 0.7
        case .know: return 1.8
        case .precise: return 2.4
        }
    }

    /// R/S/D 模型新卡初始稳定期（天）
    var s0: Double {
        switch self {
        case .forgot: return 0.5
        case .fuzzy: return 1.5
        case .know: return 3.0
        case .precise: return 5.0
        }
    }

    /// R/S/D 模型难度增量
    var deltaD: Double {
        switch self {
        case .forgot: return 0.10
        case .fuzzy: return 0.05
        case .know: return -0.03
        case .precise: return -0.07
        }
    }

    var rateHint: String {
        switch self {
        case .forgot: return "忘了 · 0 分"
        case .fuzzy: return "模糊 · 0.5 分"
        case .know: return "会了 · 1 分"
        case .precise: return "精准 · 1 分"
        }
    }

    static func fromKey(_ key: String?) -> Grade? {
        guard let key = key else { return nil }
        return Grade(rawValue: key)
    }
}

// MARK: - 日夜模式

enum ThemeMode: String, CaseIterable {
    case day, night, auto

    var key: String { rawValue }

    var label: String {
        switch self {
        case .day: return "白天"
        case .night: return "夜间"
        case .auto: return "自动"
        }
    }

    func isNightAt(hour: Int) -> Bool {
        switch self {
        case .day: return false
        case .night: return true
        case .auto: return hour >= 18 || hour < 6
        }
    }

    static func fromKey(_ key: String?) -> ThemeMode {
        guard let key = key, let mode = ThemeMode(rawValue: key) else { return .day }
        return mode
    }
}

// MARK: - 内容库

/// 卡片内容（来自内嵌的 cards_v1.json，只读）。
struct Card: Decodable, Identifiable, Hashable {
    let id: String
    let subjectCode: String
    let subject: String
    let chapterNo: String
    let chapterTitle: String
    let pointNo: String
    let pointTitle: String
    let grp: String
    let itemNo: Int
    let itemCount: Int
    let kind: String
    let frontType: String
    let front: String
    let back: String
    let fullText: String
    let keywords: [String]

    enum CodingKeys: String, CodingKey {
        case id, subject, kind, front, back, keywords
        case subjectCode = "subject_code"
        case chapterNo = "chapter_no"
        case chapterTitle = "chapter_title"
        case pointNo = "point_no"
        case pointTitle = "point_title"
        case grp = "group"
        case itemNo = "item_no"
        case itemCount = "item_count"
        case frontType = "front_type"
        case fullText = "full_text"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        subjectCode = try c.decodeIfPresent(String.self, forKey: .subjectCode) ?? ""
        subject = try c.decodeIfPresent(String.self, forKey: .subject) ?? ""
        chapterNo = try c.decodeIfPresent(String.self, forKey: .chapterNo) ?? ""
        chapterTitle = try c.decodeIfPresent(String.self, forKey: .chapterTitle) ?? ""
        pointNo = try c.decodeIfPresent(String.self, forKey: .pointNo) ?? ""
        pointTitle = try c.decodeIfPresent(String.self, forKey: .pointTitle) ?? ""
        grp = try c.decodeIfPresent(String.self, forKey: .grp) ?? ""
        itemNo = try c.decodeIfPresent(Int.self, forKey: .itemNo) ?? 0
        itemCount = try c.decodeIfPresent(Int.self, forKey: .itemCount) ?? 0
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "point"
        frontType = try c.decodeIfPresent(String.self, forKey: .frontType) ?? "ordinal"
        front = try c.decodeIfPresent(String.self, forKey: .front) ?? ""
        back = try c.decodeIfPresent(String.self, forKey: .back) ?? ""
        fullText = try c.decodeIfPresent(String.self, forKey: .fullText) ?? ""
        keywords = try c.decodeIfPresent([String].self, forKey: .keywords) ?? []
    }

    /// 背卡左上角考点标签：`1.1 民法是私法`；`pointNo` 为空时回退用专题名。
    var pointTag: String {
        let trimmed = pointNo.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? pointTitle : "\(pointNo) \(pointTitle)"
    }

    var chapterNumber: Int { Int(chapterNo) ?? 0 }
}

struct CardsFile: Decodable {
    let schema: String
    let version: String
    let cards: [Card]
}

struct FrameworkFile: Decodable, Equatable {
    let subjects: [FrameworkSubject]

    init(subjects: [FrameworkSubject]) { self.subjects = subjects }

    enum CodingKeys: String, CodingKey { case subjects }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        subjects = try c.decodeIfPresent([FrameworkSubject].self, forKey: .subjects) ?? []
    }
}

struct FrameworkSubject: Decodable, Equatable {
    let code: String
    let name: String
    let shortName: String
    let color: String
    let chapters: [FrameworkChapter]
}

struct FrameworkChapter: Decodable, Equatable {
    let no: String
    let title: String
    let points: [FrameworkPoint]

    enum CodingKeys: String, CodingKey { case no, title, points }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        no = try c.decodeIfPresent(String.self, forKey: .no) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        points = try c.decodeIfPresent([FrameworkPoint].self, forKey: .points) ?? []
    }
}

struct FrameworkPoint: Decodable, Equatable {
    let no: String
    let title: String

    enum CodingKeys: String, CodingKey { case no, title }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        no = try c.decodeIfPresent(String.self, forKey: .no) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
    }
}

/// 卡片静态索引，加载一次后复用。
struct CardIndex {
    let all: [Card]
    let byId: [String: Card]
    let bySubject: [String: [Card]]
    let byPoint: [String: [Card]]
    let byChapter: [String: [Card]]

    init(cards: [Card]) {
        all = cards
        var idMap: [String: Card] = [:]
        idMap.reserveCapacity(cards.count)
        for c in cards where idMap[c.id] == nil { idMap[c.id] = c }
        byId = idMap
        bySubject = Dictionary(grouping: cards, by: { $0.subjectCode })
        byPoint = Dictionary(grouping: cards, by: { CardIndex.pointKey($0.subjectCode, $0.chapterNo, $0.pointNo) })
        byChapter = Dictionary(grouping: cards, by: { CardIndex.chapterKey($0.subjectCode, $0.chapterNo) })
    }

    static func pointKey(_ code: String, _ chapterNo: String, _ pointNo: String) -> String {
        "\(code)|\(chapterNo)|\(pointNo)"
    }

    static func chapterKey(_ code: String, _ chapterNo: String) -> String {
        "\(code)|\(chapterNo)"
    }
}

// MARK: - 学习记录

/// 单卡学习记录：v0.3 计分字段（lastGrade / lastMs）与 R/S/D 字段并存。
struct ReviewState: Codable, Equatable {
    var cardId: String
    /// S：稳定期（天）
    var stability: Double = 0.0
    /// D：难度 ∈ [0.05, 0.95]
    var difficulty: Double = 0.3
    /// precise | know | fuzzy | forgot
    var lastGrade: String? = nil
    var lastReviewAt: Int? = nil
    var dueAt: Int? = nil
    var reps: Int = 0
    var lapses: Int = 0
    var lastMs: Int = 0
}

struct DailyLog: Codable, Equatable {
    /// 产生这条记录的设备 ID（本机或同步来的其他设备）；统计时按设备相加
    var deviceId: String
    /// yyyy-MM-dd（本地时区）
    var day: String
    var subjectCode: String
    var studyMs: Int = 0
    var cardsDone: Int = 0
}

struct Checkin: Codable, Equatable {
    /// yyyy-MM-dd
    var day: String
    /// 1 = 学习自动签到，0 = 手动
    var auto: Int = 0
}

struct PlanState: Codable, Equatable {
    /// yyyy-MM-dd
    var startDate: String
    var offsetDays: Int = 0
    var currentDay: Int = 1
    /// 最近一次修改计划的时间（同步时后者覆盖）；0 = 旧版本数据未记录
    var updatedAt: Int = 0
}

/// 自适应计划进度：step = 1..28。completedAt 为空表示正在进行的步骤；
/// startedAt 之后复习过的卡才算本步完成（用于回背/通背等重复覆盖的步骤）。
struct PlanStepRow: Codable, Equatable, Identifiable {
    var step: Int
    var startedAt: Int
    var completedAt: Int? = nil
    /// 仅 D21 错点整理步使用：步骤开始时冻结的错点卡片 id，逗号分隔
    var snapshotIds: String = ""

    var id: Int { step }
}

/// 落盘到 `Application Support/Lvjian/state.json` 的全部本地状态。
struct PersistedState: Codable {
    var schema: Int = 3
    var deviceId: String
    var reviews: [ReviewState] = []
    var dailyLogs: [DailyLog] = []
    var checkins: [Checkin] = []
    var plan: PlanState? = nil
    /// v1.2.0 自适应计划步骤进度；旧版 state.json 没有该字段时为 nil，启动时自动初始化
    var steps: [PlanStepRow]? = nil
}
