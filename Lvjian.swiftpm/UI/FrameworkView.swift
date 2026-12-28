import SwiftUI

struct FrameworkView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    @State private var courseCode: String = "MF"
    @State private var query: String = ""
    @State private var openMap: [String: Bool] = [:]

    var body: some View {
        let subjects = derived.framework
        let subject = subjects.first(where: { $0.code == courseCode }) ?? subjects.first
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let chapters: [ChapterView] = (subject?.chapters ?? []).filter { ch in
            q.isEmpty || ch.title.localizedCaseInsensitiveContains(q) ||
                ch.points.contains(where: { $0.title.localizedCaseInsensitiveContains(q) })
        }

        VStack(spacing: 0) {
            header(subjects: subjects, subject: subject)
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 9) {
                    if chapters.isEmpty {
                        Text("没有找到「\(q)」相关的专题或考点。")
                            .font(LvFont.sans(12))
                            .foregroundColor(c.muted)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 44)
                    } else {
                        ForEach(chapters) { ch in
                            let storeKey = "\(subject?.code ?? "")|\(ch.no)"
                            let searchAuto = !q.isEmpty && (chapters.count <= 4 || ch.title.localizedCaseInsensitiveContains(q))
                            let defaultOpen = q.isEmpty && ch.no == "01"
                            let isOpen = searchAuto || (openMap[storeKey] ?? defaultOpen)
                            ChapterCard(chapter: ch, open: isOpen) {
                                if !searchAuto {
                                    openMap[storeKey] = !(openMap[storeKey] ?? defaultOpen)
                                }
                            }
                        }
                    }
                    Text("灰色 = 未学 · 点开专题可看每个考点的掌握状态")
                        .font(LvFont.sans(10.5))
                        .foregroundColor(c.muted)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)
                }
                .padding(.bottom, 20)
            }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(c.bg.ignoresSafeArea())
    }

    // MARK: 头部：子导航 / 标题 / 科目分段 / 搜索 / 图例

    @ViewBuilder
    private func header(subjects: [SubjectFrameworkView], subject: SubjectFrameworkView?) -> some View {
        if model.zeroUi {
            ZenHead(title: "知识框架", sub: "先记骨架，再填细节 · 遮住小字按专题复述", onBack: { model.goHome() }, onMenu: { model.openMenu() })
        } else {
            SubNav(onHome: { model.goHome() }, onMenu: { model.openMenu() })
        }

        PageHead(
            title: "知识框架",
            subtitle: "先记骨架，再填细节 · 遮住小字按专题复述",
            chip: subject.map { "\($0.chapters.count) 专题 · \($0.pointCount) 考点" } ?? ""
        )

        // 科目分段控件
        HStack(spacing: 2) {
            ForEach(subjects) { sub in
                let selected = sub.code == subject?.code
                Button {
                    courseCode = sub.code
                    query = ""
                } label: {
                    Text(sub.shortName)
                        .font(LvFont.sans(12, selected ? .bold : .regular))
                        .foregroundColor(selected ? c.segOnInk : c.segInk)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(selected ? c.segOnBg : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : AccessibilityTraits())
            }
        }
        .padding(3)
        .background(c.segBg)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))

        Spacer().frame(height: 12)

        // 搜索框
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(c.muted)
            TextField("", text: $query, prompt: Text("搜专题 / 考点，如「人身关系」").foregroundColor(c.searchPlaceholder))
                .font(LvFont.sans(12.5))
                .foregroundColor(c.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .submitLabel(.search)
                .padding(.vertical, 10)
                .accessibilityLabel("搜索专题或考点")
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(c.muted)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清空搜索")
            }
        }
        .padding(.horizontal, 12)
        .background(c.searchBg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(c.searchBorder, lineWidth: 1))

        Spacer().frame(height: 10)

        // 状态图例
        HStack(spacing: 12) {
            LegendItem(color: c.lvPrecise, label: "精准 ◎")
            LegendItem(color: c.lvKnow, label: "已掌握")
            LegendItem(color: c.lvFuzzy, label: "半熟 △")
            LegendItem(color: c.lvNew, label: "未学")
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 8)
    }
}

