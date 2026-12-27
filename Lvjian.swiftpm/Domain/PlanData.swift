import Foundation

/// 科目元数据。`shortName` 用于界面短称（行政法与行政诉讼法 → 行政法）。
struct SubjectMeta: Equatable, Hashable {
    let code: String
    let name: String
    let shortName: String
    let colorHex: String
}

enum Subjects {
    static let mf = SubjectMeta(code: "MF", name: "民法", shortName: "民法", colorHex: "#B03A2E")
    static let fl = SubjectMeta(code: "FL", name: "法理学", shortName: "法理学", colorHex: "#1F3864")
    static let xz = SubjectMeta(code: "XZ", name: "行政法与行政诉讼法", shortName: "行政法", colorHex: "#2C6E63")
    static let all: [SubjectMeta] = [mf, fl, xz]
    private static let map: [String: SubjectMeta] = ["MF": mf, "FL": fl, "XZ": xz]

    static func of(_ code: String) -> SubjectMeta { map[code] ?? mf }

    static func order(_ code: String) -> Int {
        switch code {
        case "MF": return 0
        case "FL": return 1
        case "XZ": return 2
        default: return 3
        }
    }

    static func shortName(_ code: String) -> String {
        code == "ALL" ? "全科" : of(code).shortName
    }
}

/// 一天任务覆盖的科目与专题范围。`ALL` 表示全库。
struct SubjectScope: Equatable, Hashable {
    let subjectCode: String
    let from: Int
    let to: Int

    var isAll: Bool { subjectCode == "ALL" }

    func matches(_ card: Card) -> Bool {
        isAll || (card.subjectCode == subjectCode && from <= card.chapterNumber && card.chapterNumber <= to)
    }

    func rangeLabel() -> String {
        isAll ? "全库" : "\(SubjectScope.pad(from))–\(SubjectScope.pad(to))"
    }

    static let all = SubjectScope(subjectCode: "ALL", from: 0, to: 0)

    static func pad(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
}

enum PlanStage: String {
    case first, review, pass, sprint

    var label: String {
        switch self {
        case .first: return "① 首背打底"
        case .review: return "② 滚动回背"
        case .pass: return "③ 通背提分"
        case .sprint: return "④ 冲刺自测"
        }
    }

    var short: String {
        switch self {
        case .first: return "首背打底"
        case .review: return "滚动回背"
        case .pass: return "通背提分"
        case .sprint: return "冲刺自测"
        }
    }
}

enum TaskKind {
    case cards
    case mistakesOnly
}

struct PlanDay: Identifiable, Equatable {
    let day: Int
    let stage: PlanStage
    /// 首页任务笺主标题，如「民法 01–33」
    let title: String
    /// 今日计划页主任务标题，如「民法　专题 01–33」
    let pageTitle: String
    let scopes: [SubjectScope]
    let hours: Double
    /// 任务说明（副标）
    let method: String
    let taskKind: TaskKind
    let cellSubject: String
    let cellTask: String
    let subjectLabel: String

    var id: Int { day }

    var hoursLabel: String {
        hours == Double(Int(hours)) ? "\(Int(hours))h" : "\(hours)h"
    }

    var hoursText: String {
        let v = hours == Double(Int(hours)) ? "\(Int(hours))" : "\(hours)"
        return "约 \(v) 小时"
    }
}

/// 28 天背诵计划（D1–D28）：今日任务与本周计划均由它驱动。
enum Plan {
    private static let mFirst = "首背 · 遮释义，红词带复述；卡壳打 △"
    private static let mWeekBack = "周回背 · 只看标题回忆；红词自测，不看释义"
    private static let mBack2 = "第 2 次回背 · 专攻 △；仍说不出的改标 ★"
    private static let mBackFL = "回背 · 只看框架与红词，整章回忆"
    private static let mPass = "通背 · 只看框架，合书复述每条要点"
    private static let mFrame = "框架默写 · 先默框架 → 红词自测 → 只补 ★"

