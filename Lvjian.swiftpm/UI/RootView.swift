import SwiftUI

struct AppShell: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let night = model.themeMode.isNightAt(hour: model.hour)
        let colors = night ? LvColors.night : LvColors.day
        let zeroReady = model.derived != nil && !model.loading && model.loadError == nil
        RootView()
            .environment(\.lvColors, colors)
            .preferredColorScheme(night ? .dark : .light)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    model.onAppForeground()
                } else {
                    model.onAppBackground()
                }
            }
            .task(id: "\(model.zeroUi)-\(zeroReady)") {
                // 零界面：数据就绪后自动进入当前第一张卡（没有首页与开始按钮）
                if zeroReady && model.zeroUi {
                    model.autoEnterZeroStudyOnLaunch()
                }
            }
    }
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    @Environment(\.horizontalSizeClass) private var hSize

    var body: some View {
        ZStack {
            c.bg.ignoresSafeArea()
            if model.loading {
                LoadingView()
            } else if let err = model.loadError {
                ErrorView(message: err, onRetry: { model.retry() })
            } else if let derived = model.derived {
                content(derived)
            }
            ToastView()
            // 零界面：长按背卡唤出的「光幕」菜单（覆盖层，不走 sheet）
            if model.menuOpen && model.zeroUi, let hubDerived = model.derived {
                AmbientHub(derived: hubDerived)
                    .zIndex(10)
            }
        }
        .animation(.easeInOut(duration: model.reduceMotion ? 0 : 0.18), value: model.menuOpen)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 20_000_000_000)
                if Task.isCancelled { break }
                await MainActor.run { model.refreshClock() }
            }
        }
        .sheet(isPresented: Binding(get: { model.menuOpen && !model.zeroUi }, set: { if !$0 { model.closeMenu() } })) {
            MenuSheetView()
                .environmentObject(model)
        }
    }

    @ViewBuilder
    private func content(_ derived: Derived) -> some View {
        if model.screen == .study {
            if model.zeroUi {
                AmbientStudyScreen(derived: derived)
            } else {
                StudyView(derived: derived)
                    .frame(maxWidth: hSize == .regular ? 680 : .infinity)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else if model.screen == .home && model.zeroUi {
            // 零界面暂歇屏：整屏氛围，不套内容宽度约束
            AmbientRestScreen(derived: derived)
        } else {
            // 首页直接就是背诵主界面；其他功能统一收进「更多」。iPad 不再常驻侧边栏。
            screenContent(derived, regular: hSize == .regular)
                .frame(maxWidth: hSize == .regular ? (model.screen == .home ? 560 : 640) : .infinity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(c.bg.ignoresSafeArea())
        }
    }

    @ViewBuilder
    private func screenContent(_ derived: Derived, regular: Bool) -> some View {
        switch model.screen {
        case .home:
            HomeView(derived: derived, showFooter: !regular)
        case .today:
            TodayView(derived: derived)
        case .framework:
            FrameworkView(derived: derived)
        case .mistakes:
            MistakesView(derived: derived)
        case .stats:
            StatsView(derived: derived)
        case .settings:
            SettingsView(derived: derived)
        case .sync:
            SyncView(derived: derived)
        case .study:
            StudyView(derived: derived)
        }
    }
}

// MARK: - 轻提示

struct ToastView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c

    var body: some View {
        if let t = model.toast {
            VStack {
                Spacer()
                Text(t.text)
                    .font(LvFont.sans(12))
                    .foregroundColor(c.toastInk)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(c.toastBg)
                    .clipShape(Capsule())
                    .padding(.horizontal, 24)
                    .padding(.bottom, 96)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
            .task(id: t.id) {
                try? await Task.sleep(nanoseconds: 2_300_000_000)
                await MainActor.run { model.clearToast(t.id) }
            }
        }
    }
}

// MARK: - 加载 / 错误

struct LoadingView: View {
    @Environment(\.lvColors) private var c

    var body: some View {
        VStack(spacing: 0) {
            Text("律")
                .font(LvFont.serif(28, .bold))
                .foregroundColor(c.logoSealInk)
                .frame(width: 52, height: 52)
                .background(c.logoSealBg)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(c.logoSealBorder, lineWidth: 1))
            Text("律笺")
                .font(LvFont.serif(24, .bold))
                .kerning(3)
                .foregroundColor(c.inkStrong)
                .padding(.top, 16)
            Text("正在整理卡片库与学习记录…")
                .font(LvFont.sans(11))
                .foregroundColor(c.muted)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(c.bg.ignoresSafeArea())
    }
}

struct ErrorView: View {
    @Environment(\.lvColors) private var c
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Text("数据导入失败")
                .font(LvFont.serif(20, .bold))
                .foregroundColor(c.red)
            Text(message)
                .font(LvFont.sans(11.5))
                .foregroundColor(c.muted)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.top, 10)
                .padding(.horizontal, 30)
            LvButton(text: "重试导入", height: 46, corner: 10, fontSize: 13, action: onRetry)
                .padding(.top, 18)
                .padding(.horizontal, 30)
                .frame(maxWidth: 360)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(c.bg.ignoresSafeArea())
    }
}