// MARK: - 图例

private struct LegendItem: View {
    @Environment(\.lvColors) private var c
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Dot(color: color, size: 6)
            Text(label)
                .font(LvFont.sans(10))
                .foregroundColor(c.muted)
                .lineLimit(1)
        }
    }
}

// MARK: - 专题（章节）卡片

private struct ChapterCard: View {
    @Environment(\.lvColors) private var c
    let chapter: ChapterView
    let open: Bool
    let onToggle: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        VStack(spacing: 0) {
            Button(action: onToggle) {
                HStack(spacing: 0) {
                    Text(chapter.no)
                        .font(LvFont.sans(10.5, .bold))
                        .kerning(0.4)
                        .foregroundColor(c.chNum)
                        .frame(width: 23, alignment: .leading)
                    Text(chapter.title)
                        .font(LvFont.sans(13.5, .bold))
                        .foregroundColor(c.chTitle)
                        .lineSpacing(4)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if !chapter.points.isEmpty {
                        let dots = Array(chapter.points.prefix(5))
                        HStack(spacing: 3) {
                            ForEach(0..<dots.count, id: \.self) { i in
                                Circle()
                                    .fill(masteryColor(dots[i].state, c))
                                    .frame(width: 6, height: 6)
                            }
                        }
                        Spacer().frame(width: 7)
                        Text("\(chapter.masteredCount)/\(chapter.points.count)")
                            .font(LvFont.sans(10.5))
                            .foregroundColor(c.muted)
                            .lineLimit(1)
                    } else {
                        Text("直接背")
                            .font(LvFont.sans(10.5))
                            .foregroundColor(c.muted)
                            .lineLimit(1)
                    }
                    Spacer().frame(width: 6)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(c.chevron)
                        .rotationEffect(.degrees(open ? 90 : 0))
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("专题 \(chapter.no) \(chapter.title)")
            .accessibilityValue(accessibilityValue)
            .accessibilityHint(open ? "收起考点" : "展开考点")

            if open {
                VStack(alignment: .leading, spacing: 0) {
                    if chapter.points.isEmpty {
                        Text("本章未细分考点，直接进入要点背诵。")
                            .font(LvFont.sans(11.5))
                            .foregroundColor(c.muted)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        ForEach(chapter.points.indices, id: \.self) { index in
                            let p = chapter.points[index]
                            if index > 0 {
                                Rectangle()
                                    .fill(c.kdRowLine)
                                    .frame(height: 1)
                            }
                            HStack(spacing: 0) {
                                Dot(color: masteryColor(p.state, c), size: 7)
                                Spacer().frame(width: 8)
                                Text(p.no)
                                    .font(LvFont.sans(10.5, .bold))
                                    .foregroundColor(c.kdNum)
                                    .frame(width: 32, alignment: .leading)
                                Text(p.title)
                                    .font(LvFont.sans(12.5))
                                    .foregroundColor(c.kdName)
                                    .lineSpacing(4)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Spacer().frame(width: 8)
                                Text(p.state.label)
                                    .font(LvFont.sans(10.5))
                                    .foregroundColor(masteryColor(p.state, c))
                                    .lineLimit(1)
                            }
                            .padding(.vertical, 8)
                        }
                    }
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(c.cardAlt)
            }
        }
        .background(c.card)
        .clipShape(shape)
        .overlay(shape.strokeBorder(open ? c.chapterOpenBorder : c.line, lineWidth: 1))
    }

    private var accessibilityValue: String {
        if chapter.points.isEmpty { return "直接背" }
        return "\(chapter.points.count) 个考点，已掌握 \(chapter.masteredCount)"
    }
}
