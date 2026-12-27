import Foundation

/// 同步合并规则（满足交换律、结合律、幂等 → 任意顺序多次合并结果一致）：
/// 1. 复习记录：同一张卡以 lastReviewAt 较晚者为准；并列时依次比 reps、stability、difficulty 等。
/// 2. 每日学习量：按 (deviceId, day, subject) 取 study_ms / cards_done 的较大值；
///    不同设备的记录各自保留，统计时相加，因此重复同步不会重复计分钟。
/// 3. 打卡：按日期取并集，auto 取较大值。
/// 4. 28 天计划：以 updatedAt 较晚者为准；旧数据 updatedAt 为 0 时按开始日期、顺延天数等确定性比较。
enum SyncMerge {
    struct MergeStats: Equatable {
        var reviewsTotal: Int = 0
        var reviewsFromRemote: Int = 0
        var dailyRowsFromRemote: Int = 0
        var checkinsFromRemote: Int = 0
        var planFromRemote: Bool = false
    }

    struct MergeResult {
        let snapshot: SyncSnapshot
        let stats: MergeStats
    }

    static func merge(local: SyncSnapshot, remote: SyncSnapshot) -> MergeResult {
        mergeInternal(local, remote, trackStats: true)
    }

    /// 重复应用同一对快照时，不关心统计，只取结果。
    static func mergeQuiet(local: SyncSnapshot, remote: SyncSnapshot) -> SyncSnapshot {
        mergeInternal(local, remote, trackStats: false).snapshot
    }

    private static func mergeInternal(_ local: SyncSnapshot, _ remote: SyncSnapshot, trackStats: Bool) -> MergeResult {
        var reviewsFromRemote = 0
        var reviews: [String: ReviewSync] = [:]
        for r in local.reviews.sorted(by: { $0.cardId < $1.cardId }) {
            reviews[r.cardId] = r
        }
        for r in remote.reviews {
            if let cur = reviews[r.cardId] {
                if reviewNewer(r, cur) {
                    reviews[r.cardId] = r
                    reviewsFromRemote += 1
                }
            } else {
                reviews[r.cardId] = r
                reviewsFromRemote += 1
            }
        }

        var dailyFromRemote = 0
        var dailyMap: [String: [String: DailySync]] = [:]
        func putRow(_ deviceId: String, _ row: DailySync, fromRemote: Bool) {
            var m = dailyMap[deviceId] ?? [:]
            let key = row.day + "|" + row.subject
            if let cur = m[key] {
                let mergedMs = max(cur.ms, row.ms)
                let mergedCards = max(cur.cards, row.cards)
                if mergedMs != cur.ms || mergedCards != cur.cards {
                    m[key] = DailySync(day: cur.day, subject: cur.subject, ms: mergedMs, cards: mergedCards)
                    if fromRemote && (row.ms > cur.ms || row.cards > cur.cards) { dailyFromRemote += 1 }
                }
            } else {
                m[key] = row
                if fromRemote { dailyFromRemote += 1 }
            }
            dailyMap[deviceId] = m
        }
        for d in local.daily {
            for r in d.rows { putRow(d.deviceId, r, fromRemote: false) }
        }
        for d in remote.daily {
            for r in d.rows { putRow(d.deviceId, r, fromRemote: true) }
        }
        let daily: [DeviceDaily] = dailyMap.keys.sorted().compactMap { dev in
            let rows = (dailyMap[dev] ?? [:]).values.sorted { a, b in
                if a.day != b.day { return a.day < b.day }
                return a.subject < b.subject
            }
            return rows.isEmpty ? nil : DeviceDaily(deviceId: dev, rows: rows)
        }

        var checkinsFromRemote = 0
        var checkinMap: [String: Int] = [:]
        for c in local.checkins {
            checkinMap[c.day] = max(checkinMap[c.day] ?? 0, c.auto)
        }
        for c in remote.checkins {
            if let old = checkinMap[c.day] {
                if c.auto > old {
                    checkinMap[c.day] = c.auto
                    checkinsFromRemote += 1
                }
            } else {
                checkinMap[c.day] = c.auto
                checkinsFromRemote += 1
            }
        }
        let checkins = checkinMap.keys.sorted().map { CheckinSync(day: $0, auto: checkinMap[$0] ?? 0) }

        var planFromRemote = false
        let plan: PlanSync?
        if local.plan == nil {
            plan = remote.plan
            if remote.plan != nil && trackStats { planFromRemote = true }
        } else if remote.plan == nil {
            plan = local.plan
        } else if let rp = remote.plan, let lp = local.plan, planNewer(rp, lp) {
            plan = rp
            if trackStats { planFromRemote = true }
        } else {
            plan = local.plan
        }

        // 步骤进度：同一份计划下按步取并集（已完成优先、开始时间取早）；
        // 计划被「重新开始」时（updatedAt 更新），开始时间早于该时刻的旧步骤视为上一轮计划，丢弃。
        let cutoff = plan?.updatedAt ?? 0
        var stepMap: [Int: PlanStepSync] = [:]
        func addStep(_ s: PlanStepSync) {
            if cutoff > 0 && s.startedAt < cutoff { return }
            if let cur = stepMap[s.step] {
                let completed = [cur.completedAt, s.completedAt].compactMap { $0 }.max()
                let ids = Array(Set(cur.snapshotIds + s.snapshotIds)).sorted()
                stepMap[s.step] = PlanStepSync(
                    step: s.step,
                    startedAt: min(cur.startedAt, s.startedAt),
                    completedAt: completed,
                    snapshotIds: ids
                )
            } else {
                stepMap[s.step] = s
            }
        }
        for s in local.steps { addStep(s) }
        for s in remote.steps { addStep(s) }
        let steps = stepMap.values.sorted { $0.step < $1.step }

        let merged = SyncSnapshot(
            schema: SyncSchema.schema,
            version: SyncSchema.version,
            exportedAt: max(local.exportedAt, remote.exportedAt),
            deviceId: local.deviceId,
            reviews: reviews.values.sorted { $0.cardId < $1.cardId },
            plan: plan,
            steps: steps,
            checkins: checkins,
            daily: daily,
            appVersion: local.appVersion
        )
        let stats: MergeStats
        if trackStats {
            stats = MergeStats(
                reviewsTotal: merged.reviews.count,
                reviewsFromRemote: reviewsFromRemote,
                dailyRowsFromRemote: dailyFromRemote,
                checkinsFromRemote: checkinsFromRemote,
                planFromRemote: planFromRemote
            )
        } else {
            stats = MergeStats()
        }
        return MergeResult(snapshot: merged, stats: stats)
    }

