import SwiftUI

/// 月历星期表头（周一为第一列）
private let weekdayHeads = ["一", "二", "三", "四", "五", "六", "日"]

struct StatsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    var body: some View {
        let totals = derived.totals
        let cal = derived.calendar
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                if model.zeroUi {
                    ZenHead(title: "学习统计", sub: "第 \(derived.effectiveDay) 天 · 已连续打卡 \(derived.streak) 天", onBack: { model.goHome() }, onMenu: { model.openMenu() })
                } else {
                    SubNav(onHome: { model.goHome() }, onMenu: { model.openMenu() })
                }
                PageHead(
                    title: "学习统计",
                    subtitle: "第 \(derived.effectiveDay) 天 · 已连续打卡 \(derived.streak) 天",
                    chip: "实时计算"
                )

                overview(totals: totals)
                Spacer().frame(height: 12)
                durationPanel(cal: cal, totals: totals)
                Spacer().frame(height: 12)
                levelPanel(totals: totals)
                Spacer().frame(height: 12)
                subjectPanel()
                Text("用时系数：≤6 秒 ×1 ｜ ≤15 秒 ×0.9 ｜ ≤30 秒 ×0.75 ｜ 更慢 ×0.55（单卡封顶 2 分钟）")
                    .font(LvFont.sans(9.5))
                    .foregroundColor(c.muted)
                    .lineSpacing(4)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 14)
                    .padding(.bottom, 22)
                    .padding(.horizontal, 2)
            }
            .padding(.horizontal, 18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(c.bg.ignoresSafeArea())
    }

    // MARK: - 掌握度总览

    @ViewBuilder
    private func overview(totals: Totals) -> some View {
        HStack(alignment: .center, spacing: 16) {
            RingProgress(
                percent: totals.overallPct, size: 104, strokeWidth: 9,
                accent: c.primary, track: c.ringTrack, centerBg: c.card
            ) {
                VStack(spacing: 0) {
                    HStack(alignment: .bottom, spacing: 1) {
                        Text("\(totals.overallPct)")
                            .font(LvFont.serif(28, .bold))
                            .foregroundColor(c.ringNumber)
                        Text("%")
                            .font(LvFont.sans(12, .bold))
                            .foregroundColor(c.ringNumber)
                            .padding(.bottom, 4)
                    }
                    Text("全库掌握度")
                        .font(LvFont.sans(9))
                        .foregroundColor(c.muted)
                }
            }
            .frame(width: 104, height: 104)

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .lastTextBaseline) {
                    Text("已学要点")
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.muted)
                    Spacer(minLength: 4)
                    HStack(spacing: 0) {
                        Text(Fmt.int(totals.learned))
                            .font(LvFont.sans(13, .bold))
                            .foregroundColor(c.inkStrong)
                        Text(" / \(Fmt.int(totals.totalCards))")
                            .font(LvFont.sans(11))
                            .foregroundColor(c.muted)
                    }
                    .lineLimit(1)
                }
                Spacer().frame(height: 8)
                HStack(alignment: .lastTextBaseline) {
                    Text("已学掌握度")
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.muted)
                    Spacer(minLength: 4)
                    HStack(alignment: .lastTextBaseline, spacing: 1) {
                        Text("\(totals.learnedPct)")
                            .font(LvFont.serif(17, .bold))
                            .foregroundColor(c.ringNumber)
                        Text("%")
                            .font(LvFont.sans(10, .bold))
                            .foregroundColor(c.ringNumber)
                    }
                    .lineLimit(1)
                }
                Spacer().frame(height: 8)
                Text("自评基准分 × 答题用时系数，再按要点加权；学习时长另计入统计。")
                    .font(LvFont.sans(9.5))
                    .foregroundColor(c.muted)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 18, fill: c.card, border: c.line)
    }

    // MARK: - 学习时长面板

    @ViewBuilder
    private func durationPanel(cal: CalendarData, totals: Totals) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .lastTextBaseline) {
                Text("学习时长")
                    .font(LvFont.serif(15, .bold))
                    .foregroundColor(c.inkStrong)
                Spacer()
                Text("有效学习 · 已计入熟练度")
                    .font(LvFont.sans(10))
                    .foregroundColor(c.muted)
            }
            Spacer().frame(height: 12)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(Fmt.dur(derived.todayMs))
                        .font(LvFont.serif(26, .bold))
                        .foregroundColor(c.inkStrong)
                    Spacer().frame(height: 3)
                    Text("今日已学 · \(derived.todayReviewed) 条")
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.muted)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    HStack(spacing: 0) {
                        Text("累计 ")
                            .font(LvFont.sans(10.5))
                            .foregroundColor(c.muted)
                        Text(Fmt.durShort(derived.totalMs))
                            .font(LvFont.sans(12.5, .bold))
                            .foregroundColor(c.inkStrong)
                    }
                    Spacer().frame(height: 4)
                    HStack(spacing: 0) {
                        Text("日均 ")
                            .font(LvFont.sans(10.5))
                            .foregroundColor(c.muted)
                        Text(Fmt.durShort(derived.avgDailyMs))
                            .font(LvFont.sans(12.5, .bold))
                            .foregroundColor(c.inkStrong)
                    }
                }
            }
            Spacer().frame(height: 14)

            HStack {
                Text("\(cal.year) 年 \(cal.month) 月")
                    .font(LvFont.sans(12.5, .bold))
                    .foregroundColor(c.inkStrong)
                Spacer()
                Text("已学 \(cal.studyDays) 天 · 休息 \(cal.restDays) 天")
                    .font(LvFont.sans(10))
                    .foregroundColor(c.muted)
            }
            Spacer().frame(height: 10)

            // 星期表头（周一为第一列）
            HStack(spacing: 5) {
                ForEach(0..<weekdayHeads.count, id: \.self) { i in
                    Text(weekdayHeads[i])
                        .font(LvFont.sans(10))
                        .foregroundColor(c.calDow)
                        .frame(maxWidth: .infinity)
                }
            }
            Spacer().frame(height: 5)

            CalendarGrid(cal: cal)

            Spacer().frame(height: 10)
            // 图例
            HStack(spacing: 12) {
                HStack(spacing: 3) {
                    Text("少").font(LvFont.sans(9.5)).foregroundColor(c.muted)
                    LegendSwatch(bg: c.calLv1Bg)
                    LegendSwatch(bg: c.calLv2Bg)
                    LegendSwatch(bg: c.calLv3Bg)
                    LegendSwatch(bg: c.calLv4Bg)
                    Text("多").font(LvFont.sans(9.5)).foregroundColor(c.muted)
                }
                HStack(spacing: 4) {
                    LegendSwatch(bg: c.calTodayBg)
                    Text("今天 \(cal.todayMinutes) 分").font(LvFont.sans(9.5)).foregroundColor(c.muted)
                }
                HStack(spacing: 4) {
                    LegendSwatch(bg: c.calRestBg, border: c.line)
                    Text("休息").font(LvFont.sans(9.5)).foregroundColor(c.muted)
                }
                Spacer(minLength: 0)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)

            Spacer().frame(height: 10)
            HStack {
                Text("每要点平均 \(derived.perPointAvgSeconds) 秒")
                    .font(LvFont.sans(10))
                    .foregroundColor(c.muted)
                Spacer()
                Text("近 7 天日均 \(Fmt.dur(cal.weekAvgMs))")
                    .font(LvFont.sans(10))
                    .foregroundColor(c.muted)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 18, fill: c.card, border: c.line)
    }

    // MARK: - 掌握等级分布

    @ViewBuilder
    private func levelPanel(totals: Totals) -> some View {
        let levelTotal = max(totals.graded, 1)
        let order: [(Grade, Color)] = [
            (.precise, c.lvPrecise),
            (.know, c.lvKnow),
            (.fuzzy, c.lvFuzzy),
            (.forgot, c.lvForgot),
        ]
        let visible = order.filter { (totals.levelCounts[$0.0] ?? 0) > 0 }
        let sumPositive = max(visible.reduce(0) { $0 + (totals.levelCounts[$1.0] ?? 0) }, 1)

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .lastTextBaseline) {
                Text("掌握等级分布")
                    .font(LvFont.serif(15, .bold))
                    .foregroundColor(c.inkStrong)
                Spacer()
                Text("已学 \(Fmt.int(totals.graded)) 条")
                    .font(LvFont.sans(10))
                    .foregroundColor(c.muted)
            }
            Spacer().frame(height: 12)

            GeometryReader { geo in
                let gap: CGFloat = 1.5
                let totalGap = gap * CGFloat(max(visible.count - 1, 0))
                let usable = max(geo.size.width - totalGap, 0)
                HStack(spacing: gap) {
                    ForEach(0..<visible.count, id: \.self) { i in
                        let n = totals.levelCounts[visible[i].0] ?? 0
                        Rectangle()
                            .fill(visible[i].1)
                            .frame(width: usable * CGFloat(n) / CGFloat(sumPositive))
                    }
                }
            }
            .frame(height: 9)
            .background(c.stackTrack)
            .clipShape(Capsule())

            Spacer().frame(height: 12)
            HStack(spacing: 10) {
                LevelLegend(grade: .precise, count: totals.levelCounts[.precise] ?? 0, total: levelTotal)
                LevelLegend(grade: .know, count: totals.levelCounts[.know] ?? 0, total: levelTotal)
            }
            Spacer().frame(height: 10)
            HStack(spacing: 10) {
                LevelLegend(grade: .fuzzy, count: totals.levelCounts[.fuzzy] ?? 0, total: levelTotal)
                LevelLegend(grade: .forgot, count: totals.levelCounts[.forgot] ?? 0, total: levelTotal)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 18, fill: c.card, border: c.line)
    }

    // MARK: - 分科目进度

    @ViewBuilder
    private func subjectPanel() -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .lastTextBaseline) {
                Text("分科目进度")
                    .font(LvFont.serif(15, .bold))
                    .foregroundColor(c.inkStrong)
                Spacer()
                Text("按要点计")
                    .font(LvFont.sans(10))
                    .foregroundColor(c.muted)
            }
            Spacer().frame(height: 6)
            ForEach(derived.subjects) { s in
                SubjectRow(summary: s)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 18, fill: c.card, border: c.line)
    }
}

