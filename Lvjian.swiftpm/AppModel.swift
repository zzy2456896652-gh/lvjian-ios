import Combine
import Foundation
import SwiftUI
import UIKit

enum Screen: Equatable {
    case home, today, framework, mistakes, stats, settings, sync, study
}

struct StudyResult: Equatable {
    let card: Card
    let grade: Grade
    let rawMs: Int
    let factor: Double
    let score: Double
    let loggedMs: Int
}

struct StudySession: Equatable {
    var deck: [Card]
    var idx: Int = 0
    var revealed: Bool = false
    var done: Bool = false
    var results: [StudyResult] = []
    var startedAtMs: Int = 0

    var current: Card? {
        if done { return nil }
        return idx >= 0 && idx < deck.count ? deck[idx] : nil
    }

    var sessionPct: Int {
        let n = deck.count
        if n == 0 { return 0 }
        let sum = results.reduce(0.0) { $0 + $1.score }
        return min(max(Int((sum / Double(n) * 100.0).rounded()), 0), 100)
    }

    var estimatedMinutes: Int {
        let ms = results.reduce(0) { $0 + $1.loggedMs }
        return max(1, Int((Double(ms) / 60000.0).rounded()))
    }
}

/// 由本地状态实时派生出的全部只读业务数据。
struct Derived {
    let totals: Totals
    let subjects: [SubjectSummary]
    let framework: [SubjectFrameworkView]
    let mistakes: [MistakeItem]
    let frameworkChapterCount: Int
    let frameworkPointCount: Int
    let dayIndex: Int
    let effectiveDay: Int
    let planStarted: Bool
    let planFinished: Bool
    let freeMode: Bool
    let planDay: PlanDay?
    let todayPool: [Card]
    let todayTaskTotal: Int
    let todayDone: Int
    /// 今日已学卡片数（按卡去重，用于学习统计）
    let todayReviewed: Int
    /// 当前计划步骤：1..28；29 = 28 步全部完成（自由复习）
    let planStep: Int
    /// 已完成的步骤数
    let stepsCompleted: Int
    /// 当前步骤开始时间（毫秒）；只有这之后复习过的卡才计入本步
    let stepStartedAt: Int
    /// 本步已完成 / 本步目标（计划进度以步骤为准，不再按日历清零）
    let stepDone: Int
    let stepTotal: Int
    /// 按日历算的原计划天数（仅作对照，可为负数或 >28）
    let calendarDay: Int
    /// 原计划基准结束日
    let baselineEnd: Date
    /// 近 7 天日均背卡数 / 时长；nil = 近 7 天无学习记录
    let recentPaceCards: Int?
    let recentPaceMs: Int?
    /// 按近期速度还需的学习日数 / 预计完成日 / 较原计划晚(+)早(-)天数
    let etaDays: Int?
    let etaDate: Date?
    let planBehindDays: Int?
    let todayMs: Int
    let totalMs: Int
    let checkedInToday: Bool
    let streak: Int
    let planStart: Date?
    let planOffsetDays: Int
    /// 以 "yyyy-MM-dd" 为键的每日学习毫秒（各设备相加）
    let dailyMs: [String: Int]
    let calendar: CalendarData
    let avgDailyMs: Int
    let perPointAvgSeconds: Int
    let week: Plan.WeekInfo
    let reviewStates: [String: ReviewState]
    let frameworkDto: FrameworkFile
    let totalFrameworkCards: Int
}

struct BaiduAuthFlow: Equatable {
    let userCode: String
    let authorizeUrl: String
    let expiresAtMs: Int
}

struct ToastItem: Equatable, Identifiable {
    let id: Int
    let text: String
}

struct SyncUiState: Equatable {
    var authorized: Bool = false
    var userName: String = ""
    var lastSyncMs: Int = 0
    /// 正在读取云端 / 上传（同步进行中）
    var busy: Bool = false
    /// 设备码授权进行中（展示授权码等待用户在浏览器确认）
    var authFlow: BaiduAuthFlow? = nil
    var message: String? = nil
    var messageIsError: Bool = false
}

@MainActor
final class AppModel: ObservableObject {
    // ---------- 加载与导航 ----------
    @Published var loading = true
    @Published var loadError: String?
    @Published var screen: Screen = .home
    @Published var menuOpen = false

    // ---------- 偏好 ----------
    @Published var themeMode: ThemeMode = .day
    @Published var groupSize: Int = 15
    @Published var reduceMotion: Bool = false

    // ---------- 时钟 ----------
    @Published var today: Date = DateUtil.startOfDay(Date())
    @Published var hour: Int = DateUtil.hour(Date())

    // ---------- 业务数据 ----------
    @Published var derived: Derived?
    @Published var session: StudySession?
    @Published var syncUi = SyncUiState()
    /// 自动同步开关（连接百度网盘后生效）：打开 App 自动拉取，学习后自动上传。
    @Published var autoSync = true
    /// 零界面模式（默认开）：打开即入背卡，只有内容与藏起来的手势。
    @Published var zeroUi = true
    /// 耳语朗读（零界面下自动读题与释义，可熄屏听背）。
    @Published var ttsEnabled = false
    @Published var toast: ToastItem?

    // ---------- 本地存储（内部可见，供同步扩展读写） ----------
    var cards: [Card] = []
    var framework: FrameworkFile = FrameworkFile(subjects: [])
    var cardIndex: CardIndex?
    var reviews: [String: ReviewState] = [:]
    var dailyLogs: [DailyLog] = []
    var checkins: [String: Checkin] = [:]
    var plan: PlanState?
    /// 自适应计划步骤进度（step 1..28）
    var steps: [PlanStepRow] = []
    var deviceId: String = ""

    let settings = Settings()
    let persistence = Persistence()
    let client: BaiduNetdiskClient