    /// 远端记录是否应覆盖当前记录（同一张卡）。
    static func reviewNewer(_ candidate: ReviewSync, _ current: ReviewSync) -> Bool {
        reviewOrder(candidate, current) > 0
    }

    private static func cmp<T: Comparable>(_ a: T, _ b: T) -> Int {
        if a < b { return -1 }
        if a > b { return 1 }
        return 0
    }

    private static func reviewOrder(_ a: ReviewSync, _ b: ReviewSync) -> Int {
        var c = cmp(a.lastReviewAt ?? Int.min, b.lastReviewAt ?? Int.min)
        if c != 0 { return c }
        c = cmp(a.reps, b.reps)
        if c != 0 { return c }
        c = cmp(a.stability, b.stability)
        if c != 0 { return c }
        c = cmp(a.difficulty, b.difficulty)
        if c != 0 { return c }
        c = cmp(a.lastMs, b.lastMs)
        if c != 0 { return c }
        c = cmp(a.lastGrade ?? "", b.lastGrade ?? "")
        if c != 0 { return c }
        c = cmp(a.lapses, b.lapses)
        if c != 0 { return c }
        c = cmp(a.dueAt ?? Int.min, b.dueAt ?? Int.min)
        return c
    }

    /// 远端计划是否应覆盖当前计划。
    static func planNewer(_ candidate: PlanSync, _ current: PlanSync) -> Bool {
        var c = cmp(candidate.updatedAt, current.updatedAt)
        if c != 0 { return c > 0 }
        c = cmp(candidate.startDate, current.startDate)
        if c != 0 { return c > 0 }
        c = cmp(candidate.offsetDays, current.offsetDays)
        if c != 0 { return c > 0 }
        c = cmp(candidate.currentDay, current.currentDay)
        if c != 0 { return c > 0 }
        return false
    }
}
