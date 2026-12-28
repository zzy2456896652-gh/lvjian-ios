import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                if model.zeroUi {
                    ZenHead(title: "设置", sub: "主题、计划、零界面与百度网盘同步", onBack: { model.goHome() }, onMenu: { model.openMenu() })
                } else {
                    SubNav(onHome: { model.goHome() }, onMenu: { model.openMenu() })
                    PageHead(title: "设置", subtitle: "主题模式、每组张数、28 天计划与百度网盘同步")
                }

                themeCard
                Spacer().frame(height: 12)
                groupSizeCard
                Spacer().frame(height: 12)
                planCard
                Spacer().frame(height: 12)
                zeroCard
                Spacer().frame(height: 12)
                syncCard
                Spacer().frame(height: 12)
                motionCard
                Spacer().frame(height: 16)
                footer
            }
            .padding(.horizontal, 18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(c.bg.ignoresSafeArea())
    }

    // MARK: 主题模式

    private var themeCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("主题模式")
                .font(LvFont.serif(13.5, .bold))
                .foregroundColor(c.inkStrong)
            Spacer().frame(height: 5)
            Text("白天用 A 宣纸法典，夜间用 B 墨夜砚台；自动模式按本地时间 18:00–6:00 切换为夜间。手动切换首页日月后即锁定并记住。")
                .font(LvFont.sans(10.5))
                .foregroundColor(c.muted)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
            Spacer().frame(height: 11)
            HStack(spacing: 8) {
                ForEach(ThemeMode.allCases, id: \.self) { mode in
                    let selected = model.themeMode == mode
                    Button {
                        model.setThemeMode(mode)
                    } label: {
                        Text(themeLabel(mode))
                            .font(LvFont.sans(11.5, selected ? .bold : .regular))
                            .foregroundColor(selected ? c.chipOnInk : c.chipInk)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(selected ? c.chipOnBg : c.chipBg)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(selected ? c.chipOnBorder : c.chipBorder, lineWidth: 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
                }
            }
            Spacer().frame(height: 7)
            Text(themeStatus)
                .font(LvFont.sans(10))
                .foregroundColor(c.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 18, fill: c.card, border: c.line)
    }

    private func themeLabel(_ mode: ThemeMode) -> String {
        switch mode {
        case .day: return "白天 ☀"
        case .night: return "夜间 ☾"
        case .auto: return "自动"
        }
    }

    private var themeStatus: String {
        switch model.themeMode {
        case .day: return "当前：白天（宣纸法典）"
        case .night: return "当前：夜间（墨夜砚台）"
        case .auto: return "当前：自动 · 18:00–6:00 为夜间"
        }
    }

    // MARK: 每组卡片数

    private var groupSizeCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("每组卡片数")
                .font(LvFont.serif(13.5, .bold))
                .foregroundColor(c.inkStrong)
            Spacer().frame(height: 5)
            Text("每次「开始/继续背诵」抽一组，默认 15 张；错点与未学卡片优先入组。")
                .font(LvFont.sans(10.5))
                .foregroundColor(c.muted)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
            Spacer().frame(height: 11)
            HStack(spacing: 8) {
                ForEach([10, 15, 20], id: \.self) { n in
                    let selected = model.groupSize == n
                    Button {
                        model.setGroupSize(n)
                    } label: {
                        Text("\(n) 张")
                            .font(LvFont.sans(11.5, selected ? .bold : .regular))
                            .foregroundColor(selected ? c.chipOnInk : c.chipInk)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(selected ? c.chipOnBg : c.chipBg)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(selected ? c.chipOnBorder : c.chipBorder, lineWidth: 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 18, fill: c.card, border: c.line)
    }

    private var etaNote: String? {
        guard let eta = derived.etaDate, !derived.freeMode else { return nil }
        let perDay = derived.recentPaceCards.map { "（约 \($0) 张/天）" } ?? ""
        var s = "按近 7 天速度\(perDay) 预计 \(AdaptivePlan.etaLabel(eta, today: model.today)) 完成"
        if let behind = derived.planBehindDays { s += "（\(AdaptivePlan.behindLabel(behind))）" }
        return s
    }

    // MARK: 28 天计划

    private var planCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("28 天计划")
                .font(LvFont.serif(13.5, .bold))
                .foregroundColor(c.inkStrong)
            Spacer().frame(height: 8)
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("开始日期")
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.muted)
                    Text(Fmt.iso(derived.planStart ?? model.today))
                        .font(LvFont.serif(15, .bold))
                        .foregroundColor(c.inkStrong)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text("当前进度")
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.muted)
                    Text(derived.freeMode ? "28 天已走完" : "第 \(derived.effectiveDay) 天 / 28")
                        .font(LvFont.sans(12.5, .bold))
                        .foregroundColor(c.inkStrong)
                }
            }
            Spacer().frame(height: 6)
            Text("共 28 天、约 78 小时。每天的范围背完才进入下一天：没背完会自动顺延到今天继续，提前背完可提前进入下一天；下方「顺延 1 天」只移动原计划基准日，用于对照提前/落后。")
                .font(LvFont.sans(10.5))
                .foregroundColor(c.muted)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
            if let note = etaNote {
                Spacer().frame(height: 5)
                Text(note)
                    .font(LvFont.sans(10.5, .bold))
                    .foregroundColor(c.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer().frame(height: 11)
            HStack(spacing: 10) {
                LvButton(text: "从今天重新开始", height: 40, corner: 10, fontSize: 12, action: { model.setPlanStartToday() })
                GhostButton(text: "基准顺延 1 天", height: 40, corner: 10, fontSize: 12, action: { model.postponePlan() })
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 18, fill: c.card, border: c.line)
    }

    // MARK: 百度网盘同步

    private var syncCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("百度网盘同步")
                    .font(LvFont.serif(13.5, .bold))
                    .foregroundColor(c.inkStrong)
                Spacer(minLength: 8)
                Text(syncStatusText)
                    .font(LvFont.sans(10.5, .bold))
                    .foregroundColor(model.syncUi.authorized ? c.primary : c.muted)
                    .lineLimit(1)
            }
            Spacer().frame(height: 5)
            Text("把复习记录、每日学习时长、打卡与 28 天计划合并同步到你自己的百度网盘；两台设备连接同一百度账号后点「立即同步」即可，本地进度不会被覆盖。")
                .font(LvFont.sans(10.5))
                .foregroundColor(c.muted)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
            Spacer().frame(height: 11)
            GhostButton(
                text: model.syncUi.authorized ? "打开同步页" : "连接百度网盘并同步",
                height: 40, corner: 10, fontSize: 12,
                action: { model.go(.sync) }
            )
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 18, fill: c.card, border: c.line)
    }

    private var syncStatusText: String {
        if model.syncUi.authorized {
            let name = model.syncUi.userName.trimmingCharacters(in: .whitespacesAndNewlines)
            return "已连接 · " + (name.isEmpty ? "百度账号" : name)
        }
        return "未连接"
    }

    // MARK: 零界面与耳语朗读

    private var zeroCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("零界面模式")
                        .font(LvFont.serif(13.5, .bold))
                        .foregroundColor(c.inkStrong)
                    Text("打开 App 直接进入背卡，屏幕只留题目与释义：轻点翻面；翻面后轻点 = 会了，按住左右滑动 = 精准 / 模糊 / 忘了；长按任意处唤出光幕菜单。关闭则回到经典首页与按键评分。")
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.muted)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Toggle("", isOn: Binding(
                    get: { model.zeroUi },
                    set: { model.setZeroUi($0) }
                ))
                .labelsHidden()
                .tint(c.primary)
                .accessibilityLabel("零界面模式")
            }
            Spacer().frame(height: 12)
            Rectangle().fill(c.line.opacity(0.6)).frame(height: 1)
            Spacer().frame(height: 12)
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("耳语朗读")
                        .font(LvFont.serif(13.5, .bold))
                        .foregroundColor(c.inkStrong)
                    Text("零界面下自动朗读题目与释义，可熄屏听背；使用系统自带中文语音引擎，不额外联网。")
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.muted)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Toggle("", isOn: Binding(
                    get: { model.ttsEnabled },
                    set: { model.setTtsEnabled($0) }
                ))
                .labelsHidden()
                .tint(c.primary)
                .accessibilityLabel("耳语朗读")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 18, fill: c.card, border: c.line)
    }

    // MARK: 减少动画

    private var motionCard: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("减少动画")
                    .font(LvFont.serif(13.5, .bold))
                    .foregroundColor(c.inkStrong)
                Text("关闭翻卡淡入、评分切卡、进度环与印章回弹动效，保留色彩即时切换。")
                    .font(LvFont.sans(10.5))
                    .foregroundColor(c.muted)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Toggle("", isOn: Binding(
                get: { model.reduceMotion },
                set: { model.setReduceMotion($0) }
            ))
            .labelsHidden()
            .tint(c.primary)
            .accessibilityLabel("减少动画")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 18, fill: c.card, border: c.line)
    }

    // MARK: 版本说明

    private var footer: some View {
        Text(
            "律笺 v\(AppInfo.versionName) · 本地优先 · 可选百度网盘同步\n" +
                "内容库：3 科 · \(derived.frameworkChapterCount) 专题 · \(derived.frameworkPointCount) 考点 · \(derived.totalFrameworkCards) 张卡片\n" +
                "学习记录默认只保存在本机应用私有目录（state.json）；仅在你主动连接百度网盘并点击同步时，才会通过 HTTPS 读写你网盘「我的应用数据 / 律笺」下的同步文件。"
        )
        .font(LvFont.sans(10))
        .foregroundColor(c.muted)
        .lineSpacing(5)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.bottom, 24)
    }
}