    // ---------- 私有运行时 ----------
    private var toastSeq = 0
    private var authTask: Task<Void, Never>?
    /// 自动同步的防抖任务 / 最近一次自动尝试时间 / 是否有尚未上传的本地改动
    private var autoSyncTask: Task<Void, Never>?
    private var lastAutoSyncAtMs: Int = 0
    private var pendingPush = false
    /// 零界面自动进入时，等首次交互再开始计时（打开后没碰就不计时）。
    private var pendingArm = false
    /// 无操作超时看门狗任务：到点暂停本卡计时，任意交互恢复。
    private var idleTask: Task<Void, Never>?
    private var idlePaused = false

    // 卡片计时（进入可见状态开始、评分结束、退后台/离屏暂停）
    private var cardShownAt: Int = 0
    private var pausedAt: Int?
    private var pausedAccum: Int = 0
    private var committing = false

    init() {
        client = BaiduNetdiskClient()
        start()
    }

    // ---------- 启动 ----------

    func start() {
        loading = true
        loadError = nil
        do {
            let content = try ContentLoader.loadAll()
            cards = content.cards
            framework = content.framework
            cardIndex = CardIndex(cards: content.cards)
        } catch {
            loading = false
            loadError = error.localizedDescription
            return
        }

        var state = persistence.load() ?? PersistedState(deviceId: Self.newDeviceId())
        if state.deviceId.isEmpty { state.deviceId = Self.newDeviceId() }
        deviceId = state.deviceId
        var reviewMap: [String: ReviewState] = [:]
        for r in state.reviews { reviewMap[r.cardId] = r }
        reviews = reviewMap
        dailyLogs = state.dailyLogs
        var checkinMap: [String: Checkin] = [:]
        for c in state.checkins { checkinMap[c.day] = c }
        checkins = checkinMap
        plan = state.plan
        steps = state.steps ?? []

        themeMode = settings.themeMode
        groupSize = settings.groupSize
        reduceMotion = settings.reduceMotion
        let s = settings.baiduSession
        syncUi.authorized = s.authorized
        syncUi.userName = s.userName
        syncUi.lastSyncMs = s.lastSyncMs
        autoSync = settings.baiduAutoSync
        zeroUi = settings.zeroUi
        ttsEnabled = settings.ttsEnabled

        // 自适应计划初始化：新装从第 1 步开始；从旧版升级时按实际已学覆盖找到最早的未学范围
        let now = DateUtil.nowMs()
        if plan == nil {
            plan = PlanState(startDate: DateUtil.dayString(today), offsetDays: 0, currentDay: 1, updatedAt: now)
            steps = [PlanStepRow(step: 1, startedAt: now, completedAt: nil, snapshotIds: "")]
        } else if steps.isEmpty, let p = plan {
            let planStart = Fmt.parseIso(p.startDate) ?? today
            let calDay = Plan.dayIndex(startDate: planStart, today: today, offsetDays: p.offsetDays)
            let startStep = AdaptivePlan.initialStep(cards: cards, states: reviews, calendarDay: calDay)
            var rows: [PlanStepRow] = []
            if startStep > 1 {
                for s in 1..<startStep {
                    rows.append(PlanStepRow(step: s, startedAt: now, completedAt: now, snapshotIds: ""))
                }
            }
            let snap = Plan.dayOf(startStep).taskKind == .mistakesOnly
                ? AdaptivePlan.snapshotMistakeIds(cards: cards, states: reviews).joined(separator: ",")
                : ""
            rows.append(PlanStepRow(step: startStep, startedAt: now, completedAt: nil, snapshotIds: snap))
            steps = rows
        }
        advanceSteps(now)

        save()
        rebuildDerived()
        loading = false
        // 启动时自动拉取一次云端进度（已连接且开启自动同步）
        if syncUi.authorized && autoSync { scheduleAutoSync(immediate: true) }
    }

    func retry() { start() }

    private static func newDeviceId() -> String {
        String(UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased().prefix(16))
    }

    // ---------- 落盘 ----------

    func save() {
        var st = PersistedState(deviceId: deviceId)
        st.reviews = Array(reviews.values)
        st.dailyLogs = dailyLogs
        st.checkins = Array(checkins.values)
        st.plan = plan
        st.steps = steps
        persistence.save(st)
    }

    // ---------- 派生数据 ----------

