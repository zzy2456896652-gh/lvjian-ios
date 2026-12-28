import AVFoundation
import SwiftUI
import UIKit

// MARK: - 零界面（Zero UI）背诵层
//
// 移植自安卓 v1.3.1 的 ZeroUi.kt：
// 1. 打开即背：冷启动直接进入当前计划步骤的第一张卡，没有首页、没有开始按钮。
// 2. 屏幕只剩内容：无卡片框、无进度条、无评分按钮、无导航；只有题目 / 释义、极淡的顶部语境与底部发丝进度。
// 3. 手势即指令：轻点翻面；翻面后轻点 = 会了；按住左右滑动出现四档「微光标尺」，松手确认；长按唤出「光幕」菜单。
// 4. 触觉与声音替代视觉控件：翻面 / 切档 / 确认都有震动反馈；「耳语朗读」开启后自动读题与释义，可熄屏听背。
// 5. 克制的视觉：宣纸 / 墨夜底 + 科目色光晕 + 右下角科目巨字水印；评分时背景随档位变色。

private func ambientSubjectShort(_ code: String?) -> String {
    switch code {
    case "MF": return "民法"
    case "FL": return "法理学"
    case "XZ": return "行政法"
    default: return "全科"
    }
}

private func ambientSubjectChar(_ code: String?) -> String {
    switch code {
    case "MF": return "民"
    case "FL": return "理"
    case "XZ": return "行"
    default: return "律"
    }
}

private func ambientSubjectTint(_ code: String?, _ c: LvColors) -> Color {
    switch code {
    case "MF": return c.subjectMf
    case "FL": return c.subjectFl
    case "XZ": return c.subjectXz
    default: return c.primary
    }
}

private func ambientGradeColor(_ grade: Grade, _ c: LvColors) -> Color {
    switch grade {
    case .forgot: return c.lvForgot
    case .fuzzy: return c.lvFuzzy
    case .know: return c.lvKnow
    case .precise: return c.lvPrecise
    }
}

/// 翻面后 0.8s 内的轻点不评分：防止「连点翻面」误触成「会了」。
private let ambientRateGraceMs = 800

/// 滑动位移 → 档位；中间死区返回 nil（不算档位，松手即取消，防误触）。
private func ambientGradeForDx(_ dx: CGFloat, _ width: CGFloat) -> Grade? {
    let w = max(width, 1)
    if dx <= -0.30 * w { return .forgot }
    if dx <= -0.12 * w { return .fuzzy }
    if dx >= 0.16 * w { return .precise }
    return nil
}

private func whisperClean(_ raw: String) -> String {
    let joined = raw
        .replacingOccurrences(of: "\r", with: " ")
        .replacingOccurrences(of: "\n", with: "，")
        .replacingOccurrences(of: "\t", with: "，")
    var out = joined.replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    if out.count > 1200 { out = String(out.prefix(1200)) }
    return out
}

private enum Haptics {
    static func medium() { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    static func select() { UISelectionFeedbackGenerator().selectionChanged() }
}

/// 「耳语朗读」：系统自带中文语音，不额外联网。
final class WhisperTTS {
    private let synth = AVSpeechSynthesizer()

    func speak(_ raw: String) {
        let text = whisperClean(raw)
        guard !text.isEmpty else { return }
        synth.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        synth.speak(u)
    }

    func stop() {
        synth.stopSpeaking(at: .immediate)
    }
}

// MARK: 氛围呼吸点

private struct AmbientPulse: View {
    let color: Color
    var size: CGFloat = 6
    var reduceMotion: Bool = false

    @State private var on = true

    var body: some View {
        Circle()
            .fill(color.opacity(reduceMotion ? 0.45 : (on ? 0.72 : 0.16)))
            .frame(width: size, height: size)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.65).repeatForever(autoreverses: true)) {
                    on = false
                }
            }
    }
}

// MARK: - 零界面背卡