// MARK: - 月历

private struct CalendarGrid: View {
    let cal: CalendarData

    var body: some View {
        let total = cal.leadingBlanks + cal.cells.count
        let rows = (total + 6) / 7
        VStack(spacing: 5) {
            ForEach(0..<max(rows, 1), id: \.self) { r in
                HStack(spacing: 5) {
                    ForEach(0..<7, id: \.self) { col in
                        let idx = r * 7 + col
                        if idx < cal.leadingBlanks {
                            Color.clear
                                .aspectRatio(1, contentMode: .fit)
                                .frame(maxWidth: .infinity)
                        } else {
                            let cellIndex = idx - cal.leadingBlanks
                            if cellIndex >= 0 && cellIndex < cal.cells.count {
                                CalCell(cell: cal.cells[cellIndex])
                            } else {
                                Color.clear
                                    .aspectRatio(1, contentMode: .fit)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct CalCell: View {
    @Environment(\.lvColors) private var c
    let cell: CalendarCell

    var body: some View {
        let style = styleFor(cell.kind)
        let sub = subText(cell)
        let subBold: Bool = {
            if case .today = cell.kind { return true }
            if case .lv4 = cell.kind { return true }
            return false
        }()
        VStack(spacing: 0) {
            Text(cell.dayOfMonth.map(String.init) ?? "")
                .font(LvFont.sans(11, .medium))
                .foregroundColor(style.fg)
            if !sub.isEmpty {
                Text(sub)
                    .font(LvFont.sans(8.5, subBold ? .bold : .regular))
                    .foregroundColor(style.subFg ?? style.fg)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .aspectRatio(1, contentMode: .fit)
        .background(style.bg)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            if let border = style.border {
                RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(border, lineWidth: 1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(cell))
    }

    private func styleFor(_ kind: CellKind) -> (bg: Color, fg: Color, subFg: Color?, border: Color?) {
        switch kind {
        case .today: return (c.calTodayBg, c.calTodayInk, c.calTodayInk, nil)
        case .rest: return (c.calRestBg, c.calRestInk, nil, nil)
        case .lv1: return (c.calLv1Bg, c.calLv1Ink, nil, nil)
        case .lv2: return (c.calLv2Bg, c.calLv2Ink, nil, nil)
        case .lv3: return (c.calLv3Bg, c.calLv3Ink, nil, nil)
        case .lv4: return (c.calLv4Bg, c.calLv4Ink, nil, nil)
        case .future, .off, .blank: return (c.calFutureBg, c.calFutureInk, nil, c.calFutureStroke)
        }
    }

    private func subText(_ cell: CalendarCell) -> String {
        switch cell.kind {
        case .today: return "\(cell.minutes ?? 0)分"
        case .rest: return "休"
        case .lv1, .lv2, .lv3, .lv4: return "\(cell.minutes ?? 0)分"
        default: return ""
        }
    }

    private func accessibilityText(_ cell: CalendarCell) -> String {
        let day = cell.dayOfMonth.map { "\($0) 日" } ?? "空白"
        switch cell.kind {
        case .today: return "\(day)，今天，学习 \(cell.minutes ?? 0) 分钟"
        case .rest: return "\(day)，休息"
        case .lv1, .lv2, .lv3, .lv4: return "\(day)，学习 \(cell.minutes ?? 0) 分钟"
        case .future: return "\(day)，尚未到来"
        case .off, .blank: return "\(day)"
        }
    }
}

private struct LegendSwatch: View {
    let bg: Color
    var border: Color? = nil

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        shape
            .fill(bg)
            .frame(width: 8, height: 8)
            .overlay {
                if let b = border {
                    shape.strokeBorder(b, lineWidth: 1)
                }
            }
    }
}

// MARK: - 等级图例 / 科目行

private struct LevelLegend: View {
    @Environment(\.lvColors) private var c
    let grade: Grade
    let count: Int
    let total: Int

    var body: some View {
        let color = gradeColor(grade, c)
        let name: String = {
            switch grade {
            case .precise: return "精准 ◎"
            case .know: return "会了 ✓"
            case .fuzzy: return "模糊 △"
            case .forgot: return "忘了 ★"
            }
        }()
        let pct = Int((Double(count) * 100.0 / Double(max(total, 1))).rounded())
        HStack(spacing: 6) {
            Dot(color: color, size: 7)
            Text(name)
                .font(LvFont.sans(10.5))
                .foregroundColor(c.ink)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 0) {
                Text(Fmt.int(count))
                    .font(LvFont.sans(12, .bold))
                    .foregroundColor(c.inkStrong)
                Text("\(pct)%")
                    .font(LvFont.sans(9.5))
                    .foregroundColor(c.muted)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct SubjectRow: View {
    @Environment(\.lvColors) private var c
    let summary: SubjectSummary

    var body: some View {
        let color = subjectColor(summary.code, c)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Dot(color: color, size: 7)
                Text(summary.name)
                    .font(LvFont.sans(12.5, .bold))
                    .foregroundColor(c.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(Fmt.int(summary.learned)) / \(Fmt.int(summary.total)) 条")
                    .font(LvFont.sans(10.5))
                    .foregroundColor(c.muted)
                    .lineLimit(1)
            }
            Spacer().frame(height: 7)
            LvProgressBar(
                fraction: summary.total > 0 ? CGFloat(summary.learned) / CGFloat(summary.total) : 0,
                height: 4, track: c.barFieldBg, start: color, end: color
            )
            Spacer().frame(height: 6)
            HStack {
                Text("已背 \(summary.learnedPct)%")
                    .font(LvFont.sans(10))
                    .foregroundColor(c.muted)
                Spacer()
                Text("掌握度 \(summary.masteryPct)%")
                    .font(LvFont.sans(10))
                    .foregroundColor(c.muted)
                Spacer()
                Text("时长 \(Fmt.durShort(summary.timeMs))")
                    .font(LvFont.sans(10))
                    .foregroundColor(c.muted)
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