    func rebuildDerived() {
        guard let index = cardIndex else { return }
        let today = self.today
        let fw = framework
        let states = reviews
        let planStart = Fmt.parseIso(plan?.startDate) ?? today
        let offset = plan?.offsetDays ?? 0
        // 原日历基准天数：只用于「较原计划领先/落后」对照，不再决定今天背什么
        let dayIndex = Plan.dayIndex(startDate: planStart, today: today, offsetDays: offset)
        let baselineEnd = AdaptivePlan.baselineEnd(startDate: planStart, offsetDays: offset)
        let sortedSteps = steps.sorted { $0.step < $1.step }
        let activeRow = sortedSteps.first { $0.completedAt == nil }
        let lastStep = sortedSteps.last
        let allDone = activeRow == nil && lastStep != nil && lastStep!.completedAt != nil
            && lastStep!.step >= AdaptivePlan.LAST_STEP
        let planStep: Int
        if let row = activeRow {
            planStep = row.step
        } else if allDone {
            planStep = AdaptivePlan.LAST_STEP + 1
        } else {
            // 尚未初始化时的兜底
            planStep = min(max(dayIndex, 1), AdaptivePlan.LAST_STEP)
        }
        let freeMode = planStep > AdaptivePlan.LAST_STEP
        let effectiveDay = min(max(planStep, 1), AdaptivePlan.LAST_STEP)
        let planStarted = plan != nil || !sortedSteps.isEmpty
        let planFinished = freeMode
        let planDay: PlanDay? = Plan.days[effectiveDay - 1]

        let mistakes = MasteryCalculator.mistakes(index, states)
        let eval: AdaptivePlan.Evaluation? =
            (!freeMode && activeRow != nil) ? AdaptivePlan.evaluate(row: activeRow!, index: index, states: states) : nil
        let todayPool: [Card]
        let stepDone: Int
        let stepTotal: Int
        if freeMode || activeRow == nil {
            // 28 步全部完成（或兜底）：自由复习，按今日已背计算进度
            todayPool = index.all.sorted(by: Plan.canonicalLess)
            stepTotal = todayPool.count
            stepDone = todayPool.filter { isSameDay(states[$0.id]?.lastReviewAt, today) }.count
        } else {
            todayPool = eval!.remaining
            stepDone = eval!.done
            stepTotal = eval!.total
        }
        let todayReviewed = states.values.filter { isSameDay($0.lastReviewAt, today) }.count
        let stepsCompleted = sortedSteps.filter { $0.completedAt != nil }.count
        let stepStartedAt = activeRow?.startedAt ?? 0
        let remainingUnits: Int = (freeMode || activeRow == nil) ? 0 : max(stepTotal - stepDone, 0)
        let pace = AdaptivePlan.pace(
            today: today, logs: dailyLogs, activeStep: planStep,
            currentRemainingUnits: remainingUnits, cards: cards,
            mistakesNow: mistakes.count, baselineEnd: baselineEnd
        )

        let todayStr = DateUtil.dayString(today)
        let dailyMs = Self.dailyMsByDay(dailyLogs)
        let totalMs = dailyMs.values.reduce(0, +)
        let todayMs = dailyMs[todayStr] ?? 0
        let checkinDays = Set(checkins.keys)
        let totals = MasteryCalculator.totals(index, states)
        let subjects = MasteryCalculator.subjectSummaries(index, states, dailyLogs)
        let frameworkViews = MasteryCalculator.buildFramework(fw.subjects, index, states)
        let calendar = CalendarBuilder.build(dailyMs: dailyMs, today: today, planStart: planStart)
        let week = Plan.weekOf(effectiveDay)
        let avgDaily = totalMs / max(1, dayIndex)
        let perPointSec = totals.learned > 0 ? Int((Double(totalMs) / 1000.0 / Double(totals.learned)).rounded()) : 0

        derived = Derived(
            totals: totals,
            subjects: subjects,
            framework: frameworkViews,
            mistakes: mistakes,
            frameworkChapterCount: fw.subjects.reduce(0) { $0 + $1.chapters.count },
            frameworkPointCount: fw.subjects.reduce(0) { $0 + $1.chapters.reduce(0) { $0 + $1.points.count } },
            dayIndex: dayIndex,
            effectiveDay: effectiveDay,
            planStarted: planStarted,
            planFinished: planFinished,
            freeMode: freeMode,
            planDay: planDay,
            todayPool: todayPool,
            todayTaskTotal: stepTotal,
            todayDone: stepDone,
            todayReviewed: todayReviewed,
            planStep: planStep,
            stepsCompleted: stepsCompleted,
            stepStartedAt: stepStartedAt,
            stepDone: stepDone,
            stepTotal: stepTotal,
            calendarDay: dayIndex,
            baselineEnd: baselineEnd,
            recentPaceCards: pace.activeDays > 0 ? pace.cardsPerDay : nil,
            recentPaceMs: pace.activeDays > 0 ? pace.msPerDay : nil,
            etaDays: pace.etaDays,
            etaDate: pace.etaDate,
            planBehindDays: pace.behindDays,
            todayMs: todayMs,
            totalMs: totalMs,
            checkedInToday: checkinDays.contains(todayStr),
            streak: StreakCalculator.streak(checkedDays: checkinDays, today: today),
            planStart: planStart,
            planOffsetDays: offset,
            dailyMs: dailyMs,
            calendar: calendar,
            avgDailyMs: avgDaily,
            perPointAvgSeconds: perPointSec,
            week: week,
            reviewStates: states,
            frameworkDto: fw,
            totalFrameworkCards: cards.count
        )
    }

    private static func dailyMsByDay(_ logs: [DailyLog]) -> [String: Int] {
        var map: [String: Int] = [:]
        for log in logs {
            guard DateUtil.parseDay(log.day) != nil else { continue }
            map[log.day, default: 0] += log.studyMs
        }
        return map
    }

    private func isSameDay(_ ms: Int?, _ date: Date) -> Bool {
        guard let ms = ms else { return false }
        return DateUtil.dayString(DateUtil.date(ms: ms)) == DateUtil.dayString(date)
    }

    // ---------- 时钟 ----------

    func refreshClock() {
        let now = Date()
        let newToday = DateUtil.startOfDay(now)
        let newHour = DateUtil.hour(now)
        if newToday != today || newHour != hour {
            today = newToday
            hour = newHour
            rebuildDerived()
        }
    }

    // ---------- 导航 ----------

    func go(_ target: Screen) {
        if target == .study {
            startOrResumeStudy()
            return
        }
        if screen == .study { stopCardTimer() }
        if screen == .sync && target != .sync { cancelBaiduAuth(silent: true) }
        screen = target
        menuOpen = false
    }

    func goHome() {
        let from = screen
        if from == .study { stopCardTimer() }
        if from == .sync { cancelBaiduAuth(silent: true) }
        screen = .home
        menuOpen = false
        // 零界面：从子页返回时直接回到背卡；从背卡返回则停在「暂歇」屏
        if zeroUi && from != .home && from != .study {
            enterZeroStudy(quiet: true)
        }
    }

    /// 零界面：打开 App（数据就绪后）自动进入当前第一张卡；由界面层在启动时调用。
    func autoEnterZeroStudyOnLaunch() {
        if zeroUi && screen == .home && !menuOpen {
            enterZeroStudy(quiet: true, armNow: false)
        }
    }