struct AmbientStudyScreen: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    @State private var boxWidth: CGFloat = 0
    @State private var dragDx: CGFloat = 0
    @State private var ratingActive = false
    @State private var dragGrade: Grade?
    @State private var gradeTick: Grade?
    @State private var revealedAtMs: Int = 0
    @State private var speaker = WhisperTTS()

    private var session: StudySession? { model.session }
    private var done: Bool { session?.done == true }
    private var card: Card? {
        guard let s = session, !s.done else { return nil }
        return s.idx >= 0 && s.idx < s.deck.count ? s.deck[s.idx] : nil
    }
    private var revealed: Bool { session?.revealed == true }
    private var stateKey: String {
        if done { return "done" }
        return "\(card?.id ?? "none")-\(revealed)"
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ambientBackdrop(size: geo.size)
                // 右下巨字水印
                if let card = card {
                    Text(ambientSubjectChar(card.subjectCode))
                        .font(LvFont.serif(300, .bold))
                        .foregroundColor(ambientSubjectTint(card.subjectCode, c).opacity(c.isNight ? 0.07 : 0.05))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .padding(.trailing, 4)
                        .padding(.bottom, 12)
                        .allowsHitTesting(false)
                } else {
                    Text("律")
                        .font(LvFont.serif(300, .bold))
                        .foregroundColor(c.homeWatermark.opacity(c.isNight ? 0.06 : 0.045))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .padding(.trailing, 4)
                        .padding(.bottom, 12)
                        .allowsHitTesting(false)
                }

                // 内容层（拖动时轻微跟手）
                Group {
                    if let s = session {
                        if s.done {
                            AmbientDoneView(session: s, derived: derived)
                                .transition(.opacity)
                        } else if let cd = card {
                            AmbientCardContent(
                                card: cd, revealed: revealed,
                                dayNo: derived.effectiveDay,
                                index: s.idx + 1, size: s.deck.count,
                                reduceMotion: model.reduceMotion,
                                firstOfSession: s.results.isEmpty
                            )
                            .transition(.opacity)
                        }
                    } else {
                        Text("暂时没有可背的卡片")
                            .font(LvFont.sans(13))
                            .foregroundColor(c.muted)
                    }
                }
                .id(stateKey)
                .offset(x: ratingActive ? dragDx * 0.08 : 0)

                // 拖动时浮现的四档微光标尺（平时不存在）
                if ratingActive {
                    AmbientRatingScale(active: dragGrade)
                        .transition(.opacity)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 26)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .animation(.easeInOut(duration: model.reduceMotion ? 0 : 0.22), value: stateKey)
            .animation(.easeInOut(duration: model.reduceMotion ? 0 : 0.12), value: ratingActive)
            .onAppear { boxWidth = geo.size.width }
            .onChange(of: geo.size.width) { _, w in boxWidth = w }
        }
        .background(c.bg.ignoresSafeArea())
        .contentShape(Rectangle())
        .onTapGesture { handleTap() }
        .onLongPressGesture(minimumDuration: 0.5) { handleLongPress() }
        .simultaneousGesture(dragGesture)
        .onChange(of: stateKey) { _, _ in
            dragDx = 0
            ratingActive = false
            dragGrade = nil
            gradeTick = nil
        }
        .onChange(of: revealed) { _, isRevealed in
            revealedAtMs = isRevealed ? DateUtil.nowMs() : 0
        }
        .onChange(of: stateKey) { _, _ in speakIfNeeded() }
        .onChange(of: model.ttsEnabled) { _, _ in speakIfNeeded() }
        .onAppear { speakIfNeeded() }
        .onDisappear { speaker.stop() }
    }

    // ---- 氛围底：纸/墨渐变 + 科目光晕 + 拖拽评分颜色反馈 ----

    @ViewBuilder
    private func ambientBackdrop(size: CGSize) -> some View {
        Canvas { ctx, sz in
            let rect = CGRect(origin: .zero, size: sz)
            ctx.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(colors: [c.homeGradTop, c.homeGradMid, c.homeGradBottom]),
                    startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: sz.height)
                )
            )
            let tint = card.map { ambientSubjectTint($0.subjectCode, c) } ?? c.primary
            let auraTop = CGPoint(x: sz.width * 0.86, y: sz.height * 0.08)
            let rTop = sz.width * 0.92
            ctx.fill(
                Path(ellipseIn: CGRect(x: auraTop.x - rTop, y: auraTop.y - rTop, width: rTop * 2, height: rTop * 2)),
                with: .radialGradient(
                    Gradient(colors: [tint.opacity(c.isNight ? 0.20 : 0.10), .clear]),
                    center: auraTop, startRadius: 0, endRadius: rTop
                )
            )
            let auraBottom = CGPoint(x: sz.width * 0.08, y: sz.height * 0.94)
            let rBottom = sz.width * 0.85
            ctx.fill(
                Path(ellipseIn: CGRect(x: auraBottom.x - rBottom, y: auraBottom.y - rBottom, width: rBottom * 2, height: rBottom * 2)),
                with: .radialGradient(
                    Gradient(colors: [c.primary.opacity(c.isNight ? 0.10 : 0.06), .clear]),
                    center: auraBottom, startRadius: 0, endRadius: rBottom
                )
            )
            if ratingActive, let g = dragGrade {
                let gc = ambientGradeColor(g, c)
                let y0 = sz.height * 0.56
                ctx.fill(
                    Path(CGRect(x: 0, y: y0, width: sz.width, height: sz.height - y0)),
                    with: .linearGradient(
                        Gradient(colors: [.clear, gc.opacity(0.16)]),
                        startPoint: CGPoint(x: 0, y: y0), endPoint: CGPoint(x: 0, y: sz.height)
                    )
                )
            }
        }
        .ignoresSafeArea()
    }

    // ---- 手势 ----

    private func handleTap() {
        model.onUserInteraction()
        guard let s = session, !s.deck.isEmpty else { return }
        Haptics.medium()
        if s.done {
            model.continueAfterDone()
        } else if !s.revealed {
            model.revealCard()
        } else {
            // 防误触：翻面后极短时间内（多为连点）不评分
            if DateUtil.nowMs() - revealedAtMs >= ambientRateGraceMs {
                model.rate(.know)
            }
        }
    }

    private func handleLongPress() {
        model.onUserInteraction()
        Haptics.medium()
        model.openMenu()
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { v in
                guard let s = session, !s.done, s.revealed, boxWidth > 0 else { return }
                // 竖向为主的移动（如滑动释义）不进入评分；一旦进入评分态则持续跟手
                if !ratingActive && abs(v.translation.width) < abs(v.translation.height) { return }
                if !ratingActive {
                    ratingActive = true
                    dragDx = 0
                    dragGrade = nil
                    gradeTick = nil
                }
                dragDx = v.translation.width
                let g = ambientGradeForDx(dragDx, boxWidth)
                if g != gradeTick {
                    gradeTick = g
                    Haptics.select()
                }
                dragGrade = g
            }
            .onEnded { _ in
                let g = dragGrade
                ratingActive = false
                if let g = g {
                    Haptics.medium()
                    model.rate(g)
                } else {
                    // 位移太小：视为误触，取消本次评分
                    dragDx = 0
                }
            }
    }

    // ---- 耳语朗读 ----

    private func speakIfNeeded() {
        guard model.ttsEnabled else { return }
        guard let s = session else { return }
        let text: String
        if s.done {
            text = "本轮完成 \(s.deck.count) 张，掌握度 \(s.sessionPct)%。"
        } else if let cd = card {
            text = s.revealed ? cd.back : "\(cd.pointTag)。\(cd.front)"
        } else {
            text = ""
        }
        if !text.isEmpty {
            speaker.speak(text)
        } else {
            speaker.stop()
        }
    }
}

