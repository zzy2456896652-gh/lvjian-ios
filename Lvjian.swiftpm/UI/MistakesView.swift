import SwiftUI

struct MistakesView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    @State private var filter: String = "all"
    @State private var expanded: [String: Bool] = [:]

    var body: some View {
        let list = derived.mistakes
        let forgotCount = list.filter { $0.grade == .forgot }.count
        let fuzzyCount = list.filter { $0.grade == .fuzzy }.count
        let shown = list.filter { item in
            filter == "all" || (filter == "forgot" && item.grade == .forgot) || (filter == "fuzzy" && item.grade == .fuzzy)
        }

        VStack(spacing: 0) {
            VStack(spacing: 0) {
                if model.zeroUi {
                    ZenHead(title: "错点本", sub: "★ 忘了、△ 模糊的条目会自动进来 · \(list.count) 条待清", onBack: { model.goHome() }, onMenu: { model.openMenu() })
                } else {
                    SubNav(onHome: { model.goHome() }, onMenu: { model.openMenu() })
                }
                PageHead(title: "错点本", subtitle: "★ 忘了、△ 模糊的条目会自动进来", chip: "\(list.count) 条待清")
                HStack(spacing: 8) {
                    FilterChip(label: "全部", count: list.count, selected: filter == "all") { filter = "all" }
                    FilterChip(label: "★ 忘了", count: forgotCount, selected: filter == "forgot") { filter = "forgot" }
                    FilterChip(label: "△ 模糊", count: fuzzyCount, selected: filter == "fuzzy") { filter = "fuzzy" }
                    Spacer(minLength: 0)
                }
                .padding(.bottom, 10)
            }

            if list.isEmpty {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        VStack(spacing: 0) {
                            Text("✓")
                                .font(LvFont.sans(27, .bold))
                                .foregroundColor(c.emptyRingInk)
                                .frame(width: 64, height: 64)
                                .background(c.emptyRingBg)
                                .clipShape(Circle())
                            Spacer().frame(height: 14)
                            Text("错点清空了")
                                .font(LvFont.serif(18, .bold))
                                .foregroundColor(c.emptyTitle)
                            Spacer().frame(height: 8)
                            Text("去知识框架里挑下一章，或者回到「背诵」继续今天的通背。")
                                .font(LvFont.sans(11.5))
                                .foregroundColor(c.emptyText)
                                .lineSpacing(5)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer().frame(height: 14)
                            LvButton(
                                text: "去知识框架", height: 40, corner: 10, fontSize: 12,
                                action: { model.go(.framework) }
                            )
                            .padding(.horizontal, 20)
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 26)
                        .padding(.bottom, 22)
                        .frame(maxWidth: .infinity)
                        .lvCard(c, radius: 22, fill: c.card, border: c.line)
                    }
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if shown.isEmpty {
                ScrollView(showsIndicators: false) {
                    Text("这个分类下没有待重背的条目。")
                        .font(LvFont.sans(12))
                        .foregroundColor(c.muted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                        .padding(.horizontal, 36)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 10) {
                        ForEach(shown) { item in
                            let open = expanded[item.card.id] ?? false
                            MistakeCard(
                                item: item,
                                expanded: open,
                                onToggle: { expanded[item.card.id] = !open },
                                onKnow: { model.markKnown(item.card.id) }
                            )
                        }
                        // 用法提示
                        HStack(alignment: .top, spacing: 8) {
                            Text("怎么用")
                                .font(LvFont.sans(10.5, .bold))
                                .foregroundColor(c.tipAccent)
                                .fixedSize()
                            Text("先合书背出答案，再看答案；说不全就别急着移出，留到下一轮。")
                                .font(LvFont.sans(10.5))
                                .foregroundColor(c.tipInk)
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(c.tipBg)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(c.tipBorder, lineWidth: 1))
                        .padding(.top, 4)
                    }
                    .padding(.bottom, 20)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(c.bg.ignoresSafeArea())
    }
}

// MARK: - 过滤胶囊

private struct FilterChip: View {
    @Environment(\.lvColors) private var c
    let label: String
    let count: Int
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(label)
                    .font(LvFont.sans(11, selected ? .bold : .regular))
                    .foregroundColor(selected ? c.chipOnInk : c.chipInk)
                Text("\(count)")
                    .font(LvFont.sans(9.5, .bold))
                    .foregroundColor(selected ? c.chipOnCountInk : c.chipCountInk)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(selected ? c.chipOnCountBg : c.chipCountBg)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(selected ? c.chipOnBg : c.chipBg)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(selected ? c.chipOnBorder : c.chipBorder, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label)，\(count) 条")
        .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
    }
}

// MARK: - 错点卡

private struct MistakeCard: View {
    @Environment(\.lvColors) private var c
    let item: MistakeItem
    let expanded: Bool
    let onToggle: () -> Void
    let onKnow: () -> Void

    var body: some View {
        let isForgot = item.grade == .forgot
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(isForgot ? "★ 忘了" : "△ 模糊")
                    .font(LvFont.sans(10, .bold))
                    .foregroundColor(isForgot ? c.flagRedInk : c.flagGoldInk)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(isForgot ? c.flagRedBg : c.flagGoldBg)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                Text("\(Subjects.of(item.card.subjectCode).shortName) · \(item.card.pointTag)")
                    .font(LvFont.sans(10.5))
                    .foregroundColor(c.mSource)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            Spacer().frame(height: 9)
            Text(item.card.front)
                .font(LvFont.serif(17, .bold))
                .foregroundColor(c.mCue)
                .lineSpacing(7)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer().frame(height: 8)
            Text(item.card.back)
                .font(LvFont.sans(12.5))
                .foregroundColor(expanded ? c.mAnswer : c.mAnswerPreview)
                .lineSpacing(7.5)
                .lineLimit(expanded ? nil : 2)
                .fixedSize(horizontal: false, vertical: !expanded)
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer().frame(height: 12)
            HStack(spacing: 8) {
                Button(action: onToggle) {
                    Text(expanded ? "收起答案" : "看答案")
                        .font(LvFont.sans(11, .bold))
                        .foregroundColor(c.mToggleInk)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(c.mToggleBorder, lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button(action: onKnow) {
                    Text("合书说对了 · 移出错点")
                        .font(LvFont.sans(11, .bold))
                        .foregroundColor(c.mKnowInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(c.mKnowBg)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 14)
        .padding(.top, 13)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lvCard(c, radius: 18, fill: c.card, border: c.line)
    }
}
