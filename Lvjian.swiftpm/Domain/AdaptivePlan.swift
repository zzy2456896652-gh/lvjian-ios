import Foundation

/// 自适应 28 天计划（「自动滚动 + 按实际速度配平」），对应安卓 domain/AdaptivePlan.kt。
///
/// 规则：
/// - 计划第 s 天（1..28）是一个「步骤」；只有该步范围被背完才进入下一步，没背完就自动留到今天继续；
///   提前背完可当天进入下一步。步骤进度保存在本地 `steps`。
/// - 普通步骤（CARDS）：范围卡池中，`lastReviewAt > 步骤开始时间` 的卡算本步已完成；剩余卡片即本步待背池。
/// - 错点整理日（D21）：步骤开始时冻结当时的错点快照，快照里的卡全部不再是错点（★/△）才算完成。
/// - 结课自测日（D28）：全库范围内，本步开始后抽测满 60 张（每科约 20 张）即完成。
/// - 速度配平：按最近 7 个自然日的实际学习记录（有学习的天）求日均张数 / 时长，估算完成日期，
///   并与原计划结束日对比给出提前/落后天数。
enum AdaptivePlan {
    static let LAST_STEP = 28
    static let FINAL_SELF_TEST_CARDS = 60
    static let PACE_WINDOW_DAYS = 7

    struct Evaluation {
        /// 本步是否已达成完成条件
        let complete: Bool
        /// 本步目标量（卡池张数 / 错点快照条数 / 结课自测 60）
        let total: Int
        /// 本步已完成量
        let done: Int
        /// 本步剩余待背卡片（作为今日抽卡池）
        let remaining: [Card]
    }

    struct Pace {
        /// 统计窗口内有学习记录的天数
        let activeDays: Int
        /// 近 7 天日均背卡张数（无记录为 0）
        let cardsPerDay: Int
        /// 近 7 天日均学习时长（毫秒）
        let msPerDay: Int
        /// 按当前速度还需的学习日数（已完成为 0；无记录为 nil）
        let etaDays: Int?
        /// 按当前速度预计完成日期（无记录为 nil）
        let etaDate: Date?
        /// 预计完成日 − 原计划结束日（正 = 晚于原计划，负 = 早于原计划；无记录为 nil）
        let behindDays: Int?
    }

    static func isMistake(_ state: ReviewState?) -> Bool {
        guard let g = state?.lastGrade else { return false }
        return g == Grade.forgot.key || g == Grade.fuzzy.key
    }

    /// 当前所有错点卡片 id（按 id 排序，作为 D21 快照）。
    static func snapshotMistakeIds(cards: [Card], states: [String: ReviewState]) -> [String] {
        cards.filter { isMistake(states[$0.id]) }.map { $0.id }.sorted()
    }

    /// 是否是结课自测步（全库 scope 的最后一天）。
    static func isFinalSelfTest(_ day: PlanDay) -> Bool {
        day.taskKind == .cards && day.scopes.count == 1 && (day.scopes.first?.isAll ?? false)
    }

    /// 首次初始化（新装 / 从旧版升级）时的起始步骤：
    /// 找到最早的「还有未学卡（从未复习过）」的范围步；若全部范围都已学过，则退回按日历算出的天数。
    /// 这样从旧版升级时不会按日历硬跳，也不会把已经学过的范围重来一遍。
    static func initialStep(cards: [Card], states: [String: ReviewState], calendarDay: Int) -> Int {
        var d = 1
        while d < LAST_STEP {
            let day = Plan.dayOf(d)
            if day.taskKind == .mistakesOnly || isFinalSelfTest(day) {
                d += 1
                continue
            }
            let pool = Plan.buildPool(cards: cards, planDay: day)
            if pool.isEmpty {
                d += 1
                continue
            }
            if pool.contains(where: { states[$0.id]?.lastReviewAt == nil }) {
                return d
            }
            d += 1
        }
        return min(max(calendarDay, 1), LAST_STEP)
    }

    static func evaluate(row: PlanStepRow, index: CardIndex, states: [String: ReviewState]) -> Evaluation {
        let day = Plan.dayOf(row.step)
        let t0 = row.startedAt
        if day.taskKind == .mistakesOnly {
            let pool: [Card] = row.snapshotIds
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .compactMap { index.byId[$0] }
            let remaining = pool.filter { isMistake(states[$0.id]) }
            return Evaluation(
                complete: remaining.isEmpty,
                total: pool.count,
                done: pool.count - remaining.count,
                remaining: remaining
            )
        }
        if isFinalSelfTest(day) {
            let pool = index.all.sorted(by: Plan.canonicalLess)
            let remaining = pool.filter { (states[$0.id]?.lastReviewAt ?? Int.min) <= t0 }
            let covered = pool.count - remaining.count
            let total = min(FINAL_SELF_TEST_CARDS, pool.count)
            return Evaluation(
                complete: covered >= total,
                total: total,
                done: min(covered, total),
                remaining: remaining
            )
        }
        let pool = Plan.buildPool(cards: index.all, planDay: day)
        let remaining = pool.filter { (states[$0.id]?.lastReviewAt ?? Int.min) <= t0 }
        return Evaluation(
            complete: remaining.isEmpty,
            total: pool.count,
            done: pool.count - remaining.count,
            remaining: remaining
        )
    }