    private static func makeDay(
        _ day: Int,
        _ stage: PlanStage,
        _ scopes: [SubjectScope],
        _ hours: Double,
        _ method: String,
        title: String? = nil,
        pageTitle: String? = nil,
        taskKind: TaskKind = .cards,
        cellSubject: String? = nil,
        cellTask: String? = nil,
        subjectLabel: String? = nil
    ) -> PlanDay {
        let derivedTitle: String
        if let t = title {
            derivedTitle = t
        } else if scopes.count == 1 && !scopes[0].isAll {
            derivedTitle = "\(Subjects.shortName(scopes[0].subjectCode)) \(scopes[0].rangeLabel())"
        } else {
            derivedTitle = scopes.map { "\(Subjects.shortName($0.subjectCode)) \($0.rangeLabel())" }.joined(separator: " + ")
        }
        let derivedPageTitle: String
        if let t = pageTitle {
            derivedPageTitle = t
        } else if scopes.count == 1 && !scopes[0].isAll {
            derivedPageTitle = "\(Subjects.shortName(scopes[0].subjectCode))　专题 \(scopes[0].rangeLabel())"
        } else {
            derivedPageTitle = derivedTitle
        }
        let derivedCellSubject: String
        if let t = cellSubject {
            derivedCellSubject = t
        } else if scopes.count == 1 && scopes[0].isAll {
            derivedCellSubject = "全科"
        } else if scopes.count == 1 {
            derivedCellSubject = Subjects.shortName(scopes[0].subjectCode)
        } else {
            derivedCellSubject = "两科"
        }
        let derivedCellTask: String
        if let t = cellTask {
            derivedCellTask = t
        } else if scopes.count == 1 && scopes[0].isAll {
            derivedCellTask = "自测"
        } else if scopes.count == 1 {
            derivedCellTask = scopes[0].rangeLabel()
        } else {
            derivedCellTask = "全范围"
        }
        let derivedSubjectLabel: String
        if let t = subjectLabel {
            derivedSubjectLabel = t
        } else if scopes.count == 1 && scopes[0].isAll {
            derivedSubjectLabel = "全科"
        } else if scopes.count == 1 {
            derivedSubjectLabel = Subjects.shortName(scopes[0].subjectCode)
        } else {
            derivedSubjectLabel = scopes.map { $0.subjectCode == "XZ" ? "行政法" : Subjects.shortName($0.subjectCode) }.joined(separator: "与")
        }
        return PlanDay(
            day: day, stage: stage, title: derivedTitle, pageTitle: derivedPageTitle, scopes: scopes,
            hours: hours, method: method, taskKind: taskKind,
            cellSubject: derivedCellSubject, cellTask: derivedCellTask, subjectLabel: derivedSubjectLabel
        )
    }

    static let days: [PlanDay] = [
        makeDay(1, .first, [SubjectScope(subjectCode: "MF", from: 1, to: 22)], 3.0, mFirst),
        makeDay(2, .first, [SubjectScope(subjectCode: "MF", from: 23, to: 44)], 3.0, mFirst),
        makeDay(3, .first, [SubjectScope(subjectCode: "MF", from: 45, to: 65)], 3.0, mFirst),
        makeDay(4, .first, [SubjectScope(subjectCode: "XZ", from: 1, to: 17)], 3.0, mFirst),
        makeDay(5, .first, [SubjectScope(subjectCode: "XZ", from: 18, to: 34)], 3.0, mFirst),
        makeDay(6, .first, [SubjectScope(subjectCode: "XZ", from: 35, to: 51)], 3.0, mFirst),
        makeDay(7, .review, [SubjectScope(subjectCode: "MF", from: 1, to: 65), SubjectScope(subjectCode: "XZ", from: 1, to: 51)], 3.0, mWeekBack),
        makeDay(8, .review, [SubjectScope(subjectCode: "FL", from: 1, to: 12)], 3.0, mFirst),
        makeDay(9, .review, [SubjectScope(subjectCode: "FL", from: 13, to: 24)], 3.0, mFirst),
        makeDay(10, .review, [SubjectScope(subjectCode: "FL", from: 25, to: 36)], 3.0, mFirst),
        makeDay(11, .review, [SubjectScope(subjectCode: "FL", from: 37, to: 48)], 3.0, mFirst),
        makeDay(12, .review, [SubjectScope(subjectCode: "FL", from: 49, to: 61)], 3.0, mFirst),
        makeDay(13, .review, [SubjectScope(subjectCode: "MF", from: 1, to: 65), SubjectScope(subjectCode: "XZ", from: 1, to: 51)], 3.0, mBack2),
        makeDay(14, .review, [SubjectScope(subjectCode: "FL", from: 1, to: 61)], 3.0, mBackFL),
        makeDay(15, .pass, [SubjectScope(subjectCode: "MF", from: 1, to: 33)], 3.0, mPass),
        makeDay(16, .pass, [SubjectScope(subjectCode: "MF", from: 34, to: 65)], 3.0, mPass),
        makeDay(17, .pass, [SubjectScope(subjectCode: "XZ", from: 1, to: 26)], 3.0, mPass),
        makeDay(18, .pass, [SubjectScope(subjectCode: "XZ", from: 27, to: 51)], 3.0, mPass),
        makeDay(19, .pass, [SubjectScope(subjectCode: "FL", from: 1, to: 31)], 3.0, mPass),
        makeDay(20, .pass, [SubjectScope(subjectCode: "FL", from: 32, to: 61)], 3.0, mPass),
        makeDay(
            21, .pass, [], 2.0,
            "错点整理 · 把仍说不出的考点写成一页 ★ 清单",
            title: "全科 · 错点整理", pageTitle: "全科　错点整理 ＋ 薄弱专题回炉",
            taskKind: .mistakesOnly, cellSubject: "全科", cellTask: "错点整理", subjectLabel: "全科"
        ),
        makeDay(22, .sprint, [SubjectScope(subjectCode: "MF", from: 1, to: 65)], 2.0, mFrame,
                pageTitle: "民法　专题 01–65　框架默写", cellTask: "框架默写"),
        makeDay(23, .sprint, [SubjectScope(subjectCode: "XZ", from: 1, to: 51)], 2.0, mFrame,
                pageTitle: "行政法　专题 01–51　框架默写", cellTask: "框架默写"),
        makeDay(24, .sprint, [SubjectScope(subjectCode: "FL", from: 1, to: 31)], 2.5, mFrame,
                pageTitle: "法理学　专题 01–31　框架默写", cellTask: "框架默写"),
        makeDay(25, .sprint, [SubjectScope(subjectCode: "FL", from: 32, to: 61)], 2.5,
                "框架默写 · 先默框架 → 红词自测 → 三科 ★ 回炉",
                pageTitle: "法理学　专题 32–61　框架默写 ＋ 三科 ★ 回炉", cellTask: "框架默写"),
        makeDay(26, .sprint, [SubjectScope(subjectCode: "MF", from: 1, to: 65), SubjectScope(subjectCode: "XZ", from: 1, to: 51)], 2.0,
                "只看框架与红词 · 90 分钟过完两科，不展开释义",
                pageTitle: "民法 ＋ 行政法　只看知识框架与红词", cellTask: "框架红词"),
        makeDay(27, .sprint, [SubjectScope(subjectCode: "FL", from: 1, to: 61)], 2.5,
                "框架＋红词 · 随机抽 100 条遮释自测",
                pageTitle: "法理学　框架＋红词；抽 100 条遮释自测", cellTask: "抽测"),
        makeDay(28, .sprint, [SubjectScope.all], 2.5,
                "结课自测 · 合书复述；当晚只过 ★ 与 △",
                title: "全科 · 结课自测", pageTitle: "全科　结课自测：每科抽 20 个考点",
                cellSubject: "全科", cellTask: "结课自测", subjectLabel: "全科"),
    ]

