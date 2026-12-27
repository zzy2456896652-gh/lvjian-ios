import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived
    var showFooter: Bool = true

    private var startLabel: String {
        if derived.freeMode { return "自由复习" }
        if derived.planDay == nil { return "计划尚未开始" }
        return "开始今日背诵"
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [c.homeGradTop, c.homeGradMid, c.homeGradBottom], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            HomeBackdrop()
            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        HomeHeader(derived: derived)
                        Spacer().frame(height: 14)
                        HomeTaskSheet(derived: derived)
                        Spacer().frame(height: 18)
                        LvButton(
                            text: startLabel, height: 50, corner: 8, fontSize: 14,
                            trailingSymbol: "arrow.right",
                            enabled: derived.planStarted || derived.planDay != nil
                        ) {
                            model.startOrResumeStudy()
                        }
                        .padding(.horizontal, 20)

                        Spacer().frame(height: 14)
                        HStack(spacing: 10) {
                            HomeStatPill(symbol: "timer", value: Fmt.dur(derived.todayMs), label: "今日")
                            HomeStatPill(symbol: "hourglass", value: Fmt.durShort(derived.totalMs), label: "累计")
                            HomeStatPill(symbol: "flame.fill", value: "\(derived.streak) 天", label: "连诵")
                        }
                        .padding(.horizontal, 20)
                        Spacer().frame(height: 10)
                    }
                }
                if showFooter {
                    HomeFooter()
                }
            }
        }
        .background(c.bg.ignoresSafeArea())
    }
}

// MARK: - 背景笔触与水印

private struct HomeBackdrop: View {
    @Environment(\.lvColors) private var c

    var body: some View {
        ZStack {
            if !c.isNight {
                Canvas { ctx, size in
                    let step: CGFloat = 31
                    var y: CGFloat = step
                    while y < size.height {
                        var p = Path()
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: size.width, y: y))
                        ctx.stroke(p, with: .color(c.homeGridLine), lineWidth: 1)
                        y += step
                    }
                    var m = Path()
                    m.move(to: CGPoint(x: 40, y: 0))
                    m.addLine(to: CGPoint(x: 40, y: size.height))
                    ctx.stroke(m, with: .color(c.homeMarginLine), lineWidth: 1.2)
                }
                .ignoresSafeArea()
            } else {
                GeometryReader { geo in
                    ZStack {
                        RadialGradient(
                            colors: [c.homeGlowGold, Color.clear],
                            center: UnitPoint(x: 0.82, y: 0),
                            startRadius: 0,
                            endRadius: geo.size.width * 0.95
                        )
                        RadialGradient(
                            colors: [c.homeGlowCool, Color.clear],
                            center: UnitPoint(x: 0, y: 0.96),
                            startRadius: 0,
                            endRadius: geo.size.width * 0.95
                        )
                    }
                }
                .ignoresSafeArea()
            }