// MARK: 背卡内容

private struct AmbientCardContent: View {
    @Environment(\.lvColors) private var c
    let card: Card
    let revealed: Bool
    let dayNo: Int
    let index: Int
    let size: Int
    let reduceMotion: Bool
    let firstOfSession: Bool

    private var subjectColor: Color { ambientSubjectTint(card.subjectCode, c) }
    private var fraction: CGFloat {
        guard size > 0 else { return 0 }
        let f = (Double(index - 1) + (revealed ? 0.35 : 0)) / Double(size)
        return CGFloat(min(max(f, 0.02), 1))
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: 18)
            // 极淡的语境一行：第几天 · 科目/考点 · 本轮第几张
            HStack(spacing: 8) {
                Circle().fill(subjectColor.opacity(0.9)).frame(width: 5, height: 5)
                Text(revealed ? "第 \(dayNo) 天 · \(card.pointTag)" : "第 \(dayNo) 天 · \(ambientSubjectShort(card.subjectCode))")
                    .font(LvFont.sans(10))
                    .kerning(1.0)
                    .foregroundColor(c.muted.opacity(0.82))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 8)
                Text("\(index) / \(size)")
                    .font(LvFont.sans(9.5))
                    .kerning(0.6)
                    .foregroundColor(c.muted.opacity(0.55))
            }
            .padding(.horizontal, 2)

            if !revealed {
                Spacer(minLength: 0)
                VStack(spacing: 20) {
                    Text(card.pointTag)
                        .font(LvFont.sans(11))
                        .kerning(0.9)
                        .foregroundColor(c.muted.opacity(0.72))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Text(card.front)
                        .font(LvFont.serif(cueSize, .bold))
                        .kerning(1.0)
                        .foregroundColor(c.flashCue)
                        .lineSpacing(cueSize * 0.46)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 4)
                }
                Spacer(minLength: 0)
                VStack(spacing: 0) {
                    if firstOfSession {
                        FirstHint(text: "轻点翻面 · 长按唤出光幕")
                        Spacer().frame(height: 16)
                    }
                    AmbientPulse(color: subjectColor.opacity(0.9), reduceMotion: reduceMotion)
                }
                .padding(.bottom, 28)
            } else {
                Spacer().frame(height: 8)
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(card.front)
                            .font(LvFont.serif(card.front.count > 24 ? 18 : 21, .bold))
                            .kerning(0.6)
                            .foregroundColor(c.flashCue)
                            .lineSpacing(10)
                        Spacer().frame(height: 14)
                        Rectangle()
                            .fill(LinearGradient(colors: [subjectColor.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing))
                            .frame(height: 1)
                        Spacer().frame(height: 20)
                        Text(LvText.highlightKeywords(
                            text: card.back,
                            keywords: card.keywords,
                            base: c.flashAnswer,
                            accent: c.flashAccent,
                            prefixBar: card.kind == "thesis"
                        ))
                        .font(LvFont.serif(16.5))
                        .kerning(0.4)
                        .foregroundColor(c.flashAnswer)
                        .lineSpacing(16.5)
                        Spacer().frame(height: 44)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                VStack(spacing: 0) {
                    if firstOfSession {
                        Text("轻点 = 会了 · 左滑 = 模糊 / 忘了 · 右滑 = 精准")
                            .font(LvFont.sans(10))
                            .kerning(0.8)
                            .foregroundColor(c.muted.opacity(0.8))
                        Spacer().frame(height: 14)
                    }
                    AmbientPulse(color: subjectColor.opacity(0.9), reduceMotion: reduceMotion)
                }
                .padding(.bottom, 20)
            }

            // 底部发丝进度：唯一常驻的“进度条”
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(c.muted.opacity(0.12))
                    Capsule().fill(subjectColor.opacity(0.55)).frame(width: max(g.size.width * fraction, 0))
                }
            }
            .frame(height: 1.2)
            .padding(.bottom, 8)
        }
        .padding(.horizontal, 26)
    }

    private var cueSize: CGFloat {
        let len = card.front.count
        if len <= 8 { return 38 }
        if len <= 14 { return 34 }
        if len <= 22 { return 30 }
        if len <= 34 { return 26 }
        return 22
    }
}