    static func dayOf(_ dayIndex: Int) -> PlanDay {
        let clamped = min(max(dayIndex, 1), 28)
        return days[clamped - 1]
    }

    /// 当前是计划第几天：计划开始日期 + 经过的自然日 - 顺延天数。
    /// < 1 表示计划尚未开始，> 28 表示 28 天已走完（进入自由复习）。
    static func dayIndex(startDate: Date, today: Date, offsetDays: Int) -> Int {
        DateUtil.daysBetween(startDate, today) + 1 - offsetDays
    }

    /// 该天的卡池（全库顺序）。MISTAKES_ONLY 由调用方处理。
    static func buildPool(cards: [Card], planDay: PlanDay) -> [Card] {
        if planDay.taskKind == .mistakesOnly { return [] }
        return cards.filter { card in planDay.scopes.contains { $0.matches(card) } }.sorted(by: canonicalLess)
    }

    /// 原书顺序：科目（MF→FL→XZ）→ 专题号 → 考点号（空值视为 0）→ 小组 → 条目序号。
    static func canonicalLess(_ a: Card, _ b: Card) -> Bool {
        let oa = Subjects.order(a.subjectCode)
        let ob = Subjects.order(b.subjectCode)
        if oa != ob { return oa < ob }
        if a.chapterNo != b.chapterNo { return a.chapterNo < b.chapterNo }
        let pc = comparePointNo(a.pointNo, b.pointNo)
        if pc != 0 { return pc < 0 }
        if a.grp != b.grp { return a.grp < b.grp }
        return a.itemNo < b.itemNo
    }

    static func sortedCanonical(_ cards: [Card]) -> [Card] {
        cards.sorted(by: canonicalLess)
    }

    private static func pointParts(_ s: String) -> (Int, Int)? {
        if s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return nil }
        let parts = s.components(separatedBy: ".")
        guard let first = parts.first, let major = Int(first) else { return nil }
        let minor = parts.count > 1 ? (Int(parts[1]) ?? 0) : 0
        return (major, minor)
    }

    private static func comparePointNo(_ a: String, _ b: String) -> Int {
        let pa = pointParts(a)
        let pb = pointParts(b)
        if let pa = pa, let pb = pb {
            if pa.0 != pb.0 { return pa.0 < pb.0 ? -1 : 1 }
            if pa.1 != pb.1 { return pa.1 < pb.1 ? -1 : 1 }
            return 0
        }
        if pa == nil && pb == nil {
            if a == b { return 0 }
            return a < b ? -1 : 1
        }
        return pa == nil ? -1 : 1
    }

    // MARK: - 周计划

    struct WeekInfo: Equatable {
        let index: Int
        let title: String
        let days: [PlanDay]
    }

    private static let weekTitles = ["第 1 周 · 首背打底", "第 2 周 · 滚动回背", "第 3 周 · 通背提分", "第 4 周 · 冲刺自测"]

    /// 当前天所在的 7 天横条（D1–D7 / D8–D14 / D15–D21 / D22–D28）。
    static func weekOf(_ dayIndex: Int) -> WeekInfo {
        let clamped = min(max(dayIndex, 1), 28)
        let week = (clamped - 1) / 7
        let start = week * 7 + 1
        let slice = Array(days[(start - 1)..<(start - 1 + 7)])
        return WeekInfo(index: week + 1, title: weekTitles[week], days: slice)
    }

    static func weekIndex(_ dayIndex: Int) -> Int {
        ((min(max(dayIndex, 1), 28) - 1) / 7) + 1
    }
}
