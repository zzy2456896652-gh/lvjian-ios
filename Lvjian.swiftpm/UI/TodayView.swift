import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    private var activeSession: Bool {
        if let s = model.session { return !s.done && s.idx > 0 }
        return false
    }

    /// 零界面头部：第 N 天 / 28 · 本步进度
    private var todayHeadSub: String {
        let done = derived.todayDone
        let total = derived.todayTaskTotal
        let label: String
        if derived.freeMode {
            label = "今日 \(done)/\(total)"
        } else if derived.planDay?.taskKind == .mistakesOnly {
            label = "错点已清 \(done)/\(total)"
        } else if derived.planDay?.taskKind == .cards && derived.planDay?.scopes.count == 1 && (derived.planDay?.scopes.first?.isAll ?? false) {
            label = "自测 \(done)/\(total)"
        } else {
            label = "本步 \(done)/\(total)"
        }
        return "第 \(derived.effectiveDay) 天 / 28 · \(label)"
    }

    var body: some View {
        let planDay = derived.planDay
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                if model.zeroUi {
                    ZenHead(title: "今日计划", sub: todayHeadSub, onBack: { model.goHome() }, onMenu: { model.openMenu() })
                } else {
                    SubNav(onHome: { model.goHome() }, onMenu: { model.openMenu() })
                }

                // 顶栏：问候 + 连续天数（文字精简为图形化标签）
                HStack(alignment: .center, spacing: 8) {
                    Text(Fmt.greeting(model.hour))
                        .font(LvFont.serif(22, .bold))
                        .foregroundColor(c.inkStrong)
                    Spacer(minLength: 8)
                    HStack(spacing: 5) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11))
                            .foregroundColor(c.streakInk)
                        Text("\(derived.streak) 天")
                            .font(LvFont.sans(11.5, .bold))
                            .foregroundColor(c.streakInk)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(c.streakBg)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(c.streakBorder, lineWidth: 1))
                    .accessibilityLabel("连续学习 \(derived.streak) 天")
                }
                .padding(.top, 14)

                HStack(spacing: 6) {
                    InfoChip(symbol: "calendar", text: Fmt.monthDay(model.today))
                    InfoChip(symbol: "circle.hexagongrid.fill", text: derived.freeMode ? "自由复习" : "第 \(derived.effectiveDay) 天 / 28")
                    if planDay != nil {
                        InfoChip(symbol: "flag.fill", text: derived.freeMode ? "已结课" : (planDay?.stage.label ?? ""))
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 14)

                TodayHeroCard(derived: derived, activeSession: activeSession)
                TodayMiniCards(derived: derived)
                    .padding(.top, 14)

                DynamicPlanCard(derived: derived)
                    .padding(.top, 10)

                // 本周计划
                HStack(alignment: .firstTextBaseline) {
                    Text("本周计划")
                        .font(LvFont.serif(15, .bold))
                        .foregroundColor(c.inkStrong)
                    Spacer()
                    Text(derived.week.title)
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.muted)
                }
                .padding(.top, 18)

                HStack(spacing: 4) {
                    ForEach(derived.week.days) { d in
                        WeekCell(day: d, isNow: d.day == derived.effectiveDay)
                    }
                }
                .padding(.top, 10)

                // 今日提醒：一行图标 + 口诀
                HStack(spacing: 7) {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: 11))
                        .foregroundColor(c.tipAccent)
                    Text("合书默写 → 逐条复述 → 不会标 △ / ★")
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.tipInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(c.tipBg)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(c.tipBorder, lineWidth: 1))
                .padding(.top, 14)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 20)
        }
        .background(c.bg.ignoresSafeArea())
    }

    private func subtitle(_ planDay: PlanDay?) -> String {
        let today = model.today
        if derived.freeMode {
            return "\(Fmt.monthDay(today)) · 28 天已走完 · 自由复习"
        }
        if let pd = planDay {
            var s = "\(Fmt.monthDay(today)) · 第 \(derived.effectiveDay) 天 / 28 · \(pd.stage.label)"
            if derived.planOffsetDays > 0 { s += " · 计划已顺延 \(derived.planOffsetDays) 天" }
            return s
        }
        return "\(Fmt.monthDay(today)) · 28 天计划未开始"
    }
}

// MARK: - 主任务卡