/// 首张卡的轻提示：显示数秒后自动淡出。
private struct FirstHint: View {
    @Environment(\.lvColors) private var c
    @State private var visible = true
    let text: String

    var body: some View {
        Text(text)
            .font(LvFont.sans(10.5))
            .kerning(1.2)
            .foregroundColor(c.muted.opacity(0.75))
            .opacity(visible ? 1 : 0)
            .task {
                try? await Task.sleep(nanoseconds: 5_200_000_000)
                withAnimation(.easeOut(duration: 0.9)) { visible = false }
            }
    }
}

// MARK: 微光标尺

private struct AmbientRatingScale: View {
    @Environment(\.lvColors) private var c
    let active: Grade?

    var body: some View {
        HStack(spacing: 20) {
            ForEach(Grade.allCases, id: \.self) { g in
                let selected = active != nil && g == active
                let tint = ambientGradeColor(g, c)
                VStack(spacing: 2) {
                    Text(g.symbol)
                        .font(LvFont.sans(selected ? 20 : 13, .bold))
                        .foregroundColor(selected ? tint : c.muted.opacity(0.30))
                    Text(g.label)
                        .font(LvFont.sans(selected ? 12 : 10, selected ? .bold : .regular))
                        .kerning(0.6)
                        .foregroundColor(selected ? tint : c.muted.opacity(0.38))
                }
            }
        }
    }
}

