import SwiftUI

/// 「更多功能」底部菜单（对应安卓版 MenuSheet）。
struct MenuSheetView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c

    var body: some View {
        if let derived = model.derived {
            content(derived)
                .presentationDetents([.height(540)])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
                .presentationBackground(c.sheetContainer)
        } else {
            Color.clear
                .presentationDetents([.height(200)])
                .presentationBackground(c.sheetContainer)
        }
    }

    @ViewBuilder
    private func content(_ derived: Derived) -> some View {
        let forgot = derived.mistakes.filter { $0.grade == .forgot }.count
        let fuzzy = derived.mistakes.count - forgot
        let mistakesDesc = derived.mistakes.isEmpty
            ? "已清空，暂时没有错点"
            : "\(derived.mistakes.count) 条待重背 · ★ \(forgot) / △ \(fuzzy)"
        let todayTitle: String = {
            if derived.freeMode { return "自由复习" }
            if derived.planDay == nil { return "28 天计划未开始" }
            return derived.planDay?.title ?? ""
        }()
        let sync = model.syncUi
        let syncName = sync.userName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "百度账号" : sync.userName.trimmingCharacters(in: .whitespacesAndNewlines)
        let syncDesc: String = {
            if sync.authorized && sync.lastSyncMs > 0 {
                return "已连接 \(syncName) · 上次同步 \(Fmt.monthDayTime(sync.lastSyncMs))"
            }
            if sync.authorized { return "已连接 \(syncName) · 尚未同步" }
            return "未连接 · 用百度网盘备份并在多设备间合并进度"
        }()

        VStack(alignment: .leading, spacing: 0) {
            // 抓手
            Capsule()
                .fill(c.dragHandle)
                .frame(width: 38, height: 4)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .padding(.bottom, 4)

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("更多功能")
                            .font(LvFont.serif(19, .bold))
                            .foregroundColor(c.sheetTitleInk)
                        Text("首页只做背诵，其他都收在这里")
                            .font(LvFont.sans(11))
                            .foregroundColor(c.sheetDescInk)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    IconSquareButton(symbol: "xmark", desc: "关闭菜单", action: { model.closeMenu() }, size: 36)
                }
                Spacer().frame(height: 14)

                VStack(spacing: 9) {
                    MenuItemRow(
                        symbol: "house.fill", tint: c.red,
                        title: "今日计划",
                        desc: "D\(derived.effectiveDay) · \(todayTitle) · 今日 \(Fmt.dur(derived.todayMs))",
                        action: { model.go(.today) }
                    )
                    MenuItemRow(
                        symbol: "square.stack.3d.up.fill", tint: c.primary,
                        title: "知识框架",
                        desc: "\(derived.framework.count) 科 · \(derived.frameworkChapterCount) 个专题 · \(derived.frameworkPointCount) 个考点",
                        action: { model.go(.framework) }
                    )
                    MenuItemRow(
                        symbol: "flag.fill", tint: c.gold,
                        title: "错点本",
                        desc: mistakesDesc,
                        action: { model.go(.mistakes) }
                    )
                    MenuItemRow(
                        symbol: "chart.bar.fill", tint: c.green,
                        title: "学习统计",
                        desc: "全库掌握度 \(derived.totals.overallPct)% · 累计 \(Fmt.durShort(derived.totalMs))",
                        action: { model.go(.stats) }
                    )
                    MenuItemRow(
                        symbol: "icloud.and.arrow.up", tint: c.primary,
                        title: "百度网盘同步",
                        desc: syncDesc,
                        action: { model.go(.sync) }
                    )
                }
                Spacer().frame(height: 14)
                Text("点任意一项进入；子页左上角点「首页」随时回到主界面。")
                    .font(LvFont.sans(9.5))
                    .foregroundColor(c.sheetNoteInk)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 26)
        }
    }
}

private struct MenuItemRow: View {
    @Environment(\.lvColors) private var c
    let symbol: String
    let tint: Color
    let title: String
    let desc: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(tint)
                    .frame(width: 38, height: 38)
                    .background(c.sheetIconBg)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(LvFont.sans(13.5, .bold))
                        .foregroundColor(c.sheetTitleInk)
                    Text(desc)
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.sheetDescInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(c.muted)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(c.sheetItemBg)
            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(c.sheetItemBorder, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
