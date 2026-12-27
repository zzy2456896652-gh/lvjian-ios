import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    private var activeSession: Bool {
        if let s = model.session { return !s.done && s.idx > 0 }
        return false
    }

    var body: some View {
        let planDay = derived.planDay
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                SubNav(onHome: { model.goHome() }, onMenu: { model.openMenu() })

                // 顶栏：品牌 + 设置 + 连续天数
                HStack {
                    HStack(spacing: 7) {
                        Text("律")
                            .font(LvFont.serif(13, .bold))
                            .foregroundColor(c.onPrimary)
                            .frame(width: 24, height: 24)
                            .background(c.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        Text("律笺")
                            .font(LvFont.serif(15, .bold))
                            .kerning(1.6)
                            .foregroundColor(c.inkStrong)
                    }
                    Spacer()
                    HStack(spacing: 8) {
                        IconSquareButton(symbol: "gearshape.fill", desc: "设置", action: { model.go(.settings) }, size: 34)
                        HStack(spacing: 5) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 10))
                                .foregroundColor(c.streakInk)
                            Text("已连续 \(derived.streak) 天")
                                .font(LvFont.sans(11, .bold))
                                .foregroundColor(c.streakInk)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(c.streakBg)
                        .clipShape(Capsule())
                        .overlay(Capsule().strokeBorder(c.streakBorder, lineWidth: 1))
                    }
                }
                .padding(.top, 8)

                // 问候
                Text("\(Fmt.greeting(model.hour))，今天把\(planDay?.subjectLabel ?? "法学三科")再走一遍。")
                    .font(LvFont.serif(19, .bold))
                    .foregroundColor(c.inkStrong)
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 16)

                Text(subtitle(planDay))
                    .font(LvFont.sans(11))
                    .kerning(0.2)
                    .foregroundColor(c.muted)
                    .padding(.top, 5)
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

                // 今日提醒
                HStack(alignment: .top, spacing: 8) {
                    Text("今日提醒")
                        .font(LvFont.sans(10.5, .bold))
                        .foregroundColor(c.tipAccent)
                        .fixedSize()
                    Text("先合书默写框架，再逐条复述；说不出的标 △，回背仍错改标 ★，条目会自动进入错点本。")
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.tipInk)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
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

    private var chipText: String {
        if derived.freeMode { return "自由复习 · D28" }
        if derived.planDay == nil { return "28 天计划" }
        return "\(derived.planDay?.stage.label ?? "") · D\(derived.effectiveDay)"
    }

    private var pageTitle: String {
        if derived.freeMode { return "自由复习　全科" }
        if let pd = derived.planDay { return pd.pageTitle }
        return "等待开始"
    }

    private var isFinalTest: Bool {
        guard let pd = derived.planDay else { return false }
        return pd.taskKind == .cards && pd.scopes.count == 1 && (pd.scopes.first?.isAll ?? false)
    }

    private func progressLabel(done: Int, total: Int) -> String {
        if derived.freeMode { return "今日已完成 \(done) / \(total) 条" }
        if derived.planDay?.taskKind == .mistakesOnly { return "错点已清 \(done) / \(total) 条" }
        if isFinalTest { return "结课自测 \(done) / \(total) 条" }
        return "本步已完成 \(done) / \(total) 条"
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
        let fraction: CGFloat = total > 0 ? CGFloat(done) / CGFloat(total) : 0

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(chipText)
                    .font(LvFont.sans(10, .bold))
                    .kerning(0.3)
                    .foregroundColor(c.heroChipInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(c.heroChipBg)
                    .clipShape(Capsule())
                Spacer()
                Text(derived.planDay?.hoursText ?? "约 3 小时")
                    .font(LvFont.sans(10.5))
                    .foregroundColor(c.heroMuted)
            }
            Text(pageTitle)
                .font(LvFont.serif(21, .bold))
                .foregroundColor(c.heroInk)
                .lineSpacing(7)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 13)
            Text(derived.planDay?.method ?? "在设置里选择计划开始日期，从 D1 开始 28 天计划。")
                .font(LvFont.sans(11))
                .foregroundColor(c.heroMuted)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)

            LvProgressBar(
                fraction: fraction, height: 5,
                track: c.heroTrack, start: c.heroProgressStart, end: c.heroProgressEnd
            )
            .padding(.top, 16)
            HStack {
                Text(progressLabel(done: done, total: total))
                    .font(LvFont.sans(10.5))
                    .foregroundColor(c.heroMuted)
                Spacer()
                Text("\(pct)%")
                    .font(LvFont.sans(10.5, .bold))
                    .foregroundColor(c.heroMuted)
            }
            .padding(.top, 7)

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
                VStack(alignment: .leading, spacing: 0) {
                    Text("错点待重背")
                        .font(LvFont.sans(10.5))
                        .kerning(0.3)
                        .foregroundColor(c.miniLabel)
                    HStack(alignment: .lastTextBaseline, spacing: 3) {
                        Text("\(derived.mistakes.count)")
                            .font(LvFont.serif(24, .bold))
                            .foregroundColor(c.miniVal)
                        Text("条").font(LvFont.sans(10.5)).foregroundColor(c.miniSub)
                    }
                    .padding(.top, 3)
                    Text("★ \(forgot) · △ \(fuzzy) · 点此进入")
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.miniSub)
                        .lineLimit(1)
                        .padding(.top, 2)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.top, 13)
                .padding(.bottom, 12)
                .lvCard(c, radius: 18, fill: c.miniCardBg, border: c.line)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 0) {
                Text("已连续打卡")
                    .font(LvFont.sans(10.5))
                    .kerning(0.3)
                    .foregroundColor(c.miniLabel)
                HStack(alignment: .lastTextBaseline, spacing: 3) {
                    Text("\(derived.streak)")
                        .font(LvFont.serif(24, .bold))
                        .foregroundColor(c.miniVal)
                    Text("天").font(LvFont.sans(10.5)).foregroundColor(c.miniSub)
                }
                .padding(.top, 3)
                Text("28 天计划 · 第 \(derived.effectiveDay) 天")
                    .font(LvFont.sans(10.5))
                    .foregroundColor(c.miniSub)
                    .lineLimit(1)
                    .padding(.top, 2)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.top, 13)
            .padding(.bottom, 12)
            .lvCard(c, radius: 18, fill: c.miniCardBg, border: c.line)
        }
        .fixedSize(horizontal: false, vertical: true)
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

    private var mainText: String {
        if derived.freeMode {
            return "28 天计划已全部完成 · 当前为自由复习；错点与到期卡会优先出现在抽卡里。"
        }
        if let paceCards = derived.recentPaceCards, paceCards > 0, let eta = derived.etaDate {
            let etaText = AdaptivePlan.etaLabel(eta, today: model.today)
            var s = "今日建议约 \(paceCards) 张（近 7 天日均）· 预计 \(etaText) 完成"
            if let d = derived.etaDays, d >= 1, d <= 999 { s += "（约 \(d) 个学习日）" }
            return s
        }
        return "开始学习后，会按你最近 7 天的实际速度估算完成日期。"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text("动态计划")
                    .font(LvFont.serif(12.5, .bold))
                    .foregroundColor(c.inkStrong)
                Spacer()
                if let behind = derived.planBehindDays, !derived.freeMode {
                    Text(AdaptivePlan.behindLabel(behind))
                        .font(LvFont.sans(10, .bold))
                        .foregroundColor(behindColor)
                }
            }
            Text(mainText)
                .font(LvFont.sans(10.5))
                .foregroundColor(c.ink)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 5)
            Text("没背完的范围自动带到后面继续，提前背完可提前进入下一天；本步已完成 \(derived.stepDone) / \(derived.stepTotal) 条，已走完 \(derived.stepsCompleted) / 28 天。")
                .font(LvFont.sans(10))
                .foregroundColor(c.muted)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 3)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 16, fill: c.card, border: c.line)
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