private struct TodayHeroCard: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived
    let activeSession: Bool

    private var pageTitle: String {
        if derived.freeMode { return "自由复习" }
        if let pd = derived.planDay { return pd.pageTitle }
        return "计划尚未开始"
    }

    private var isFinalTest: Bool {
        guard let pd = derived.planDay else { return false }
        return pd.taskKind == .cards && pd.scopes.count == 1 && (pd.scopes.first?.isAll ?? false)
    }

    private var taskIcon: String {
        if derived.freeMode { return "infinity" }
        guard let pd = derived.planDay else { return "hourglass" }
        if pd.taskKind == .mistakesOnly { return "flag.fill" }
        if isFinalTest { return "checkmark.seal.fill" }
        return "text.book.closed.fill"
    }

    private var taskShort: String {
        if derived.freeMode { return "自由" }
        guard let pd = derived.planDay else { return "未开始" }
        if pd.taskKind == .mistakesOnly { return "错点" }
        if isFinalTest { return "自测" }
        return "通背"
    }

    private func progressLabel(done: Int, total: Int) -> String {
        if derived.freeMode { return "今日 \(done)/\(total)" }
        if derived.planDay?.taskKind == .mistakesOnly { return "错点已清 \(done)/\(total)" }
        if isFinalTest { return "自测 \(done)/\(total)" }
        return "本步 \(done)/\(total)"
    }

    private var buttonText: String {
        if derived.freeMode { return "自由复习" }
        guard let pd = derived.planDay else { return "计划尚未开始" }
        if pd.taskKind == .mistakesOnly { return "开始错点整理" }
        if isFinalTest { return activeSession ? "继续自测" : "开始结课自测" }
        return activeSession ? "继续通背" : "开始通背"
    }

    var body: some View {
        let total = derived.todayTaskTotal
        let done = derived.todayDone
        let pct = total > 0 ? min(max(Int((Double(done) / Double(total) * 100.0).rounded()), 0), 100) : 0

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(pageTitle)
                        .font(LvFont.serif(20, .bold))
                        .foregroundColor(c.heroInk)
                        .lineSpacing(6)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer().frame(height: 10)
                    HStack(spacing: 6) {
                        heroChip(symbol: taskIcon, text: taskShort)
                        heroChip(symbol: "clock.fill", text: derived.planDay?.hoursText ?? "约 3 小时")
                    }
                    Spacer().frame(height: 10)
                    Text(progressLabel(done: done, total: total) + " 条")
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.heroMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                RingProgress(
                    percent: pct, size: 74, strokeWidth: 6,
                    accent: c.heroProgressEnd, track: c.heroTrack, centerBg: Color.clear
                ) {
                    VStack(spacing: 0) {
                        Text("\(pct)%")
                            .font(LvFont.sans(15, .bold))
                            .foregroundColor(c.heroInk)
                        Text("今日")
                            .font(LvFont.sans(8.5))
                            .foregroundColor(c.heroMuted)
                    }
                }
                .accessibilityLabel("今日完成 \(pct)%")
            }

            Button(action: { model.startOrResumeStudy() }) {
                HStack(spacing: 7) {
                    Text(buttonText)
                        .font(LvFont.sans(13.5, .bold))
                        .kerning(0.7)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundColor(c.heroBtnInk)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(c.heroBtnBg)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 15)
        }
        .padding(.leading, 19)
        .padding(.trailing, 19)
        .padding(.top, 19)
        .padding(.bottom, 18)
        .background(
            LinearGradient(colors: [c.heroStart, c.heroMid, c.heroEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func heroChip(symbol: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 9.5, weight: .semibold))
            Text(text)
                .font(LvFont.sans(10.5, .medium))
        }
        .foregroundColor(c.heroChipInk)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(c.heroChipBg)
        .clipShape(Capsule())
    }
}

// MARK: - 双卡片

private struct TodayMiniCards: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    var body: some View {
        let forgot = derived.mistakes.filter { $0.grade == .forgot }.count
        let fuzzy = derived.mistakes.count - forgot
        HStack(spacing: 10) {
            Button(action: { model.go(.mistakes) }) {
                miniCard(
                    symbol: "exclamationmark.triangle.fill", tint: c.gold,
                    label: "错点待重背", value: "\(derived.mistakes.count)", unit: "条",
                    foot: "★ \(forgot) · △ \(fuzzy)", showsChevron: true
                )
            }
            .buttonStyle(.plain)
            miniCard(
                symbol: "flame.fill", tint: c.streakInk,
                label: "连续打卡", value: "\(derived.streak)", unit: "天",
                foot: "第 \(derived.effectiveDay) 天 / 28", showsChevron: false
            )
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func miniCard(symbol: String, tint: Color, label: String, value: String, unit: String, foot: String, showsChevron: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 10.5))
                    .foregroundColor(tint)
                Text(label)
                    .font(LvFont.sans(10.5))
                    .kerning(0.3)
                    .foregroundColor(c.miniLabel)
                Spacer(minLength: 0)
            }
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text(value)
                    .font(LvFont.serif(24, .bold))
                    .foregroundColor(c.miniVal)
                Text(unit)
                    .font(LvFont.sans(10.5))
                    .foregroundColor(c.miniSub)
            }
            .padding(.top, 5)
            HStack(spacing: 4) {
                Text(foot)
                    .font(LvFont.sans(10.5))
                    .foregroundColor(c.miniSub)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(c.miniSub)
                }
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.top, 13)
        .padding(.bottom, 12)
        .lvCard(c, radius: 18, fill: c.miniCardBg, border: c.line)
        .contentShape(Rectangle())
    }
}

