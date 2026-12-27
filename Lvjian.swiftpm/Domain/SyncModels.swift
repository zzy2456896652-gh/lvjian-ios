import Foundation

enum SyncSchema {
    static let schema = "lvjian.sync"
    static let version = 2
}

/// 同步包（存于百度网盘 /apps/律笺/lvjian/sync.json）。
/// 字段名与安卓版 `SyncSnapshot` 完全一致；只含学习进度，不含卡片内容库。
struct SyncSnapshot: Codable {
    var schema: String = SyncSchema.schema
    var version: Int = SyncSchema.version
    /// 生成时刻（毫秒）；仅作记录，不参与合并
    var exportedAt: Int = 0
    /// 生成该快照的设备
    var deviceId: String = ""
    var reviews: [ReviewSync] = []
    var plan: PlanSync? = nil
    /// 自适应计划各步骤进度（v2 新增；旧版快照无此字段时按空处理）
    var steps: [PlanStepSync] = []
    var checkins: [CheckinSync] = []
    /// 每台设备各自的每日学习量；统计时相加，合并时同一设备同一天取较大值
    var daily: [DeviceDaily] = []
    /// App 版本，仅作诊断
    var appVersion: String = ""

    enum CodingKeys: String, CodingKey {
        case schema, version, exportedAt, deviceId, reviews, plan, steps, checkins, daily, appVersion
    }

    init(
        schema: String = SyncSchema.schema,
        version: Int = SyncSchema.version,
        exportedAt: Int = 0,
        deviceId: String = "",
        reviews: [ReviewSync] = [],
        plan: PlanSync? = nil,
        steps: [PlanStepSync] = [],
        checkins: [CheckinSync] = [],
        daily: [DeviceDaily] = [],
        appVersion: String = ""
    ) {
        self.schema = schema
        self.version = version
        self.exportedAt = exportedAt
        self.deviceId = deviceId
        self.reviews = reviews
        self.plan = plan
        self.steps = steps
        self.checkins = checkins
        self.daily = daily
        self.appVersion = appVersion
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schema = try c.decodeIfPresent(String.self, forKey: .schema) ?? SyncSchema.schema
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? SyncSchema.version
        exportedAt = try c.decodeIfPresent(Int.self, forKey: .exportedAt) ?? 0
        deviceId = try c.decodeIfPresent(String.self, forKey: .deviceId) ?? ""
        reviews = try c.decodeIfPresent([ReviewSync].self, forKey: .reviews) ?? []
        plan = try c.decodeIfPresent(PlanSync.self, forKey: .plan)
        steps = try c.decodeIfPresent([PlanStepSync].self, forKey: .steps) ?? []
        checkins = try c.decodeIfPresent([CheckinSync].self, forKey: .checkins) ?? []
        daily = try c.decodeIfPresent([DeviceDaily].self, forKey: .daily) ?? []
        appVersion = try c.decodeIfPresent(String.self, forKey: .appVersion) ?? ""
    }
}

struct ReviewSync: Codable, Equatable {
    var cardId: String
    var stability: Double = 0.0
    var difficulty: Double = 0.3
    var lastGrade: String? = nil
    var lastReviewAt: Int? = nil
    var dueAt: Int? = nil
    var reps: Int = 0
    var lapses: Int = 0
    var lastMs: Int = 0

    enum CodingKeys: String, CodingKey {
        case cardId, stability, difficulty, lastGrade, lastReviewAt, dueAt, reps, lapses, lastMs
    }

    init(
        cardId: String, stability: Double = 0.0, difficulty: Double = 0.3, lastGrade: String? = nil,
        lastReviewAt: Int? = nil, dueAt: Int? = nil, reps: Int = 0, lapses: Int = 0, lastMs: Int = 0
    ) {
        self.cardId = cardId
        self.stability = stability
        self.difficulty = difficulty
        self.lastGrade = lastGrade
        self.lastReviewAt = lastReviewAt
        self.dueAt = dueAt
        self.reps = reps
        self.lapses = lapses
        self.lastMs = lastMs
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cardId = try c.decode(String.self, forKey: .cardId)
        stability = try c.decodeIfPresent(Double.self, forKey: .stability) ?? 0.0
        difficulty = try c.decodeIfPresent(Double.self, forKey: .difficulty) ?? 0.3
        lastGrade = try c.decodeIfPresent(String.self, forKey: .lastGrade)
        lastReviewAt = try c.decodeIfPresent(Int.self, forKey: .lastReviewAt)
        dueAt = try c.decodeIfPresent(Int.self, forKey: .dueAt)
        reps = try c.decodeIfPresent(Int.self, forKey: .reps) ?? 0
        lapses = try c.decodeIfPresent(Int.self, forKey: .lapses) ?? 0
        lastMs = try c.decodeIfPresent(Int.self, forKey: .lastMs) ?? 0
    }
}

