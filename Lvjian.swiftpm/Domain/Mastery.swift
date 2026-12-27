import Foundation

/// 知识框架四个状态的展示口径。
enum Mastery: String {
    case precise, know, fuzzy, new

    var label: String {
        switch self {
        case .precise: return "精准 ◎"
        case .know: return "已掌握"
        case .fuzzy: return "半熟 △"
        case .new: return "未学"
        }
    }

    var shortLabel: String {
        switch self {
        case .precise: return "精准"
        case .know: return "已掌握"
        case .fuzzy: return "半熟"
        case .new: return "未学"
        }
    }

    var symbol: String {
        switch self {
        case .precise: return "◎"
        case .know: return "✓"
        case .fuzzy: return "△"
        case .new: return ""
        }
    }
}

struct PointView: Identifiable, Equatable {
    let no: String
    let title: String
    let state: Mastery
    var id: String { no }
}

struct ChapterView: Identifiable, Equatable {
    let no: String
    let title: String
    let points: [PointView]

    var id: String { no }

    var masteredCount: Int {
        points.filter { $0.state == .know || $0.state == .precise }.count
    }
}

struct SubjectFrameworkView: Identifiable, Equatable {
    let code: String
    let name: String
    let shortName: String
    let colorHex: String
    let chapters: [ChapterView]

    var id: String { code }

    var pointCount: Int { chapters.reduce(0) { $0 + $1.points.count } }
}

struct MistakeItem: Identifiable, Equatable {
    let card: Card
    let state: ReviewState
    let grade: Grade
    var id: String { card.id }
}

struct SubjectSummary: Identifiable, Equatable {
    let code: String
    let name: String
    let shortName: String
    let colorHex: String
    let total: Int
    let learned: Int
    let scoreSum: Double
    let learnedPct: Int
    let masteryPct: Int
    let timeMs: Int

    var id: String { code }
}

struct Totals: Equatable {
    let totalCards: Int
    let learned: Int
    let scoreSum: Double
    let overallPct: Int
    let learnedPct: Int
    let levelCounts: [Grade: Int]

    var graded: Int { levelCounts.values.reduce(0, +) }
}

enum MasteryCalculator {
    /// 单卡当前 v0.3 得分；未学 = 0。
    static func cardScore(_ state: ReviewState?) -> Double {
        MasteryScores.cardScore(state)
    }

    /// 考点聚合：该考点下全部卡片的平均得分（未学按 0 计）。
    static func pointMastery(_ cards: [Card], _ states: [String: ReviewState]) -> Mastery {
        if cards.isEmpty { return .new }
        let learned = cards.compactMap { states[$0.id] }
        if learned.isEmpty { return .new }
        let sum = learned.reduce(0.0) { $0 + cardScore($1) }
        let avg = sum / Double(cards.count)
        if avg >= 0.9 && learned.count == cards.count && learned.allSatisfy({ $0.lastGrade == Grade.precise.key }) {
            return .precise
        }
        if avg >= 0.75 { return .know }
        if avg > 0.0 { return .fuzzy }
        return .new
    }

    static func buildFramework(
        _ subjects: [FrameworkSubject],
        _ index: CardIndex,
        _ states: [String: ReviewState]
    ) -> [SubjectFrameworkView] {
        subjects.map { subj in
            SubjectFrameworkView(
                code: subj.code, name: subj.name, shortName: subj.shortName, colorHex: subj.color,
                chapters: subj.chapters.map { ch in
                    ChapterView(
                        no: ch.no, title: ch.title,
                        points: ch.points.map { p in
                            let cards = index.byPoint[CardIndex.pointKey(subj.code, ch.no, p.no)] ?? []
                            return PointView(no: p.no, title: p.title, state: pointMastery(cards, states))
                        }
                    )
                }
            )
        }
    }

    /// 错点本：最近一次自评为 ★ 或 △ 的卡片；★ 在前，同等级按最近复习时间倒序。
    static func mistakes(_ index: CardIndex, _ states: [String: ReviewState]) -> [MistakeItem] {
        var items: [MistakeItem] = []
        for st in states.values {
            guard let grade = Grade.fromKey(st.lastGrade) else { continue }
            if grade != .forgot && grade != .fuzzy { continue }
            guard let card = index.byId[st.cardId] else { continue }
            items.append(MistakeItem(card: card, state: st, grade: grade))
        }
        items.sort { a, b in
            let ka = a.grade == .forgot ? 0 : 1
            let kb = b.grade == .forgot ? 0 : 1
            if ka != kb { return ka < kb }
            let ta = a.state.lastReviewAt ?? 0
            let tb = b.state.lastReviewAt ?? 0
            if ta != tb { return ta > tb }
            return a.card.id < b.card.id
        }
        return items
    }