// MARK: - 动态计划（自动滚动 + 按近期速度配平）

private struct DynamicPlanCard: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    private var behindColor: Color {
        let behind = derived.planBehindDays ?? 0
        if behind > 0 { return c.red }
        if behind < 0 { return c.green }
        return c.primary
    }

    private var paceCardsText: String {
        if let n = derived.recentPaceCards, n > 0 { return "\(n) 张" }
        return "—"
    }

    private var etaText: String {
        if let eta = derived.etaDate { return AdaptivePlan.etaLabel(eta, today: model.today) }
        return "—"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                HStack(spacing: 5) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(c.primary)
                    Text("动态计划")
                        .font(LvFont.serif(12.5, .bold))
                        .foregroundColor(c.inkStrong)
                }
                Spacer()
                if let behind = derived.planBehindDays, !derived.freeMode {
                    Text(AdaptivePlan.behindLabel(behind))
                        .font(LvFont.sans(10, .bold))
                        .foregroundColor(behindColor)
                }
            }

            if derived.freeMode {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(c.primary)
                    Text("28 天已走完 · 自由复习中")
                        .font(LvFont.sans(11))
                        .foregroundColor(c.ink)
                }
                .padding(.top, 10)
            } else {
                HStack(alignment: .top, spacing: 8) {
                    planStat(symbol: "speedometer", value: paceCardsText, label: "建议 / 天")
                    planStat(symbol: "calendar.badge.checkmark", value: etaText, label: "预计完成")
                    planStat(symbol: "checklist", value: "\(derived.stepDone)/\(derived.stepTotal)", label: "本步")
                }
                .padding(.top, 12)

                Spacer().frame(height: 12)
                HStack(spacing: 3) {
                    ForEach(1...28, id: \.self) { i in
                        Capsule()
                            .fill(stripColor(i))
                            .frame(maxWidth: .infinity)
                            .frame(height: 8)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("28 天进度：已走完 \(derived.stepsCompleted) 步")
                Spacer().frame(height: 7)
                HStack {
                    Text("已走完 \(derived.stepsCompleted) / 28 步")
                        .font(LvFont.sans(9.5))
                        .foregroundColor(c.muted)
                    Spacer()
                    if let d = derived.etaDays, d >= 1, d <= 999 {
                        Text("约 \(d) 个学习日")
                            .font(LvFont.sans(9.5))
                            .foregroundColor(c.muted)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 16, fill: c.card, border: c.line)
    }

    private func planStat(symbol: String, value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(c.primary)
                Text(label)
                    .font(LvFont.sans(9.5))
                    .foregroundColor(c.muted)
            }
            Text(value)
                .font(LvFont.serif(15, .bold))
                .foregroundColor(c.inkStrong)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stripColor(_ step: Int) -> Color {
        if derived.freeMode { return c.primary }
        if step <= derived.stepsCompleted { return c.primary }
        if step == derived.planStep { return c.primary.opacity(0.35) }
        return c.track
    }
}

// MARK: - 小标签（图标 + 简短文字）

private struct InfoChip: View {
    @Environment(\.lvColors) private var c
    let symbol: String
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(c.primary)
            Text(text)
                .font(LvFont.sans(10.5, .medium))
                .foregroundColor(c.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(c.chipBg)
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(c.chipBorder, lineWidth: 1))
    }
}

// MARK: - 本周 7 天横条

private struct WeekCell: View {
    @Environment(\.lvColors) private var c
    let day: PlanDay
    let isNow: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text("D\(day.day)")
                .font(LvFont.sans(8.5, .bold))
                .foregroundColor(isNow ? c.dayCellNowAccent : c.muted)
            Text(day.cellSubject)
                .font(LvFont.sans(10, .bold))
                .foregroundColor(isNow ? c.dayCellNowInk : c.dayCellInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, 4)
            Text(day.cellTask)
                .font(LvFont.sans(8))
                .foregroundColor(isNow ? c.dayCellNowSub : c.dayCellMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, 2)
            Text(day.hoursLabel)
                .font(LvFont.sans(8))
                .foregroundColor(isNow ? c.dayCellNowSub : c.dayCellMuted)
                .lineLimit(1)
                .padding(.top, 3)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 2)
        .padding(.vertical, 8)
        .background(
            LinearGradient(
                colors: isNow ? [c.dayCellNowStart, c.dayCellNowEnd] : [c.dayCellBg, c.dayCellBg],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isNow ? c.dayCellNowBorder : c.dayCellBorder, lineWidth: 1)
        )
    }
}
