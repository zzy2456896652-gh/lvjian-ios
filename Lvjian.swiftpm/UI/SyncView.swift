import SwiftUI
import UIKit

struct SyncView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    @State private var copied = false

    var body: some View {
        let sync = model.syncUi
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                if model.zeroUi {
                    ZenHead(title: "百度网盘同步", sub: "两台设备连接同一百度账号，进度合并，不覆盖", onBack: { model.goHome() }, onMenu: { model.openMenu() })
                } else {
                    SubNav(onHome: { model.goHome() }, onMenu: { model.openMenu() })
                }
                PageHead(title: "百度网盘同步", subtitle: "两台设备连接同一百度账号，进度合并，不覆盖")

                // 本机进度概览
                SyncCard {
                    HStack(alignment: .top, spacing: 0) {
                        StatCol(value: Fmt.int(derived.totals.learned), label: "已学卡片")
                        StatCol(value: Fmt.durShort(derived.totalMs), label: "累计时长")
                        StatCol(value: Fmt.int(derived.dailyMs.count), label: "学习天数")
                    }
                }
                Spacer().frame(height: 12)

                if let flow = sync.authFlow {
                    authCard(flow)
                } else if !sync.authorized {
                    unconnectedCard(busy: sync.busy)
                } else {
                    connectedCard(sync)
                }

                if let msg = sync.message {
                    Spacer().frame(height: 10)
                    Text(msg)
                        .font(LvFont.sans(11.5))
                        .foregroundColor(sync.messageIsError ? c.red : c.chipOnInk)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 11)
                        .background(sync.messageIsError ? c.card : c.chipOnBg)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(sync.messageIsError ? c.red.opacity(0.4) : c.chipOnBorder, lineWidth: 1)
                        )
                }

                Spacer().frame(height: 12)

                SyncCard {
                    Text("同步说明")
                        .font(LvFont.serif(13.5, .bold))
                        .foregroundColor(c.inkStrong)
                    Spacer().frame(height: 7)
                    RuleLine(title: "同步内容", text: "复习记录（掌握度、稳定期、难度）、每日学习时长与张数、打卡、28 天计划与自适应步骤进度。")
                    RuleLine(title: "合并规则", text: "同一张卡以较晚的复习为准；各设备每日时长分别累加，不重复计分钟；打卡取并集；计划与步骤以最近修改为准并合并。")
                    RuleLine(title: "自动同步", text: "开启后：打开或回到律笺自动拉取云端进度；每次学习、打卡、改计划或标熟后约 15 秒自动上传；退到后台前再补推一次。关闭后仅点「立即同步」时联网。")
                    RuleLine(title: "存放位置", text: "百度网盘 · 我的应用数据 / 律笺 / lvjian / sync.json")
                    RuleLine(title: "隐私", text: "同步只访问你自己的百度网盘与百度授权接口；授权凭证只保存在本机应用私有目录，不写入日志。")
                }

                Spacer().frame(height: 16)
                Text("换设备时：旧设备打开一次律笺（自动上传）→ 新设备安装律笺并连接同一百度账号 → 回到律笺就会自动拉取。")
                    .font(LvFont.sans(10))
                    .foregroundColor(c.muted)
                    .lineSpacing(5)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 24)
            }
            .padding(.horizontal, 18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(c.bg.ignoresSafeArea())
    }

    // MARK: 授权中（设备码）

    @ViewBuilder
    private func authCard(_ flow: BaiduAuthFlow) -> some View {
        SyncCard {
            Text("连接百度网盘")
                .font(LvFont.serif(15, .bold))
                .foregroundColor(c.inkStrong)
            Spacer().frame(height: 6)
            Text("1. 点击「打开百度授权页」，登录你的百度账号并确认授权（授权码已自动带入）\n2. 授权完成后回到律笺，本页会自动变为「已连接」")
                .font(LvFont.sans(10.5))
                .foregroundColor(c.muted)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
            Spacer().frame(height: 14)
            Text(flow.userCode)
                .font(LvFont.serif(28, .bold))
                .kerning(5)
                .foregroundColor(c.inkStrong)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .padding(.horizontal, 10)
                .background(c.chipBg)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(c.chipBorder, lineWidth: 1))
                .textSelection(.enabled)
                .accessibilityLabel("授权码 \(flow.userCode.map(String.init).joined(separator: " "))")
            Spacer().frame(height: 7)
            Text("授权码 5 分钟内有效 · 等待授权中…")
                .font(LvFont.sans(10))
                .foregroundColor(c.muted)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
            Spacer().frame(height: 12)
            HStack(spacing: 10) {
                LvButton(text: "打开百度授权页", height: 44, corner: 11, fontSize: 12, action: {
                    if let url = URL(string: flow.authorizeUrl) {
                        UIApplication.shared.open(url)
                    }
                })
                GhostButton(text: copied ? "已复制" : "复制授权码", height: 44, corner: 11, fontSize: 12, action: {
                    UIPasteboard.general.string = flow.userCode
                    copied = true
                })
            }
            Spacer().frame(height: 8)
            GhostButton(text: "取消连接", height: 40, corner: 10, fontSize: 11.5, action: {
                model.cancelBaiduAuth()
            })
        }
        .onAppear { copied = false }
        .onChange(of: flow.userCode) { _, _ in copied = false }
    }

    // MARK: 未连接

    @ViewBuilder
    private func unconnectedCard(busy: Bool) -> some View {
        SyncCard {
            Text("尚未连接")
                .font(LvFont.serif(15, .bold))
                .foregroundColor(c.inkStrong)
            Spacer().frame(height: 6)
            Text("连接后，律笺会把学习进度备份到你自己的百度网盘「我的应用数据 / 律笺 / lvjian」。\n在另一台设备上安装律笺、连接同一个百度账号，再点「立即同步」，两边的进度就会合并。")
                .font(LvFont.sans(10.5))
                .foregroundColor(c.muted)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
            Spacer().frame(height: 13)
            LvButton(
                text: busy ? "正在获取授权码…" : "连接百度网盘",
                height: 46, corner: 12, fontSize: 13,
                enabled: !busy,
                action: { model.startBaiduAuth() }
            )
            Spacer().frame(height: 8)
            Text("授权在百度官方页面完成，律笺不会接触你的百度密码；授权约 30 天后需重新连接一次。")
                .font(LvFont.sans(10))
                .foregroundColor(c.muted)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: 已连接

    @ViewBuilder
    private func connectedCard(_ sync: SyncUiState) -> some View {
        SyncCard {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("已连接百度网盘")
                        .font(LvFont.serif(15, .bold))
                        .foregroundColor(c.inkStrong)
                    Spacer().frame(height: 4)
                    Text(sync.userName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "百度账号" : sync.userName)
                        .font(LvFont.sans(12.5, .bold))
                        .foregroundColor(c.ink)
                    Spacer().frame(height: 3)
                    Text(sync.lastSyncMs > 0 ? "上次同步 \(fmtDateTime(sync.lastSyncMs))" : "尚未同步过")
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                CountChip(text: sync.busy ? "同步中" : "已连接")
            }
            Spacer().frame(height: 13)
            LvButton(
                text: sync.busy ? "同步中…" : "立即同步",
                height: 46, corner: 12, fontSize: 13,
                enabled: !sync.busy,
                action: { model.syncNow() }
            )
            Spacer().frame(height: 12)
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("自动同步")
                        .font(LvFont.sans(12.5, .bold))
                        .foregroundColor(c.ink)
                    Text("打开 App 自动拉取，学习后自动上传（约 15 秒）")
                        .font(LvFont.sans(10))
                        .foregroundColor(c.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Toggle("", isOn: Binding(
                    get: { model.autoSync },
                    set: { model.setAutoSync($0) }
                ))
                .labelsHidden()
                .tint(c.primary)
                .accessibilityLabel("自动同步")
            }
            Spacer().frame(height: 12)
            GhostButton(
                text: "解除绑定（不影响本机进度）",
                height: 40, corner: 10, fontSize: 11.5,
                action: { model.unbindBaidu() }
            )
        }
    }

    private func fmtDateTime(_ ms: Int) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: DateUtil.date(ms: ms))
    }
}

// MARK: - 小部件

private struct SyncCard<Content: View>: View {
    @Environment(\.lvColors) private var c
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 18, fill: c.card, border: c.line)
    }
}

private struct StatCol: View {
    @Environment(\.lvColors) private var c
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 3) {
            Text(value)
                .font(LvFont.serif(18, .bold))
                .foregroundColor(c.inkStrong)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(LvFont.sans(10))
                .foregroundColor(c.muted)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct RuleLine: View {
    @Environment(\.lvColors) private var c
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(title)
                .font(LvFont.sans(10.5, .bold))
                .foregroundColor(c.inkStrong)
                .fixedSize()
            Text(text)
                .font(LvFont.sans(10.5))
                .foregroundColor(c.muted)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 3)
    }
}
