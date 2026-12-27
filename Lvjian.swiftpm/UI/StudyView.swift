import SwiftUI

struct StudyView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    var body: some View {
        let s = model.session
        VStack(spacing: 0) {
            topBar(s)
            if s == nil || s!.deck.isEmpty {
                Spacer()
                Text("暂时没有可背的卡片")
                    .font(LvFont.sans(13))
                    .foregroundColor(c.muted)
                Spacer()
            } else if s!.done {
                DoneContent(
                    session: s!,
                    onRestart: { model.restartDeck() },
                    onGoToday: { model.go(.today) }
                )
            } else if let card = s!.current {
                cardArea(sample: s!, card: card)
                    .padding(.top, 8)
                    .padding(.bottom, 14)
                bottomActions(s!)
                    .padding(.bottom, 10)
            }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(c.bg.ignoresSafeArea())
    }

    // MARK: 顶部：返回 / 进度条 / 计数

    @ViewBuilder
    private func topBar(_ s: StudySession?) -> some View {
        HStack(spacing: 11) {
            IconSquareButton(symbol: "chevron.left", desc: "回到首页", action: { model.goHome() }, size: 38)
            let size = s?.deck.count ?? 0
            let done = s?.done ?? false
            let fraction: CGFloat = {
                if size == 0 { return 0 }
                if done { return 1 }
                guard let s = s else { return 0 }
                let raw = (CGFloat(s.idx) + (s.revealed ? 0.35 : 0)) / CGFloat(size)
                return min(max(raw, 0.04), 1)
            }()
            LvProgressBar(fraction: fraction, height: 4, track: c.track, start: c.primary, end: c.primary)
            let cur = done ? size : (s?.idx ?? 0) + 1
            HStack(spacing: 0) {
                Text("\(cur)")
                    .font(LvFont.sans(12, .bold))
                    .foregroundColor(c.primary)
                Text(" / \(size)")
                    .font(LvFont.sans(11))
                    .foregroundColor(c.muted)
            }
            .lineLimit(1)
            .fixedSize()
            .accessibilityLabel("第 \(cur) 张，共 \(size) 张")
        }
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    // MARK: 卡片区（切卡淡入）

    @ViewBuilder
    private func cardArea(sample: StudySession, card: Card) -> some View {
        let key = sample.idx * 2 + (sample.revealed ? 1 : 0)
        ZStack {
            FlashCard(
                card: card,
                index: sample.idx + 1,
                size: sample.deck.count,
                revealed: sample.revealed,
                onReveal: { model.revealCard() }
            )
            .id(key)
            .transition(.opacity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(model.reduceMotion ? nil : .easeInOut(duration: 0.17), value: key)
    }

    // MARK: 底部：看释义 / 四档自评

    @ViewBuilder
    private func bottomActions(_ s: StudySession) -> some View {
        if !s.revealed {
            Button(action: { model.revealCard() }) {
                HStack(spacing: 8) {
                    Image(systemName: "eye.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text("看释义")
                        .font(LvFont.sans(13.5, .bold))
                        .kerning(1.4)
                }
                .foregroundColor(c.onPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(
                    LinearGradient(colors: [c.primaryGradStart, c.primaryGradEnd], startPoint: .leading, endPoint: .trailing)
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("看释义")
        } else {
            HStack(spacing: 8) {
                ForEach(Grade.allCases, id: \.self) { grade in
                    RateKey(grade: grade, action: { model.rate(grade) })
                }
            }
        }
    }
}

// MARK: - 背诵卡

private struct FlashCard: View {
    @Environment(\.lvColors) private var c
    let card: Card
    let index: Int
    let size: Int
    let revealed: Bool
    let onReveal: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            // 顶行：科目色点 + 考点标签；右上角序号
            HStack(spacing: 8) {
                Circle()
                    .fill(subjectColor(card.subjectCode, c))
                    .frame(width: 8, height: 8)
                Text(card.pointTag)
                    .font(LvFont.sans(10.5))
                    .kerning(0.2)
                    .foregroundColor(c.flashTagInk)
                    .lineLimit(1)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(c.flashTagBg)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                Spacer(minLength: 8)
                Text("\(index) / \(size)")
                    .font(LvFont.sans(10.5))
                    .foregroundColor(c.flashNo)
                    .lineLimit(1)
            }

            if !revealed {
                // 正面：只给提示词
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Text(card.front)
                        .font(LvFont.serif(cueSize(card.front.count), .bold))
                        .foregroundColor(c.flashCue)
                        .kerning(0.6)
                        .lineSpacing(cueSize(card.front.count) * 0.5)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                HStack(spacing: 5) {
                    Image(systemName: "hand.tap.fill")
                        .font(.system(size: 11))
                    Text("轻点看释义")
                        .font(LvFont.sans(11))
                        .kerning(0.6)
                }
                .foregroundColor(c.flashHint)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 4)
            } else {
                // 反面：提示词 + 分隔线 + 释义（关键词强调）
                VStack(alignment: .leading, spacing: 0) {
                    Text(card.front)
                        .font(LvFont.serif(card.front.count > 24 ? 15 : 17, .bold))
                        .foregroundColor(c.flashCue)
                        .kerning(0.3)
                        .lineSpacing(9)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer().frame(height: 12)
                    Rectangle()
                        .fill(LinearGradient(colors: [c.flashAccent, c.flashDividerEnd], startPoint: .leading, endPoint: .trailing))
                        .frame(height: 1)
                    Spacer().frame(height: 14)
                    ScrollView(showsIndicators: false) {
                        Text(LvText.highlightKeywords(
                            text: card.back,
                            keywords: card.keywords,
                            base: c.flashAnswer,
                            accent: c.flashAccent,
                            prefixBar: card.kind == "thesis"
                        ))
                        .font(LvFont.sans(14.5))
                        .lineSpacing(13.5)
                        .kerning(0.2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(colors: [c.flashTop, c.flashBottom], startPoint: .top, endPoint: .bottom)
        )
        .clipShape(shape)
        .overlay(shape.strokeBorder(c.flashBorder, lineWidth: 1))
        .shadow(color: (!c.isNight && !revealed) ? Color.black.opacity(0.10) : Color.clear, radius: 18, x: 0, y: 8)
        .contentShape(shape)
        .onTapGesture { if !revealed { onReveal() } }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(revealed ? "卡片背面，\(card.front)，\(card.back)" : "卡片正面，\(card.front)，轻点翻转看释义")
        .accessibilityAddTraits(revealed ? AccessibilityTraits() : .isButton)
    }

    private func cueSize(_ count: Int) -> CGFloat {
        if count <= 10 { return 30 }
        if count <= 18 { return 25 }
        if count <= 30 { return 21 }
        return 18
    }
}

// MARK: - 四档评分键

private struct RateKey: View {
    @Environment(\.lvColors) private var c
    let grade: Grade
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: grade.iconName)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(gradeColor(grade, c))
                    .frame(width: 28, height: 28)
                    .background(gradeColor(grade, c).opacity(0.14))
                    .clipShape(Circle())
                Text(grade.label)
                    .font(LvFont.sans(10.5, .medium))
                    .foregroundColor(c.rateLabel)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .background(c.rateBg)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(c.rateBorder, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(grade.iconAccessibility + "：" + grade.rateHint)
    }
}

// MARK: - 完成页

private struct DoneContent: View {
    @Environment(\.lvColors) private var c
    let session: StudySession
    let onRestart: () -> Void
    let onGoToday: () -> Void

    var body: some View {
        let counts = countsByGrade(session.results)
        let pct = session.sessionPct
        let fuzzy = counts[.fuzzy] ?? 0
        let forgot = counts[.forgot] ?? 0
        let wrong = fuzzy + forgot
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                Spacer().frame(height: 10)
                VStack(spacing: 0) {
                    RingProgress(
                        percent: pct, size: 132, strokeWidth: 8,
                        accent: c.primary, track: c.ringTrack, centerBg: c.card
                    ) {
                        VStack(spacing: 0) {
                            HStack(alignment: .bottom, spacing: 1) {
                                Text("\(pct)")
                                    .font(LvFont.serif(32, .bold))
                                    .foregroundColor(c.ringNumber)
                                Text("%")
                                    .font(LvFont.sans(14, .bold))
                                    .foregroundColor(c.ringNumber)
                                    .padding(.bottom, 4)
                            }
                            Text("本轮掌握度")
                                .font(LvFont.sans(9.5))
                                .foregroundColor(c.muted)
                        }
                    }
                    Spacer().frame(height: 12)
                    Text("\(session.deck.count) 张 · 约 \(session.estimatedMinutes) 分钟")
                        .font(LvFont.sans(10.5))
                        .kerning(0.2)
                        .foregroundColor(c.muted)
                        .multilineTextAlignment(.center)
                    Spacer().frame(height: 14)
                    HStack(spacing: 8) {
                        DoneStat(grade: .precise, count: counts[.precise] ?? 0)
                        DoneStat(grade: .know, count: counts[.know] ?? 0)
                        DoneStat(grade: .fuzzy, count: fuzzy)
                        DoneStat(grade: .forgot, count: forgot)
                    }
                    Spacer().frame(height: 14)
                    Text(
                        wrong > 0
                            ? "△ \(fuzzy) · ★ \(forgot) 已进错点本，下一轮优先重背"
                            : "全部 ✓ 以上，去知识框架挑下一个专题"
                    )
                    .font(LvFont.sans(11))
                    .foregroundColor(c.muted)
                    .lineSpacing(4)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer().frame(height: 16)
                    HStack(spacing: 10) {
                        LvButton(text: "再抽一遍", height: 46, corner: 12, fontSize: 12.5, action: onRestart)
                        GhostButton(text: "回到今日", height: 46, corner: 12, fontSize: 12.5, action: onGoToday)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 20)
                .frame(maxWidth: .infinity)
                .lvCard(c, radius: 26, fill: c.card, border: c.line)
                Spacer().frame(height: 14)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func countsByGrade(_ results: [StudyResult]) -> [Grade: Int] {
        var map: [Grade: Int] = [:]
        for g in Grade.allCases { map[g] = results.filter { $0.grade == g }.count }
        return map
    }
}

private struct DoneStat: View {
    @Environment(\.lvColors) private var c
    let grade: Grade
    let count: Int

    var body: some View {
        VStack(spacing: 0) {
            Text(grade.symbol)
                .font(LvFont.sans(15, .bold))
                .foregroundColor(gradeColor(grade, c))
            Spacer().frame(height: 2)
            Text(grade.label)
                .font(LvFont.sans(9.5))
                .foregroundColor(c.muted)
            Spacer().frame(height: 1)
            Text("\(count)")
                .font(LvFont.sans(14, .bold))
                .foregroundColor(c.inkStrong)
        }
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity)
        .background(c.cardAlt)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private extension Grade {
    /// 评分键图标（用图形代替 ★ / △ / ✓ / ◎ 文字符号）
    var iconName: String {
        switch self {
        case .forgot: return "xmark"
        case .fuzzy: return "questionmark"
        case .know: return "checkmark"
        case .precise: return "sparkles"
        }
    }

    /// 无障碍读法（★ / △ / ✓ / ◎ 的符号对读屏不友好）
    var iconAccessibility: String {
        switch self {
        case .forgot: return "忘了"
        case .fuzzy: return "模糊"
        case .know: return "会了"
        case .precise: return "精准"
        }
    }
}