// MARK: 本轮结束

private struct AmbientDoneView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let session: StudySession
    let derived: Derived

    var body: some View {
        let counts: [Grade: Int] = {
            var m: [Grade: Int] = [:]
            for g in Grade.allCases { m[g] = session.results.filter { $0.grade == g }.count }
            return m
        }()
        let wrong = (counts[.fuzzy] ?? 0) + (counts[.forgot] ?? 0)
        let hasMore = !derived.todayPool.isEmpty

        VStack(spacing: 0) {
            Text("本 轮 结 束")
                .font(LvFont.sans(10.5, .bold))
                .kerning(4)
                .foregroundColor(c.muted)
            Spacer().frame(height: 16)
            HStack(alignment: .bottom, spacing: 3) {
                Text("\(session.sessionPct)")
                    .font(LvFont.serif(68, .bold))
                    .kerning(1)
                    .foregroundColor(c.inkStrong)
                Text("%")
                    .font(LvFont.sans(20, .bold))
                    .foregroundColor(c.muted)
                    .padding(.bottom, 10)
            }
            Text("本轮掌握度")
                .font(LvFont.sans(10.5))
                .kerning(1.2)
                .foregroundColor(c.muted)
            Spacer().frame(height: 14)
            Text("\(session.deck.count) 张 · 约 \(session.estimatedMinutes) 分钟")
                .font(LvFont.sans(12))
                .kerning(0.6)
                .foregroundColor(c.ink)
            Spacer().frame(height: 18)
            HStack(spacing: 16) {
                ForEach(Grade.allCases, id: \.self) { g in
                    HStack(spacing: 3) {
                        Text(g.symbol)
                            .font(LvFont.sans(12, .bold))
                            .foregroundColor(ambientGradeColor(g, c))
                        Text("\(counts[g] ?? 0)")
                            .font(LvFont.sans(11.5))
                            .foregroundColor(c.muted)
                    }
                }
            }
            if wrong > 0 {
                Spacer().frame(height: 10)
                Text("△ ★ 已收入错点本，下一轮优先重背")
                    .font(LvFont.sans(10.5))
                    .foregroundColor(c.muted.opacity(0.85))
            }
            Spacer().frame(height: 46)
            AmbientPulse(color: c.primary, reduceMotion: model.reduceMotion)
            Spacer().frame(height: 12)
            Text(hasMore ? "轻点继续下一组" : "轻点收卷")
                .font(LvFont.sans(11))
                .kerning(1.6)
                .foregroundColor(c.muted)
        }
        .padding(.horizontal, 28)
    }
}

// MARK: - 零界面暂歇屏（HOME）