            Text(c.isNight ? "墨" : "律")
                .font(LvFont.serif(260, .bold))
                .foregroundColor(c.homeWatermark)
                .padding(.trailing, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .ignoresSafeArea()
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 顶栏

private struct HomeHeader: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    var body: some View {
        HStack {
            HStack(spacing: 9) {
                Text("律")
                    .font(LvFont.serif(19, .bold))
                    .foregroundColor(c.logoSealInk)
                    .frame(width: 34, height: 34)
                    .background(c.logoSealBg)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(c.logoSealBorder, lineWidth: 1))
                    .rotationEffect(.degrees(-2))
                VStack(alignment: .leading, spacing: 0) {
                    Text("律笺")
                        .font(LvFont.serif(19, .bold))
                        .kerning(2.2)
                        .foregroundColor(c.homeBrandInk)
                    Text("法学背诵 · 手札")
                        .font(LvFont.sans(8.5))
                        .kerning(0.5)
                        .foregroundColor(c.homeBrandSub)
                }
            }
            Spacer(minLength: 8)
            HStack(spacing: 8) {
                Button(action: { model.toggleTheme() }) {
                    Image(systemName: c.isNight ? "sun.max.fill" : "moon.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(c.themeToggleInk)
                        .frame(width: 36, height: 36)
                        .background(c.themeToggleBg)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(c.themeToggleBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(c.isNight ? "切换到白天模式" : "切换到夜间模式")

                // 统一入口：今日计划 / 知识框架 / 错点本 / 统计 / 同步 / 设置 全收在这里
                Button(action: { model.openMenu() }) {
                    HStack(spacing: 5) {
                        Image(systemName: "square.grid.2x2.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("更多")
                            .font(LvFont.sans(11, .bold))
                            .kerning(0.6)
                    }
                    .foregroundColor(c.themeToggleInk)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(c.themeToggleBg)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(c.themeToggleBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("更多功能")
            }
        }
        .padding(.leading, 22)
        .padding(.trailing, 20)
        .padding(.top, 16)
    }
}

// MARK: - 今日任务笺

private struct HomeTaskSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived
    @State private var sealScale: CGFloat = 1

    private var progressLabel: String {
        if derived.freeMode { return "28 天已走完" }
        if derived.planDay == nil { return "计划未开始" }
        return "第 \(derived.effectiveDay) 天 / 28"
    }

    private var subtitle: String {
        if derived.freeMode { return "28 天计划已完成 · 自由复习与错点回炉" }
        if let pd = derived.planDay { return pd.method }
        return "在设置里选择开始日期，从第 1 天开始"
    }

    /// 任务笺主标题（自由复习 / 当天计划标题 / 未开始占位）
    private func sheetTitle(_ d: Derived) -> String {
        if d.freeMode { return "自由复习" }
        if let pd = d.planDay { return pd.title }
        return "28 天计划"
    }

    private func sheetProgressLabel(done: Int, total: Int) -> String {
        if derived.freeMode { return "今日已完成 \(done) / \(total) 条" }
        if derived.planDay?.taskKind == .mistakesOnly { return "错点已清 \(done) / \(total) 条" }
        return "本步已完成 \(done) / \(total) 条"
    }

    var body: some View {
        let signed = derived.checkedInToday
        let total = derived.todayTaskTotal
        let done = derived.todayDone
        let pct = total > 0 ? min(max(Int((Double(done) / Double(total) * 100.0).rounded()), 0), 100) : 0
        let barFraction: CGFloat = total > 0 ? min(max(CGFloat(done) / CGFloat(total), 0.03), 1) : 0
        let title = sheetTitle(derived)
        let count = title.count
        // 标题按字数自适应字号（用表达式一次性算出，避免在 ViewBuilder 里给 let 赋值）。
        let titleSize: CGFloat = count <= 9 ? 36 : (count <= 14 ? 27 : (count <= 20 ? 22 : 19))

        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    Text(Fmt.dateDot(model.today))
                        .font(LvFont.sans(9.5))
                        .kerning(0.5)
                        .foregroundColor(c.sheetTopText)
                        .fixedSize()
                    DashedDivider(color: c.sheetTopText.opacity(0.4))
                        .frame(height: 2)
                        .padding(.horizontal, 8)
                    Text(progressLabel)
                        .font(LvFont.sans(9.5))
                        .kerning(0.5)
                        .foregroundColor(c.sheetTopText)
                        .lineLimit(1)
                        .fixedSize()
                }
                .padding(.trailing, 50)

                Spacer().frame(height: 16)
                Text(derived.freeMode ? "自 由 复 习" : "今 日 背 诵")
                    .font(LvFont.sans(10, .bold))
                    .kerning(3.2)
                    .foregroundColor(c.sheetKicker)
                Spacer().frame(height: 7)
                Text(LvText.accentDigits(title, base: c.sheetTitle, accent: c.sheetTitleAccent))
                    .font(LvFont.serif(titleSize, .bold))
                    .kerning(1)
                    .lineSpacing(titleSize * 0.14)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer().frame(height: 18)
                LvProgressBar(
                    fraction: barFraction, height: 4,
                    track: c.sheetProgressTrack, start: c.sheetProgressStart, end: c.sheetProgressEnd
                )
                .padding(.horizontal, 4)
                Spacer().frame(height: 8)
                HStack {
                    Text(sheetProgressLabel(done: done, total: total))
                        .font(LvFont.sans(10))
                        .kerning(0.3)
                        .foregroundColor(c.sheetMeta)
                    Spacer()
                    Text("\(pct)%")
                        .font(LvFont.sans(10, .bold))
                        .foregroundColor(c.sheetMeta)
                }
                .padding(.horizontal, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(LinearGradient(colors: [c.sheetTop, c.sheetBottom], startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(c.sheetBorder, lineWidth: 1))
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(c.sheetInnerLine, lineWidth: 1)
                    .padding(5)
            )

            // 右上 40×40 竖排签到印章
            Button(action: { model.checkIn() }) {
                Text(signed ? "已\n签" : "签\n到")
                    .font(LvFont.serif(12.5, .bold))
                    .kerning(1)
                    .multilineTextAlignment(.center)
                    .lineSpacing(1)
                    .foregroundColor(signed ? c.sealOnInk : c.sealInk)
                    .frame(width: 40, height: 40)
                    .background(
                        LinearGradient(
                            colors: signed ? [c.sealOnBgStart, c.sealOnBgEnd] : [c.sealBg, c.sealBg],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(signed ? c.sealOnBorder : c.sealBorder, lineWidth: 1.6)
                    )
                    .rotationEffect(.degrees(signed ? -6 : 3))
                    .scaleEffect(sealScale)
            }
            .buttonStyle(.plain)
            .disabled(signed)
            .padding(.top, 12)
            .padding(.trailing, 12)
            .accessibilityLabel("签到盖章")
            .onChange(of: signed) { _, newValue in
                guard newValue, !model.reduceMotion else { return }
                withAnimation(.easeOut(duration: 0.11)) { sealScale = 1.45 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
                    withAnimation(.easeInOut(duration: 0.1)) { sealScale = 0.92 }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.21) {
                    withAnimation(.easeOut(duration: 0.11)) { sealScale = 1.0 }
                }
            }
        }
        .padding(.horizontal, 20)
    }
}

private struct DashedDivider: View {
    let color: Color

    var body: some View {
        GeometryReader { geo in
            Path { p in
                p.move(to: CGPoint(x: 0, y: geo.size.height / 2))
                p.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height / 2))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        }
    }
}

// MARK: - 底部导航（紧凑屏）：首页 + 统一入口

private struct HomeFooter: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(spacing: 28) {
            FootEntry(symbol: "book.fill", label: "背诵", selected: true, action: {})
            FootEntry(symbol: "square.grid.2x2.fill", label: "更多", selected: false, action: { model.openMenu() })
        }
        .padding(.top, 6)
        .padding(.bottom, 14)
    }
}

private struct FootEntry: View {
    @Environment(\.lvColors) private var c
    let symbol: String
    let label: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(selected ? c.footOnCharInk : c.footCharInk)
                    .frame(width: 38, height: 30)
                    .background(selected ? c.footOnCharBg : c.footCharBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(selected ? c.footOnCharBorder : c.footCharBorder, lineWidth: 1)
                    )
                Text(label)
                    .font(LvFont.sans(9, selected ? .bold : .regular))
                    .kerning(1)
                    .foregroundColor(selected ? c.footOnLabel : c.footLabel)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - 首页小统计胶囊（图标 + 数值 + 标签）

private struct HomeStatPill: View {
    @Environment(\.lvColors) private var c
    let symbol: String
    let value: String
    let label: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(c.primary)
                .frame(width: 24, height: 24)
                .background(c.primary.opacity(0.12))
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(LvFont.serif(13, .bold))
                    .foregroundColor(c.homeBrandInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(label)
                    .font(LvFont.sans(8.5))
                    .kerning(0.5)
                    .foregroundColor(c.homeBrandSub)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(c.themeToggleBg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(c.themeToggleBorder, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label) \(value)")
    }
}