    /// 零界面：完成一轮后轻点 —— 若有下一组/下一步则继续，否则回到「暂歇/今日已毕」屏。
    func continueAfterDone() {
        guard let cur = session, cur.done, let derived = derived else { return }
        let pool = derived.todayPool
        let deck = pool.isEmpty ? [] : MasteryCalculator.pickDeck(pool, derived.reviewStates, size: groupSize)
        if deck.isEmpty {
            screen = .home
            menuOpen = false
            return
        }
        let now = DateUtil.nowMs()
        session = StudySession(deck: deck, startedAtMs: now)
        startCardTimer(now)
        screen = .study
        menuOpen = false
    }

    /// 零界面内部：静默进入/恢复背卡，不弹提示。
    private func enterZeroStudy(quiet: Bool, armNow: Bool = true) {
        guard let derived = derived else { return }
        if let cur = session, !cur.done {
            if armNow { startCardTimer() } else { pendingArm = true }
            screen = .study
            menuOpen = false
            return
        }
        let pool = derived.todayPool
        if pool.isEmpty {
            if !quiet {
                if !derived.planStarted || derived.planDay == nil {
                    showToast("28 天计划尚未开始")
                } else if derived.planDay?.taskKind == .mistakesOnly {
                    showToast("本步错点已清空，去知识框架挑下一章吧")
                } else {
                    showToast("本步已背完，明天见或去「学习统计」看看")
                }
            }
            return
        }
        let deck = MasteryCalculator.pickDeck(pool, derived.reviewStates, size: groupSize)
        if deck.isEmpty { return }
        let now = DateUtil.nowMs()
        session = StudySession(deck: deck, startedAtMs: now)
        if armNow { startCardTimer(now) } else { pendingArm = true }
        screen = .study
        menuOpen = false
    }

    func openMenu() { menuOpen = true }
    func closeMenu() { menuOpen = false }

    // ---------- 轻提示 ----------

    func showToast(_ text: String) {
        toastSeq += 1
        toast = ToastItem(id: toastSeq, text: text)
    }

    func clearToast(_ id: Int) {
        if toast?.id == id { toast = nil }
    }

    // ---------- 主题 / 设置 ----------

    func toggleTheme() {
        let night = themeMode.isNightAt(hour: hour)
        setThemeMode(night ? .day : .night)
    }

    func setThemeMode(_ mode: ThemeMode) {
        settings.themeMode = mode
        themeMode = mode
    }

    func setGroupSize(_ size: Int) {
        settings.groupSize = size
        groupSize = settings.groupSize
    }

    func setReduceMotion(_ value: Bool) {
        settings.reduceMotion = value
        reduceMotion = value
    }

    func setZeroUi(_ value: Bool) {
        settings.zeroUi = value
        zeroUi = value
    }

    func setTtsEnabled(_ value: Bool) {
        settings.ttsEnabled = value
        ttsEnabled = value
    }

    // ---------- 签到 / 计划 ----------

    func checkIn() {
        guard let derived = derived, !derived.checkedInToday else { return }
        let todayStr = DateUtil.dayString(today)
        let newStreak = derived.streak + 1
        if checkins[todayStr] == nil {
            checkins[todayStr] = Checkin(day: todayStr, auto: 0)
        }
        save()
        rebuildDerived()
        scheduleAutoSync()
        showToast("签到成功 · 已连续 \(newStreak) 天")
    }

    func setPlanStartToday() {
        let now = DateUtil.nowMs()
        plan = PlanState(startDate: DateUtil.dayString(today), offsetDays: 0, currentDay: 1, updatedAt: now)
        steps = [PlanStepRow(step: 1, startedAt: now, completedAt: nil, snapshotIds: "")]
        advanceSteps(now)
        save()
        rebuildDerived()
        scheduleAutoSync()
        showToast("28 天计划已从今天开始")
    }

    /// 手动把「原计划基准」整体后移：只影响预计完成日对照，不再决定今天该背什么；
    /// 不改 updatedAt，避免与「重新开始」的同步比较混淆。
    func postponePlan() {
        guard var cur = plan else { return }
        cur.offsetDays = max(cur.offsetDays + 1, 0)
        plan = cur
        save()
        rebuildDerived()
        scheduleAutoSync()
        showToast("计划已顺延 1 天")
    }

    // ---------- 自适应计划：步骤推进 ----------

    private func snapshotFor(_ step: Int) -> String {
        if Plan.dayOf(step).taskKind == .mistakesOnly {
            return AdaptivePlan.snapshotMistakeIds(cards: cards, states: reviews).joined(separator: ",")
        }
        return ""
    }

    /// 步骤推进：当前步骤达成完成条件 → 记完成时间 → 开启下一步（D21 冻结此刻错点快照）；
    /// 若下一步也立即满足（如 D21 没有错点），继续推进。
    private func advanceSteps(_ nowMs: Int) {
        guard let index = cardIndex else { return }
        var guardCount = 0
        while guardCount < 40 {
            guardCount += 1
            steps.sort { $0.step < $1.step }
            if steps.isEmpty { return }
            guard let activeIdx = steps.firstIndex(where: { $0.completedAt == nil }) else {
                // 已完成的步骤之后如果还没有下一步，补建（例如同步合并后）
                if let last = steps.last, last.step < AdaptivePlan.LAST_STEP, last.completedAt != nil {
                    let next = last.step + 1
                    steps.append(PlanStepRow(step: next, startedAt: nowMs, completedAt: nil, snapshotIds: snapshotFor(next)))
                    continue
                }
                return
            }
            let active = steps[activeIdx]
            if active.step > AdaptivePlan.LAST_STEP {
                steps[activeIdx].completedAt = nowMs
                continue
            }
            let eval = AdaptivePlan.evaluate(row: active, index: index, states: reviews)
            if !eval.complete { return }
            steps[activeIdx].completedAt = nowMs
            let next = active.step + 1
            if next <= AdaptivePlan.LAST_STEP && !steps.contains(where: { $0.step == next }) {
                steps.append(PlanStepRow(step: next, startedAt: nowMs, completedAt: nil, snapshotIds: snapshotFor(next)))
            }
        }
    }