struct AmbientRestScreen: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    private var paused: Bool {
        if let s = model.session { return !s.done }
        return false
    }
    private var canTap: Bool { paused || !derived.todayPool.isEmpty }

    var body: some View {
        let session = model.session
        let pool = derived.todayPool
        let (title, subtitle, hint): (String, String, String) = {
            if paused, let s = session {
                return ("暂 歇", "已背 \(s.idx) / \(s.deck.count) 张 · 轻点继续", "轻点继续 · 长按唤出光幕")
            }
            if !pool.isEmpty {
                let t = session?.done == true ? "本 轮 已 收" : "开 始 今 天"
                let sub = "第 \(derived.effectiveDay) 天 · \(derived.planDay?.pageTitle ?? "自由复习") · 待背 \(pool.count) 张"
                let h = session?.done == true ? "轻点再来一组 · 长按唤出光幕" : "轻点开始 · 长按唤出光幕"
                return (t, sub, h)
            }
            let t = derived.freeMode ? "自 由 复 习" : "今 日 已 毕"
            let sub: String
            if !derived.planStarted {
                sub = "28 天计划尚未开始"
            } else if derived.freeMode {
                sub = "28 天计划已全部完成"
            } else if derived.planDay?.taskKind == .mistakesOnly {
                sub = "本步错点已清空"
            } else {
                sub = "本步暂无待背卡片，可去光幕里看看统计"
            }
            return (t, sub, "长按唤出光幕")
        }()

        ZStack {
            ambientBackdrop
            Text("律")
                .font(LvFont.serif(300, .bold))
                .foregroundColor(c.homeWatermark.opacity(c.isNight ? 0.06 : 0.045))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.trailing, 4)
                .padding(.bottom, 12)
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                Text("律 笺 · 第 \(derived.effectiveDay) 天 / 28")
                    .font(LvFont.sans(10))
                    .kerning(1.6)
                    .foregroundColor(c.muted.opacity(0.72))
                    .padding(.top, 20)
                Spacer()
                Text(title)
                    .font(LvFont.serif(34, .bold))
                    .kerning(10)
                    .foregroundColor(c.inkStrong)
                    .lineSpacing(14)
                    .multilineTextAlignment(.center)
                Spacer().frame(height: 16)
                Text(subtitle)
                    .font(LvFont.sans(11.5))
                    .kerning(0.4)
                    .foregroundColor(c.muted)
                    .lineSpacing(4)
                    .multilineTextAlignment(.center)
                Spacer()
                AmbientPulse(color: c.primary, reduceMotion: model.reduceMotion)
                Spacer().frame(height: 12)
                Text(hint)
                    .font(LvFont.sans(10.5))
                    .kerning(1.4)
                    .foregroundColor(c.muted.opacity(0.8))
                Spacer().frame(height: 26)
            }
            .padding(.horizontal, 28)
        }
        .background(c.bg.ignoresSafeArea())
        .contentShape(Rectangle())
        .onTapGesture { handleTap() }
        .onLongPressGesture(minimumDuration: 0.5) {
            Haptics.medium()
            model.openMenu()
        }
    }

    private func handleTap() {
        guard canTap else { return }
        Haptics.medium()
        model.startOrResumeStudy()
    }

    @ViewBuilder
    private var ambientBackdrop: some View {
        GeometryReader { geo in
            Canvas { ctx, sz in
                ctx.fill(
                    Path(CGRect(origin: .zero, size: sz)),
                    with: .linearGradient(
                        Gradient(colors: [c.homeGradTop, c.homeGradMid, c.homeGradBottom]),
                        startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: sz.height)
                    )
                )
                let center = CGPoint(x: sz.width * 0.82, y: sz.height * 0.16)
                let r1 = sz.width * 0.95
                ctx.fill(
                    Path(ellipseIn: CGRect(x: center.x - r1, y: center.y - r1, width: r1 * 2, height: r1 * 2)),
                    with: .radialGradient(
                        Gradient(colors: [c.primary.opacity(c.isNight ? 0.16 : 0.09), .clear]),
                        center: center, startRadius: 0, endRadius: r1
                    )
                )
                let low = CGPoint(x: sz.width * 0.1, y: sz.height * 0.9)
                let r2 = sz.width * 0.8
                ctx.fill(
                    Path(ellipseIn: CGRect(x: low.x - r2, y: low.y - r2, width: r2 * 2, height: r2 * 2)),
                    with: .radialGradient(
                        Gradient(colors: [c.gold.opacity(c.isNight ? 0.08 : 0.05), .clear]),
                        center: low, startRadius: 0, endRadius: r2
                    )
                )
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
    }
}

// MARK: - 光幕（按需出现的菜单）