struct PlanSync: Codable, Equatable {
    var startDate: String
    var offsetDays: Int = 0
    var currentDay: Int = 1
    var updatedAt: Int = 0

    enum CodingKeys: String, CodingKey { case startDate, offsetDays, currentDay, updatedAt }

    init(startDate: String, offsetDays: Int = 0, currentDay: Int = 1, updatedAt: Int = 0) {
        self.startDate = startDate
        self.offsetDays = offsetDays
        self.currentDay = currentDay
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        startDate = try c.decodeIfPresent(String.self, forKey: .startDate) ?? ""
        offsetDays = try c.decodeIfPresent(Int.self, forKey: .offsetDays) ?? 0
        currentDay = try c.decodeIfPresent(Int.self, forKey: .currentDay) ?? 1
        updatedAt = try c.decodeIfPresent(Int.self, forKey: .updatedAt) ?? 0
    }
}

struct PlanStepSync: Codable, Equatable {
    var step: Int
    var startedAt: Int
    var completedAt: Int? = nil
    /// 仅 D21 错点整理步：步骤开始时冻结的错点卡片 id
    var snapshotIds: [String] = []

    enum CodingKeys: String, CodingKey { case step, startedAt, completedAt, snapshotIds }

    init(step: Int, startedAt: Int, completedAt: Int? = nil, snapshotIds: [String] = []) {
        self.step = step
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.snapshotIds = snapshotIds
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        step = try c.decodeIfPresent(Int.self, forKey: .step) ?? 0
        startedAt = try c.decodeIfPresent(Int.self, forKey: .startedAt) ?? 0
        completedAt = try c.decodeIfPresent(Int.self, forKey: .completedAt)
        snapshotIds = try c.decodeIfPresent([String].self, forKey: .snapshotIds) ?? []
    }
}

struct CheckinSync: Codable, Equatable {
    var day: String
    var auto: Int = 0

    enum CodingKeys: String, CodingKey { case day, auto }

    init(day: String, auto: Int = 0) {
        self.day = day
        self.auto = auto
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        day = try c.decode(String.self, forKey: .day)
        auto = try c.decodeIfPresent(Int.self, forKey: .auto) ?? 0
    }
}

struct DeviceDaily: Codable, Equatable {
    var deviceId: String
    var rows: [DailySync] = []

    enum CodingKeys: String, CodingKey { case deviceId, rows }

    init(deviceId: String, rows: [DailySync] = []) {
        self.deviceId = deviceId
        self.rows = rows
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        deviceId = try c.decode(String.self, forKey: .deviceId)
        rows = try c.decodeIfPresent([DailySync].self, forKey: .rows) ?? []
    }
}

struct DailySync: Codable, Equatable {
    var day: String
    var subject: String
    var ms: Int = 0
    var cards: Int = 0

    enum CodingKeys: String, CodingKey { case day, subject, ms, cards }

    init(day: String, subject: String, ms: Int = 0, cards: Int = 0) {
        self.day = day
        self.subject = subject
        self.ms = ms
        self.cards = cards
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        day = try c.decode(String.self, forKey: .day)
        subject = try c.decode(String.self, forKey: .subject)
        ms = try c.decodeIfPresent(Int.self, forKey: .ms) ?? 0
        cards = try c.decodeIfPresent(Int.self, forKey: .cards) ?? 0
    }
}

enum SyncCodec {
    static func encode(_ snapshot: SyncSnapshot) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        let data = try encoder.encode(snapshot)
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    static func decode(_ text: String) throws -> SyncSnapshot {
        try JSONDecoder().decode(SyncSnapshot.self, from: Data(text.utf8))
    }
}