    static func levelCounts(_ states: [ReviewState]) -> [Grade: Int] {
        var counts: [Grade: Int] = [:]
        for g in Grade.allCases { counts[g] = 0 }
        for st in states {
            guard let g = Grade.fromKey(st.lastGrade) else { continue }
            counts[g] = (counts[g] ?? 0) + 1
        }
        return counts
    }

    static func totals(_ index: CardIndex, _ states: [String: ReviewState]) -> Totals {
        let values = Array(states.values)
        let scoreSum = values.reduce(0.0) { $0 + cardScore($1) }
        let learned = values.filter { Grade.fromKey($0.lastGrade) != nil }.count
        let total = index.all.count
        let overall = total > 0 ? Int((scoreSum / Double(total) * 100.0).rounded()) : 0
        let learnedPct = learned > 0 ? Int((scoreSum / Double(learned) * 100.0).rounded()) : 0
        return Totals(
            totalCards: total, learned: learned, scoreSum: scoreSum,
            overallPct: overall, learnedPct: learnedPct, levelCounts: levelCounts(values)
        )
    }

    static func subjectSummaries(
        _ index: CardIndex,
        _ states: [String: ReviewState],
        _ logs: [DailyLog]
    ) -> [SubjectSummary] {
        Subjects.all.map { meta in
            let cards = index.bySubject[meta.code] ?? []
            let learnedStates = cards.compactMap { states[$0.id] }
            let scoreSum = learnedStates.reduce(0.0) { $0 + cardScore($1) }
            let learned = learnedStates.count
            let total = cards.count
            let timeMs = logs.filter { $0.subjectCode == meta.code }.reduce(0) { $0 + $1.studyMs }
            return SubjectSummary(
                code: meta.code, name: meta.name, shortName: meta.shortName, colorHex: meta.colorHex,
                total: total, learned: learned, scoreSum: scoreSum,
                learnedPct: total > 0 ? Int((Double(learned) * 100.0 / Double(total)).rounded()) : 0,
                masteryPct: learned > 0 ? Int((scoreSum / Double(learned) * 100.0).rounded()) : 0,
                timeMs: timeMs
            )
        }
    }

    /// 从卡池里抽取一组卡（默认 15 张）：
    /// 1）错点（★ 优先，再 △，按最近复习时间倒序）优先；
    /// 2）未学新卡按原书顺序；
    /// 3）已掌握卡按得分升序（最可能忘的先来）。
    static func pickDeck(_ pool: [Card], _ states: [String: ReviewState], size: Int) -> [Card] {
        if size <= 0 { return [] }
        let sortedPool = pool.sorted(by: Plan.canonicalLess)
        let mistakes = sortedPool.filter { c in
            let g = Grade.fromKey(states[c.id]?.lastGrade)
            return g == .forgot || g == .fuzzy
        }.sorted { a, b in
            let ka = states[a.id]?.lastGrade == Grade.forgot.key ? 0 : 1
            let kb = states[b.id]?.lastGrade == Grade.forgot.key ? 0 : 1
            if ka != kb { return ka < kb }
            let ta = states[a.id]?.lastReviewAt ?? 0
            let tb = states[b.id]?.lastReviewAt ?? 0
            if ta != tb { return ta > tb }
            return Plan.canonicalLess(a, b)
        }
        let unseen = sortedPool.filter { states[$0.id].flatMap { Grade.fromKey($0.lastGrade) } == nil }
        let seen = sortedPool.filter { c in
            guard let s = states[c.id], let g = Grade.fromKey(s.lastGrade) else { return false }
            return g != .forgot && g != .fuzzy
        }.sorted { a, b in
            let sa = states[a.id].map { cardScore($0) } ?? 0.0
            let sb = states[b.id].map { cardScore($0) } ?? 0.0
            if sa != sb { return sa < sb }
            return Plan.canonicalLess(a, b)
        }
        var seenIds = Set<String>()
        seenIds.reserveCapacity(size * 2)
        var out: [Card] = []
        out.reserveCapacity(size)
        for c in mistakes + unseen + seen {
            if seenIds.insert(c.id).inserted {
                out.append(c)
                if out.count >= size { break }
            }
        }
        return out
    }
}