    /// 后续步骤预计要投入的「张数」：用于按速度估算完成日期（错点步按当前错点数估）。
    static func futureUnits(step: Int, cards: [Card], mistakesNow: Int) -> Int {
        let day = Plan.dayOf(step)
        if day.taskKind == .mistakesOnly { return mistakesNow }
        if isFinalSelfTest(day) { return min(FINAL_SELF_TEST_CARDS, cards.count) }
        return Plan.buildPool(cards: cards, planDay: day).count
    }

    /// 预计完成日的可读写法：同年省略年份，跨年带上年份。
    static func etaLabel(_ eta: Date, today: Date) -> String {
        if DateUtil.year(eta) == DateUtil.year(today) {
            return "\(DateUtil.month(eta)) 月 \(DateUtil.day(eta)) 日"
        }
        return "\(DateUtil.year(eta)) 年 \(DateUtil.month(eta)) 月 \(DateUtil.day(eta)) 日"
    }

    /// 较原计划提前 / 落后的可读文案；超过一年时按年取整显示。
    static func behindLabel(_ days: Int) -> String {
        if days == 0 { return "与原计划一致" }
        if days > 0 { return "较原计划晚 " + spanText(days) }
        return "较原计划早 " + spanText(-days)
    }

    private static func spanText(_ days: Int) -> String {
        days >= 365 ? "\(days / 365) 年多" : "\(days) 天"
    }

    /// 原计划（基准）结束日：开始日 + 27 天 + 手动顺延天数。
    static func baselineEnd(startDate: Date, offsetDays: Int) -> Date {
        DateUtil.addDays(startDate, (LAST_STEP - 1) + max(offsetDays, 0))
    }

    /// 速度与完成日期估算。
    /// 统计窗口：昨天往前数的 7 个自然日；若窗口内无记录而今天已有学习，则按今天单日估算。
    static func pace(
        today: Date,
        logs: [DailyLog],
        activeStep: Int,
        currentRemainingUnits: Int,
        cards: [Card],
        mistakesNow: Int,
        baselineEnd: Date
    ) -> Pace {
        var agg: [String: (cards: Int, ms: Int)] = [:]
        for log in logs {
            let cur = agg[log.day] ?? (0, 0)
            agg[log.day] = (cur.cards + log.cardsDone, cur.ms + log.studyMs)
        }
        var active: [String] = []
        var i = 1
        while i <= PACE_WINDOW_DAYS {
            let key = DateUtil.dayString(DateUtil.addDays(today, -i))
            if (agg[key]?.cards ?? 0) > 0 { active.append(key) }
            i += 1
        }
        if active.isEmpty {
            let key = DateUtil.dayString(today)
            if let t = agg[key], t.cards > 0 { active = [key] }
        }
        let activeDays = active.count
        let cardsPerDay: Int
        let msPerDay: Int
        if activeDays > 0 {
            cardsPerDay = active.reduce(0) { $0 + (agg[$1]?.cards ?? 0) } / activeDays
            msPerDay = active.reduce(0) { $0 + (agg[$1]?.ms ?? 0) } / activeDays
        } else {
            cardsPerDay = 0
            msPerDay = 0
        }
        var etaDays: Int? = nil
        var etaDate: Date? = nil
        var behindDays: Int? = nil
        if activeDays > 0 && cardsPerDay > 0 {
            var units = max(0, currentRemainingUnits)
            if activeStep <= LAST_STEP {
                var s = activeStep + 1
                while s <= LAST_STEP {
                    units += futureUnits(step: s, cards: cards, mistakesNow: mistakesNow)
                    s += 1
                }
            }
            let days = units <= 0 ? 0 : (units + cardsPerDay - 1) / cardsPerDay
            let date = DateUtil.addDays(today, max(1, days) - 1)
            etaDays = days
            etaDate = date
            behindDays = DateUtil.daysBetween(baselineEnd, date)
        }
        return Pace(
            activeDays: activeDays, cardsPerDay: cardsPerDay, msPerDay: msPerDay,
            etaDays: etaDays, etaDate: etaDate, behindDays: behindDays
        )
    }
}
