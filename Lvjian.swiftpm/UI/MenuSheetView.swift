import SwiftUI

/// 统一入口「更多功能」底部面板：首页只做背诵，其他功能全部从这里进。
struct MenuSheetView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c

    var body: some View {
        if let derived = model.derived {
            content(derived)
                .presentationDetents([.height(430)])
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
        let sync = model.syncUi
        let dayText: String = derived.freeMode ? "自由" : (derived.planDay == nil ? "未开始" : "D\(derived.effectiveDay)")
        let syncText: String = sync.authorized ? "已连接" : "未连接"

        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(c.dragHandle)
                .frame(width: 38, height: 4)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .padding(.bottom, 12)

            HStack(alignment: .center, spacing: 10) {
                Text("更多功能")
                    .font(LvFont.serif(19, .bold))
                    .foregroundColor(c.sheetTitleInk)
                Spacer(minLength: 0)
                IconSquareButton(symbol: "xmark", desc: "关闭菜单", action: { model.closeMenu() }, size: 34)
            }
            .padding(.horizontal, 20)

            Spacer().frame(height: 14)

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10),
                ],
                spacing: 10
            ) {
                MenuTile(symbol: "calendar", tint: c.red, title: "今日计划", sub: dayText) { model.go(.today) }
                MenuTile(symbol: "square.stack.3d.up.fill", tint: c.primary, title: "知识框架", sub: "\(derived.frameworkChapterCount) 专题") { model.go(.framework) }
                MenuTile(
                    symbol: "flag.fill", tint: c.gold, title: "错点本",
                    sub: derived.mistakes.isEmpty ? "已清空" : "\(derived.mistakes.count) 条"
                ) { model.go(.mistakes) }
                MenuTile(symbol: "chart.bar.fill", tint: c.green, title: "学习统计", sub: "掌握 \(derived.totals.overallPct)%") { model.go(.stats) }
                MenuTile(symbol: "icloud.and.arrow.up", tint: c.primary, title: "百度同步", sub: syncText) { model.go(.sync) }
                MenuTile(symbol: "gearshape.fill", tint: c.ink, title: "设置", sub: "偏好") { model.go(.settings) }
            }
            .padding(.horizontal, 20)

            Spacer(minLength: 0)
        }
        .padding(.bottom, 22)
    }
}

private struct MenuTile: View {
    @Environment(\.lvColors) private var c
    let symbol: String
    let tint: Color
    let title: String
    let sub: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(tint)
                    .frame(width: 42, height: 42)
                    .background(tint.opacity(0.13))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                Spacer().frame(height: 10)
                Text(title)
                    .font(LvFont.sans(12.5, .bold))
                    .foregroundColor(c.sheetTitleInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer().frame(height: 2)
                Text(sub)
                    .font(LvFont.sans(9.5))
                    .foregroundColor(c.sheetDescInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(c.sheetItemBg)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(c.sheetItemBorder, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) \(sub)")
    }
}