// MARK: - iPad 侧边导航

struct SidebarView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    private var progressFraction: CGFloat {
        if derived.freeMode { return 1 }
        return CGFloat(derived.effectiveDay) / 28.0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 品牌
            HStack(spacing: 10) {
                Text("律")
                    .font(LvFont.serif(20, .bold))
                    .foregroundColor(c.logoSealInk)
                    .frame(width: 38, height: 38)
                    .background(c.logoSealBg)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(c.logoSealBorder, lineWidth: 1))
                    .rotationEffect(.degrees(-2))
                VStack(alignment: .leading, spacing: 1) {
                    Text("律笺")
                        .font(LvFont.serif(19, .bold))
                        .kerning(2)
                        .foregroundColor(c.homeBrandInk)
                    Text("法学背诵 · 手札")
                        .font(LvFont.sans(8.5))
                        .kerning(0.5)
                        .foregroundColor(c.homeBrandSub)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 20)

            Text("学习")
                .font(LvFont.sans(10, .bold))
                .kerning(1.5)
                .foregroundColor(c.muted)
                .padding(.horizontal, 20)
                .padding(.bottom, 6)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 4) {
                    SideItem(symbol: "house.fill", title: "首页", selected: model.screen == .home) { model.go(.home) }
                    SideItem(symbol: "calendar", title: "今日计划", selected: model.screen == .today) { model.go(.today) }
                    SideItem(symbol: "square.stack.3d.up.fill", title: "知识框架", selected: model.screen == .framework) { model.go(.framework) }
                    SideItem(
                        symbol: "flag.fill", title: "错点本", selected: model.screen == .mistakes,
                        badge: derived.mistakes.isEmpty ? nil : "\(derived.mistakes.count)"
                    ) { model.go(.mistakes) }
                    SideItem(symbol: "chart.bar.fill", title: "学习统计", selected: model.screen == .stats) { model.go(.stats) }
                    Rectangle()
                        .fill(c.line)
                        .frame(height: 1)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 8)
                    SideItem(symbol: "gearshape.fill", title: "设置", selected: model.screen == .settings) { model.go(.settings) }
                    SideItem(symbol: "icloud.and.arrow.up", title: "百度网盘同步", selected: model.screen == .sync) { model.go(.sync) }
                }
                .padding(.horizontal, 10)
            }

            Spacer(minLength: 8)

            // 底部：28 天进度 + 主题切换
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text(derived.freeMode ? "28 天已走完" : "第 \(derived.effectiveDay) 天 / 28")
                        .font(LvFont.serif(12, .bold))
                        .foregroundColor(c.inkStrong)
                    Spacer()
                    Text(derived.week.title)
                        .font(LvFont.sans(9))
                        .foregroundColor(c.muted)
                        .lineLimit(1)
                }
                LvProgressBar(
                    fraction: progressFraction, height: 4,
                    track: c.track, start: c.primary, end: c.primary
                )
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 10))
                        .foregroundColor(c.streakInk)
                    Text(derived.checkedInToday ? "已签 · 连续 \(derived.streak) 天" : "连续 \(derived.streak) 天")
                        .font(LvFont.sans(10.5, .bold))
                        .foregroundColor(c.streakInk)
                    Spacer(minLength: 0)
                }
                Button(action: { model.toggleTheme() }) {
                    HStack(spacing: 6) {
                        Image(systemName: c.isNight ? "sun.max.fill" : "moon.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text(c.isNight ? "切到白天" : "切到夜间")
                            .font(LvFont.sans(11, .semibold))
                    }
                    .foregroundColor(c.themeToggleInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 32)
                    .background(c.themeToggleBg)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(c.themeToggleBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .lvCard(c, radius: 16, fill: c.card, border: c.line)
            .padding(.horizontal, 12)
            .padding(.bottom, 14)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(c.cardAlt.ignoresSafeArea())
    }
}

struct SideItem: View {
    @Environment(\.lvColors) private var c
    let symbol: String
    let title: String
    let selected: Bool
    var badge: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 20)
                Text(title)
                    .font(LvFont.sans(13.5, selected ? .bold : .medium))
                Spacer(minLength: 0)
                if let badge = badge {
                    Text(badge)
                        .font(LvFont.sans(10, .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(selected ? c.chipOnCountBg : c.chipCountBg)
                        .foregroundColor(selected ? c.chipOnCountInk : c.chipCountInk)
                        .clipShape(Capsule())
                }
            }
            .foregroundColor(selected ? c.chipOnInk : c.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(selected ? c.chipOnBg : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 启动入口

@main
struct LvjianApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            AppShell()
                .environmentObject(model)
        }
    }
}