struct AmbientHub: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.lvColors) private var c
    let derived: Derived

    private var dayText: String {
        if derived.freeMode { return "自由复习" }
        return "第 \(derived.effectiveDay) 天 · 本步 \(derived.stepDone) / \(derived.stepTotal)"
    }

    private var syncText: String {
        if !model.syncUi.authorized { return "未连接" }
        if model.syncUi.lastSyncMs > 0 { return "已连接 · " + Fmt.monthDayTime(model.syncUi.lastSyncMs) }
        return "已连接 · 尚未同步"
    }

    private var mistakesText: String {
        derived.mistakes.isEmpty ? "已清空" : "\(derived.mistakes.count) 条待重背"
    }

    var body: some View {
        ZStack {
            c.bg.ignoresSafeArea().onTapGesture { model.closeMenu() }
            Canvas { ctx, sz in
                let center = CGPoint(x: sz.width * 0.88, y: 0)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: center.x - sz.width, y: -sz.width, width: sz.width * 2, height: sz.width * 2)),
                    with: .radialGradient(
                        Gradient(colors: [c.primary.opacity(c.isNight ? 0.14 : 0.07), .clear]),
                        center: center, startRadius: 0, endRadius: sz.width
                    )
                )
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("律笺")
                            .font(LvFont.serif(24, .bold))
                            .kerning(3)
                            .foregroundColor(c.inkStrong)
                        Text("\(Fmt.monthDay(model.today)) · 第 \(derived.effectiveDay) 天 / 28")
                            .font(LvFont.sans(10.5))
                            .kerning(0.6)
                            .foregroundColor(c.muted)
                    }
                    Spacer(minLength: 8)
                    Button(action: { model.closeMenu() }) {
                        Text("收起")
                            .font(LvFont.sans(12))
                            .kerning(1.2)
                            .foregroundColor(c.muted)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Spacer().frame(height: 22)
                AmbientHubRow(title: "今日计划", sub: dayText) { model.go(.today) }
                AmbientHubRow(title: "知识框架", sub: "\(derived.frameworkChapterCount) 专题 · \(derived.frameworkPointCount) 考点") { model.go(.framework) }
                AmbientHubRow(title: "错点本", sub: mistakesText) { model.go(.mistakes) }
                AmbientHubRow(title: "学习统计", sub: "掌握 \(derived.totals.overallPct)% · 累计 \(Fmt.durShort(derived.totalMs))") { model.go(.stats) }
                AmbientHubRow(title: "百度网盘同步", sub: syncText) { model.go(.sync) }
                AmbientHubRow(title: "设置", sub: "主题 · 计划 · 零界面 · 朗读") { model.go(.settings) }
                Spacer()
                HStack {
                    Button(action: { model.toggleTheme() }) {
                        Text(c.isNight ? "切到白天" : "切到夜间")
                            .font(LvFont.sans(11.5))
                            .kerning(1.0)
                            .foregroundColor(c.muted)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer(minLength: 8)
                    // 回到背诵：真正跳回背诵页（子页先回首页，零界面下自动进卡；在首页则直接开始/继续）
                    Button(action: {
                        if model.screen == .home {
                            model.startOrResumeStudy()
                        } else {
                            model.goHome()
                        }
                    }) {
                        Text("回到背诵")
                            .font(LvFont.sans(12, .bold))
                            .kerning(1.2)
                            .foregroundColor(c.primary)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Spacer().frame(height: 14)
                Text("长按背卡也可唤出此页 · 点空白收起")
                    .font(LvFont.sans(9.5))
                    .kerning(0.8)
                    .foregroundColor(c.muted.opacity(0.6))
                    .frame(maxWidth: .infinity)
                Spacer().frame(height: 14)
            }
            .padding(.horizontal, 28)
        }
        .transition(.opacity)
    }
}

private struct AmbientHubRow: View {
    @Environment(\.lvColors) private var c
    let title: String
    let sub: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                HStack {
                    Text(title)
                        .font(LvFont.serif(21, .bold))
                        .kerning(1.6)
                        .foregroundColor(c.inkStrong)
                    Spacer(minLength: 14)
                    Text(sub)
                        .font(LvFont.sans(10.5))
                        .kerning(0.4)
                        .foregroundColor(c.muted)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .multilineTextAlignment(.trailing)
                }
                .padding(.vertical, 19)
                Rectangle().fill(c.line.opacity(0.6)).frame(height: 0.8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
