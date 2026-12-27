import Foundation

/// 内容库导入校验：首次启动与加载时校验内置 cards_v1.json / framework_v1.json 的完整性。
enum SeedValidator {
    static let expectedSubjectCards: [String: Int] = ["MF": 1080, "FL": 1812, "XZ": 1325]
    static let expectedKinds: [String: Int] = ["point": 3613, "term": 596, "thesis": 8]
    static let totalCards = 4217
    static let totalChapters = 177
    static let totalPoints = 514
    static let groupedCards = 118
    static let groupCount = 17
    private static let validKinds: Set<String> = ["point", "term", "thesis"]
    private static let validFrontTypes: Set<String> = ["term", "ordinal"]

    static func validateHeader(_ file: CardsFile) -> [String] {
        var errors: [String] = []
        if file.schema != "fabei.cards.v1" { errors.append("schema 应为 fabei.cards.v1，实际 \(file.schema)") }
        if file.version != "1.0.0" { errors.append("version 应为 1.0.0，实际 \(file.version)") }
        return errors
    }

    static func validate(_ cards: [Card], _ framework: FrameworkFile) -> [String] {
        var errors: [String] = []
        if cards.count != totalCards { errors.append("卡片总数应为 \(totalCards)，实际 \(cards.count)") }

        // 唯一 ID
        var idCounts: [String: Int] = [:]
        for c in cards { idCounts[c.id, default: 0] += 1 }
        let dupIds = idCounts.filter { $0.value > 1 }.keys.sorted()
        if !dupIds.isEmpty { errors.append("存在重复 ID：\(Array(dupIds.prefix(5)))") }

        // 逐卡字段
        var badFields = 0
        for c in cards where c.front.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || c.back.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || c.fullText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            badFields += 1
        }
        if badFields > 0 { errors.append("有 \(badFields) 张卡片的 front / back / full_text 为空") }
        let badKind = cards.filter { !validKinds.contains($0.kind) }.count
        if badKind > 0 { errors.append("有 \(badKind) 张卡片 kind 非法") }
        let badFront = cards.filter { !validFrontTypes.contains($0.frontType) }.count
        if badFront > 0 { errors.append("有 \(badFront) 张卡片 front_type 非法") }
        let tooManyKw = cards.filter { $0.keywords.count > 6 }.count
        if tooManyKw > 0 { errors.append("有 \(tooManyKw) 张卡片 keywords 超过 6 个") }

        // 科目分布
        var bySubject: [String: Int] = [:]
        for c in cards { bySubject[c.subjectCode, default: 0] += 1 }
        for (code, n) in expectedSubjectCards {
            if bySubject[code] != n { errors.append("科目 \(code) 卡片数应为 \(n)，实际 \(bySubject[code] ?? 0)") }
        }
        if Set(bySubject.keys) != Set(expectedSubjectCards.keys) {
            errors.append("科目集合异常：\(bySubject.keys.sorted())")
        }

        // kind 分布
        var byKind: [String: Int] = [:]
        for c in cards { byKind[c.kind, default: 0] += 1 }
        for (k, n) in expectedKinds {
            if byKind[k] != n { errors.append("kind=\(k) 应为 \(n)，实际 \(byKind[k] ?? 0)") }
        }

        // 三级小组：仅法理学第 61 章，118 张 / 17 组
        let grouped = cards.filter { !$0.grp.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if grouped.count != groupedCards { errors.append("group 非空卡片应为 \(groupedCards)，实际 \(grouped.count)") }
        let groups = Set(grouped.map { $0.grp })
        if groups.count != groupCount { errors.append("group 组数应为 \(groupCount)，实际 \(groups.count)") }
        let badGroupScope = grouped.filter { $0.subjectCode != "FL" || $0.chapterNo != "61" }.count
        if badGroupScope > 0 { errors.append("有 \(badGroupScope) 张分组卡不在法理学第 61 章") }

        // 框架：3 科 / 177 专题 / 514 考点，且法理学 24.1 无卡片
        if framework.subjects.count != 3 { errors.append("框架科目数应为 3，实际 \(framework.subjects.count)") }
        let fwChapters = framework.subjects.reduce(0) { $0 + $1.chapters.count }
        let fwPoints = framework.subjects.reduce(0) { $0 + $1.chapters.reduce(0) { $0 + $1.points.count } }
        if fwChapters != totalChapters { errors.append("专题数应为 \(totalChapters)，实际 \(fwChapters)") }
        if fwPoints != totalPoints { errors.append("考点数应为 \(totalPoints)，实际 \(fwPoints)") }
        let fl241 = framework.subjects.first(where: { $0.code == "FL" })?
            .chapters.first(where: { $0.no == "24" })?
            .points.contains(where: { $0.no == "24.1" }) ?? false
        if !fl241 { errors.append("框架缺少法理学 24.1 考点") }
        if cards.contains(where: { $0.subjectCode == "FL" && $0.pointNo == "24.1" }) {
            errors.append("法理学 24.1 不应有卡片")
        }
        let frameworkCodes = Set(framework.subjects.map { $0.code })
        if frameworkCodes != Set(expectedSubjectCards.keys) {
            errors.append("框架科目代码异常：\(frameworkCodes.sorted())")
        }
        return errors
    }
}