    // ---------- 背卡 ----------

    private func startCardTimer(_ now: Int = DateUtil.nowMs()) {
        cardShownAt = now
        pausedAt = nil
        pausedAccum = 0
        idlePaused = false
        pendingArm = false
        armIdleWatchdog()
    }

    private func stopCardTimer() {
        cardShownAt = 0
        pausedAt = nil
        pausedAccum = 0
        idlePaused = false
        pendingArm = false
        idleTask?.cancel()
        idleTask = nil
    }

    /// 交互后一段时间无操作 → 暂停本卡计时（挂机/走神的空档不计入时长）。
    private func armIdleWatchdog() {
        idleTask?.cancel()
        if cardShownAt == 0 { return }
        idleTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 45_000_000_000)
            if Task.isCancelled { return }
            guard let self = self else { return }
            if self.cardShownAt != 0 && self.pausedAt == nil {
                self.pausedAt = DateUtil.nowMs()
                self.idlePaused = true
            }
        }
    }

    /// 任意用户交互：首次交互开始计时 / 挂机恢复计时，并重置无操作看门狗。
    func onUserInteraction() {
        let now = DateUtil.nowMs()
        if pendingArm && cardShownAt == 0 {
            pendingArm = false
            startCardTimer(now)
            return
        }
        if idlePaused, let p = pausedAt {
            pausedAccum += max(now - p, 0)
            pausedAt = nil
            idlePaused = false
        }
        armIdleWatchdog()
    }

    private func elapsedNow(_ now: Int = DateUtil.nowMs()) -> Int {
        if cardShownAt == 0 { return 0 }
        let end = pausedAt ?? now
        return max(end - cardShownAt - pausedAccum, 0)
    }

    /// App 退后台 / 锁屏：暂停本卡计时；还有没上传的改动就尽快推一次。
    func onAppBackground() {
        idleTask?.cancel()
        idleTask = nil
        if let s = session, !s.done, cardShownAt != 0, pausedAt == nil {
            pausedAt = DateUtil.nowMs()
        }
        pushOnBackground()
    }

    /// 回前台：继续计时并刷新本地日期 / 小时；并自动拉取一次云端进度。
    func onAppForeground() {
        refreshClock()
        if let p = pausedAt, !idlePaused {
            pausedAccum += max(DateUtil.nowMs() - p, 0)
            pausedAt = nil
        }
        if screen != .study { stopCardTimer() }
        scheduleAutoSync(immediate: true)
    }

    func startOrResumeStudy() {
        guard let derived = derived else { return }
        if let cur = session, !cur.done, cur.idx > 0 {
            startCardTimer()
            screen = .study
            menuOpen = false
            return
        }
        let pool = derived.todayPool
        if pool.isEmpty {
            if !derived.planStarted || derived.planDay == nil {
                showToast("28 天计划尚未开始")
            } else if derived.planDay?.taskKind == .mistakesOnly {
                showToast("本步错点已清空，去知识框架挑下一章吧")
            } else {
                showToast("本步已背完，明天见或去「学习统计」看看")
            }
            return
        }
        let deck = MasteryCalculator.pickDeck(pool, derived.reviewStates, size: groupSize)
        if deck.isEmpty { return }
        let now = DateUtil.nowMs()
        session = StudySession(deck: deck, startedAtMs: now)
        startCardTimer(now)
        screen = .study
        menuOpen = false
    }

    func revealCard() {
        onUserInteraction()
        guard var s = session, !s.done, !s.revealed else { return }
        s.revealed = true
        session = s
    }

    func rate(_ grade: Grade) {
        onUserInteraction()
        guard let s = session, !s.done, s.revealed, !committing else { return }
        guard s.idx >= 0, s.idx < s.deck.count else { return }
        let card = s.deck[s.idx]
        let now = DateUtil.nowMs()
        let raw = elapsedNow(now)
        let factor = Scoring.speedFactor(raw)
        let score = grade.weight * factor
        let logged = Scoring.clampLoggedMs(raw)
        let result = StudyResult(card: card, grade: grade, rawMs: raw, factor: factor, score: score, loggedMs: logged)
        let nextIdx = s.idx + 1
        let done = nextIdx >= s.deck.count
        committing = true
        var updated = s
        updated.idx = done ? s.deck.count : nextIdx
        updated.revealed = false
        updated.done = done
        updated.results.append(result)
        session = updated
        if !done { startCardTimer(now) } else { stopCardTimer() }
        commitReview(card: card, grade: grade, rawElapsedMs: raw, nowMs: now)
        committing = false
    }

    /// 一次评分：更新 review_state、写入 daily_log（跨 00:00 自动切分）、首次学习自动签到。
    private func commitReview(card: Card, grade: Grade, rawElapsedMs: Int, nowMs: Int) {
        let prev = reviews[card.id]
        let next = ReviewScheduler.apply(prev: prev, grade: grade, elapsedMs: rawElapsedMs, now: nowMs, cardId: card.id)
        reviews[card.id] = next

        let slices = TimeAllocation.split(rawElapsedMs: max(0, rawElapsedMs), endMs: nowMs)
        let todayIso = DateUtil.dayString(DateUtil.date(ms: nowMs))
        for slice in slices {
            let dayIso = slice.day
            let addCards = dayIso == todayIso ? 1 : 0
            if let idx = dailyLogs.firstIndex(where: { $0.deviceId == deviceId && $0.day == dayIso && $0.subjectCode == card.subjectCode }) {
                dailyLogs[idx].studyMs += slice.ms
                dailyLogs[idx].cardsDone += addCards
            } else {
                dailyLogs.append(DailyLog(deviceId: deviceId, day: dayIso, subjectCode: card.subjectCode, studyMs: slice.ms, cardsDone: addCards))
            }
        }
        // 当日学过 ≥1 张卡 → 自动签到（已有手动/自动签到则保留原记录）
        if checkins[todayIso] == nil {
            checkins[todayIso] = Checkin(day: todayIso, auto: 1)
        }
        advanceSteps(nowMs)
        save()
        rebuildDerived()
        scheduleAutoSync()
    }

    func restartDeck() {
        onUserInteraction()
        guard let s = session, !s.deck.isEmpty else { return }
        let now = DateUtil.nowMs()
        session = StudySession(deck: s.deck, startedAtMs: now)
        startCardTimer(now)
        screen = .study
    }

    /// 错点本「合书说对了」：以 ✓ 会了 记一次复习（沿用该卡历史用时），移出错点本；不改动学习时长。
    func markKnown(_ cardId: String) {
        let cue = derived?.mistakes.first(where: { $0.card.id == cardId })?.card.front ?? ""
        guard let prev = reviews[cardId] else { return }
        guard let grade = Grade.fromKey(prev.lastGrade), grade == .forgot || grade == .fuzzy else { return }
        let before = MasteryScores.cardScore(prev)
        let now = DateUtil.nowMs()
        let next = ReviewScheduler.apply(prev: prev, grade: .know, elapsedMs: prev.lastMs, now: now, cardId: cardId)
        reviews[cardId] = next
        let after = MasteryScores.cardScore(next)
        advanceSteps(now)
        save()
        rebuildDerived()
        scheduleAutoSync()
        showToast("已记住「\(cue)」 · 掌握度 \(FmtSigned.delta(after - before))")
    }

    // ---------- 百度网盘：设备码授权 ----------

    /// 发起设备码授权：取用户码后展示，并在后台每 interval 秒轮询换取 token（授权码 5 分钟内有效）。
    func startBaiduAuth() {
        if syncUi.authFlow != nil { return }
        authTask?.cancel()
        syncUi.message = nil
        syncUi.messageIsError = false
        syncUi.busy = true
        let client = self.client
        authTask = Task { [weak self] in
            do {
                let code = try await client.requestDeviceCode()
                guard let self = self, !Task.isCancelled else { return }
                let flow = BaiduAuthFlow(
                    userCode: code.userCode,
                    authorizeUrl: "https://openapi.baidu.com/device?display=mobile&code=" + code.userCode,
                    expiresAtMs: DateUtil.nowMs() + code.expiresIn * 1000
                )
                self.syncUi.authFlow = flow
                self.syncUi.busy = false
                self.syncUi.message = nil
                self.syncUi.messageIsError = false
                let deadline = flow.expiresAtMs
                let intervalMs = max(1000, code.interval * 1000)
                while !Task.isCancelled && DateUtil.nowMs() < deadline {
                    try? await Task.sleep(nanoseconds: UInt64(intervalMs) * 1_000_000)
                    if Task.isCancelled { return }
                    let r = try await client.pollToken(deviceCode: code.deviceCode)
                    switch r {
                    case .pending:
                        continue
                    case .success(let token):
                        var name = (try? await client.userInfo(accessToken: token.accessToken)) ?? ""
                        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { name = "百度账号" }
                        let expiresAt = DateUtil.nowMs() + token.expiresIn * 1000
                        self.settings.saveBaiduAuth(
                            accessToken: token.accessToken, refreshToken: token.refreshToken ?? "",
                            expiresAtMs: expiresAt, userName: name
                        )
                        self.syncUi.authorized = true
                        self.syncUi.userName = name
                        self.syncUi.authFlow = nil
                        self.syncUi.busy = false
                        self.syncUi.message = "已连接百度网盘：\(name)"
                        self.syncUi.messageIsError = false
                        self.showToast("已连接百度网盘")
                        self.scheduleAutoSync(immediate: true)
                        return
                    case .failed(let m):
                        self.syncUi.authFlow = nil
                        self.syncUi.busy = false
                        self.syncUi.message = m
                        self.syncUi.messageIsError = true
                        return
                    }
                }
                if Task.isCancelled { return }
                self.syncUi.authFlow = nil
                self.syncUi.busy = false
                self.syncUi.message = "授权码已过期，请重新发起连接"
                self.syncUi.messageIsError = true
            } catch is CancellationError {
                return
            } catch {
                if Task.isCancelled { return }
                guard let self = self else { return }
                self.syncUi.authFlow = nil
                self.syncUi.busy = false
                self.syncUi.message = error.localizedDescription
                self.syncUi.messageIsError = true
            }
        }
    }

    /// 取消正在进行的设备码授权（离开同步页时也会调用）。
    func cancelBaiduAuth(silent: Bool = false) {
        authTask?.cancel()
        authTask = nil
        let s = syncUi
        if s.authFlow != nil || s.busy {
            syncUi.authFlow = nil
            syncUi.busy = false
            if !silent { syncUi.message = nil }
        } else if !silent {
            syncUi.message = nil
            syncUi.messageIsError = false
        }
    }

    /// 立即同步（手动点击按钮）：拉取云端 → 合并 → 写回本机 → 上传合并结果。
    func syncNow() {
        let s = syncUi
        if s.busy || s.authFlow != nil { return }
        if !s.authorized {
            showToast("请先连接百度网盘")
            return
        }
        Task { [weak self] in
            await self?.runSync(manual: true)
        }
    }

    // ---------- 自动同步 ----------
    // 打开 App / 回前台：自动拉取一次（拿到另一台设备的进度）；
    // 学习、打卡、计划有变化：安静 15 秒后自动上传；
    // 退到后台：若还有没上传的改动，立即再推一次（系统只给几秒，尽力而为）。

    private static let autoSyncDebounceMs = 15_000

    /// 切换自动同步开关。
    func setAutoSync(_ value: Bool) {
        settings.baiduAutoSync = value
        autoSync = value
        if value {
            scheduleAutoSync(immediate: true)
        } else {
            autoSyncTask?.cancel()
            autoSyncTask = nil
            pendingPush = false
        }
    }

    /// 本地有新进度（或回前台）时调用；仅当已连接百度且开启自动同步才发请求。
    /// 防抖只取消「还在等待」的任务，已经开始发送的同步不会被中途打断。
    func scheduleAutoSync(immediate: Bool = false) {
        guard autoSync, syncUi.authorized else { return }
        if !immediate { pendingPush = true }
        autoSyncTask?.cancel()
        autoSyncTask = nil
        if immediate {
            Task { [weak self] in
                await self?.runSync(manual: false)
            }
            return
        }
        autoSyncTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.autoSyncDebounceMs) * 1_000_000)
            if Task.isCancelled { return }
            guard let self = self else { return }
            await self.runSync(manual: false)
        }
    }

    /// 退到后台：把还没上传的改动尽快推一次。
    private func pushOnBackground() {
        guard autoSync, syncUi.authorized, pendingPush, !syncUi.busy, syncUi.authFlow == nil else { return }
        autoSyncTask?.cancel()
        autoSyncTask = nil
        Task { [weak self] in
            guard let self = self else { return }
            await self.runSync(manual: false)
        }
    }

    /// 真正执行一次同步。manual = true 更新提示并弹 Toast；自动同步静默进行，只更新「上次同步」和消息条。
    private func runSync(manual: Bool) async {
        guard !syncUi.busy, syncUi.authFlow == nil, syncUi.authorized else { return }
        let now = DateUtil.nowMs()
        if !manual && now - lastAutoSyncAtMs < 5_000 { return }
        lastAutoSyncAtMs = now
        syncUi.busy = true
        if manual {
            syncUi.message = "正在同步…"
            syncUi.messageIsError = false
        }
        var bgTask: UIBackgroundTaskIdentifier = .invalid
        if !manual && UIApplication.shared.applicationState != .active {
            bgTask = UIApplication.shared.beginBackgroundTask(withName: "lvjian-auto-sync", expirationHandler: nil)
        }
        defer {
            if bgTask != .invalid { UIApplication.shared.endBackgroundTask(bgTask) }
        }
        do {
            let out = try await performSync()
            syncUi.busy = false
            syncUi.lastSyncMs = DateUtil.nowMs()
            pendingPush = false
            syncUi.message = manual
                ? "同步完成 · \(out.cards) 张复习记录 · \(out.days) 天学习记录 · \(out.devices) 台设备"
                : "已自动同步 · \(out.cards) 张复习记录 · \(out.days) 天学习记录 · \(out.devices) 台设备"
            syncUi.messageIsError = false
            if manual { showToast("同步完成") }
        } catch is CancellationError {
            syncUi.busy = false
        } catch is BaiduAuthExpiredError {
            settings.clearBaiduAuth()
            syncUi.authorized = false
            syncUi.userName = ""
            syncUi.lastSyncMs = 0
            syncUi.busy = false
            syncUi.message = "百度网盘授权已过期，请重新连接"
            syncUi.messageIsError = true
        } catch {
            syncUi.busy = false
            syncUi.message = manual ? error.localizedDescription : "自动同步失败：\(error.localizedDescription)"
            syncUi.messageIsError = true
        }
    }

    // ---------- 百度网盘：同步（拉取 → 合并 → 写回 → 上传） ----------

    /// 距过期不足 24 小时则提前刷新。
    private static let refreshAheadMs = 24 * 60 * 60 * 1000

    /// 一次完整同步：fetch 云端 sync.json → 与本机快照合并 → 写回本机 → 上传合并结果。
    /// 合并满足交换/结合/幂等（见 SyncMerge），重复同步不会重复计分钟或丢失记录。
    func performSync() async throws -> (cards: Int, days: Int, devices: Int) {
        guard let auth = settings.baiduAuth() else {
            throw BaiduSyncError("请先连接百度网盘")
        }
        var token = auth.accessToken
        if auth.expiresAtMs > 0 && auth.expiresAtMs <= DateUtil.nowMs() + Self.refreshAheadMs {
            token = try await refreshAccessToken(auth)
        }
        var retried = false
        while true {
            do {
                let remoteText = try await client.fetchSyncJson(accessToken: token)
                let remote: SyncSnapshot?
                if let text = remoteText, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    remote = try parseRemote(text)
                } else {
                    remote = nil
                }
                let local = buildLocalSnapshot()
                let merged: SyncSnapshot
                if let remote = remote {
                    merged = SyncMerge.merge(local: local, remote: remote).snapshot
                } else {
                    merged = local
                }
                applyMerged(merged)
                var payload = merged
                payload.exportedAt = DateUtil.nowMs()
                payload.deviceId = deviceId
                payload.appVersion = AppInfo.appVersion
                let text = try SyncCodec.encode(payload)
                try await client.uploadSyncJson(accessToken: token, content: text)
                let now = DateUtil.nowMs()
                settings.setBaiduLastSync(now)
                syncUi.lastSyncMs = now
                let days = Set(payload.daily.flatMap { d in d.rows.map { $0.day } }).count
                return (cards: payload.reviews.count, days: days, devices: payload.daily.count)
            } catch is CancellationError {
                throw CancellationError()
            } catch is BaiduAuthExpiredError {
                // access_token 失效：用 refresh_token 刷新后重试一次；仍失败则要求用户重新连接
                if !retried {
                    retried = true
                    guard let latest = settings.baiduAuth() else { throw BaiduAuthExpiredError() }
                    token = try await refreshAccessToken(latest)
                    continue
                }
                throw BaiduAuthExpiredError()
            }
        }
    }

    /// refresh_token 一次性使用：成功后返回新 access_token（可能同时轮换 refresh_token），并立即保存。
    private func refreshAccessToken(_ auth: BaiduAuth) async throws -> String {
        let t = try await client.refreshToken(auth.refreshToken)
        let expiresAtMs = DateUtil.nowMs() + t.expiresIn * 1000
        let newRefresh = (t.refreshToken?.isEmpty == false) ? (t.refreshToken ?? auth.refreshToken) : auth.refreshToken
        settings.saveBaiduTokens(accessToken: t.accessToken, refreshToken: newRefresh, expiresAtMs: expiresAtMs)
        return t.accessToken
    }

    /// 把本机全部学习进度读成同步快照（纯本地，不联网）。
    func buildLocalSnapshot() -> SyncSnapshot {
        let dev = deviceId
        var byDevice: [String: [DailySync]] = [:]
        for log in dailyLogs {
            byDevice[log.deviceId, default: []].append(
                DailySync(day: log.day, subject: log.subjectCode, ms: log.studyMs, cards: log.cardsDone)
            )
        }
        let daily: [DeviceDaily] = byDevice.keys.sorted().compactMap { device in
            let rows = (byDevice[device] ?? []).sorted { a, b in
                if a.day != b.day { return a.day < b.day }
                return a.subject < b.subject
            }
            return rows.isEmpty ? nil : DeviceDaily(deviceId: device, rows: rows)
        }
        let reviewList: [ReviewSync] = reviews.values.map { r in
            ReviewSync(
                cardId: r.cardId, stability: r.stability, difficulty: r.difficulty, lastGrade: r.lastGrade,
                lastReviewAt: r.lastReviewAt, dueAt: r.dueAt, reps: r.reps, lapses: r.lapses, lastMs: r.lastMs
            )
        }.sorted { $0.cardId < $1.cardId }
        let checkinList: [CheckinSync] = checkins.values.map { CheckinSync(day: $0.day, auto: $0.auto) }
            .sorted { $0.day < $1.day }
        let planSync: PlanSync? = plan.map {
            PlanSync(startDate: $0.startDate, offsetDays: $0.offsetDays, currentDay: $0.currentDay, updatedAt: $0.updatedAt)
        }
        let stepList: [PlanStepSync] = steps.sorted { $0.step < $1.step }.map { row in
            let ids = row.snapshotIds
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .sorted()
            return PlanStepSync(step: row.step, startedAt: row.startedAt, completedAt: row.completedAt, snapshotIds: ids)
        }
        return SyncSnapshot(
            schema: SyncSchema.schema,
            version: SyncSchema.version,
            exportedAt: DateUtil.nowMs(),
            deviceId: dev,
            reviews: reviewList,
            plan: planSync,
            steps: stepList,
            checkins: checkinList,
            daily: daily,
            appVersion: AppInfo.appVersion
        )
    }

    /// 解析并校验云端同步文件；不兼容时停止同步，避免覆盖。
    private func parseRemote(_ text: String) throws -> SyncSnapshot {
        let snap: SyncSnapshot
        do {
            snap = try SyncCodec.decode(text)
        } catch {
            throw BaiduSyncError("云端同步文件无法解析，已停止同步以免覆盖")
        }
        if snap.schema != SyncSchema.schema || snap.version < 1 || snap.version > SyncSchema.version {
            throw BaiduSyncError("云端同步文件版本不兼容（\(snap.schema) v\(snap.version)），请先升级 App")
        }
        return snap
    }

    /// 把合并后的快照写回本机：复习记录、每日学习量、打卡、计划以合并结果替换
    /// （合并结果是本机与云端的并集 / 后者胜，不会丢失本机数据），随后重建派生数据并落盘。
    func applyMerged(_ merged: SyncSnapshot) {
        var reviewMap: [String: ReviewState] = [:]
        reviewMap.reserveCapacity(merged.reviews.count)
        for r in merged.reviews {
            reviewMap[r.cardId] = ReviewState(
                cardId: r.cardId, stability: r.stability, difficulty: r.difficulty, lastGrade: r.lastGrade,
                lastReviewAt: r.lastReviewAt, dueAt: r.dueAt, reps: r.reps, lapses: r.lapses, lastMs: r.lastMs
            )
        }
        reviews = reviewMap

        var logs: [DailyLog] = []
        for d in merged.daily {
            for row in d.rows {
                logs.append(DailyLog(
                    deviceId: d.deviceId, day: row.day, subjectCode: row.subject, studyMs: row.ms, cardsDone: row.cards
                ))
            }
        }
        dailyLogs = logs

        var checkinMap: [String: Checkin] = [:]
        for c in merged.checkins {
            checkinMap[c.day] = Checkin(day: c.day, auto: c.auto)
        }
        checkins = checkinMap

        if let p = merged.plan, !p.startDate.isEmpty {
            plan = PlanState(startDate: p.startDate, offsetDays: p.offsetDays, currentDay: p.currentDay, updatedAt: p.updatedAt)
        }
        if !merged.steps.isEmpty {
            steps = merged.steps.map { s in
                PlanStepRow(
                    step: s.step, startedAt: s.startedAt, completedAt: s.completedAt,
                    snapshotIds: s.snapshotIds.joined(separator: ",")
                )
            }
        }
        advanceSteps(DateUtil.nowMs())
        save()
        rebuildDerived()
    }

    /// 解除绑定：清除本机保存的百度授权与上次同步时间；本机进度不受影响。
    func unbindBaidu() {
        cancelBaiduAuth(silent: true)
        autoSyncTask?.cancel()
        autoSyncTask = nil
        pendingPush = false
        settings.clearBaiduAuth()
        syncUi.authorized = false
        syncUi.userName = ""
        syncUi.lastSyncMs = 0
        syncUi.authFlow = nil
        syncUi.busy = false
        syncUi.message = "已解除绑定，本机进度保持不变"
        syncUi.messageIsError = false
        showToast("已解除百度网盘绑定")
    }
}
