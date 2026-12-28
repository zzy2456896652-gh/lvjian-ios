import SwiftUI

// MARK: - 通用修饰

extension View {
    /// 卡片底 + 圆角 + 1px 描边（对应安卓版 clip + background + border 的组合）。
    func lvCard(_ c: LvColors, radius: CGFloat = 18, fill: Color? = nil, border: Color? = nil) -> some View {
        self
            .background(fill ?? c.card)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(border ?? c.line, lineWidth: 1))
    }
}

// MARK: - 图标按钮 / 返回胶囊 / 子页顶栏

struct IconSquareButton: View {
    @Environment(\.lvColors) private var c
    let symbol: String
    let desc: String
    let action: () -> Void
    var size: CGFloat = 40

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundColor(c.iconBtnInk)
                .frame(width: size, height: size)
                .background(c.iconBtnBg)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(c.iconBtnBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(desc)
    }
}

struct BackPill: View {
    @Environment(\.lvColors) private var c
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 2) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 10, weight: .bold))
                Text("首页")
                    .font(LvFont.sans(11, .bold))
            }
            .foregroundColor(c.backPillInk)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(c.backPillBg)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(c.backPillBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("回到首页")
    }
}

struct SubNav: View {
    let onHome: () -> Void
    let onMenu: () -> Void

    var body: some View {
        HStack {
            BackPill(action: onHome)
            Spacer()
            IconSquareButton(symbol: "line.3.horizontal", desc: "更多功能", action: onMenu)
        }
        .padding(.top, 6)
        .padding(.bottom, 2)
    }
}

/// 零界面模式下子页的极简头部：页名 + 「回到背诵」/「光幕」入口，不再出现「回到首页」。
struct ZenHead: View {
    @Environment(\.lvColors) private var c
    let title: String
    var sub: String? = nil
    let onBack: () -> Void
    let onMenu: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(LvFont.serif(13.5, .bold))
                        .kerning(2.4)
                        .foregroundColor(c.ink)
                    if let sub = sub {
                        Text(sub)
                            .font(LvFont.sans(9.5))
                            .kerning(0.5)
                            .foregroundColor(c.muted.opacity(0.85))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                Spacer(minLength: 8)
                Button(action: onBack) {
                    Text("回到背诵")
                        .font(LvFont.sans(10, .bold))
                        .kerning(1.0)
                        .foregroundColor(c.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button(action: onMenu) {
                    Text("光幕")
                        .font(LvFont.sans(10))
                        .kerning(1.2)
                        .foregroundColor(c.muted.opacity(0.8))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer().frame(height: 10)
            Rectangle().fill(c.line.opacity(0.55)).frame(height: 0.8)
            Spacer().frame(height: 12)
        }
        .padding(.top, 14)
    }
}

struct PageHead: View {
    @Environment(\.lvColors) private var c
    let title: String
    let subtitle: String
    var chip: String? = nil

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(LvFont.serif(20, .bold))
                    .foregroundColor(c.inkStrong)
                Text(subtitle)
                    .font(LvFont.sans(10.5))
                    .foregroundColor(c.muted)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 10)
            if let chip = chip, !chip.isEmpty {
                CountChip(text: chip)
            }
        }
        .padding(.top, 12)
        .padding(.bottom, 12)
    }
}

struct CountChip: View {
    @Environment(\.lvColors) private var c
    let text: String

    var body: some View {
        Text(text)
            .font(LvFont.sans(10, .bold))
            .foregroundColor(c.countChipInk)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(c.countChipBg)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(c.countChipBorder, lineWidth: 1))
    }
}

// MARK: - 按钮

struct LvButton: View {
    @Environment(\.lvColors) private var c
    let text: String
    var height: CGFloat = 48
    var corner: CGFloat = 12
    var fontSize: CGFloat = 13.5
    var trailingSymbol: String? = nil
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Text(text)
                    .font(LvFont.sans(fontSize, .bold))
                    .kerning(1.2)
                    .lineLimit(1)
                if let sym = trailingSymbol {
                    Image(systemName: sym)
                        .font(.system(size: fontSize + 1, weight: .bold))
                }
            }
            .foregroundColor(c.onPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                LinearGradient(colors: [c.primaryGradStart, c.primaryGradEnd], startPoint: .leading, endPoint: .trailing)
            )
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .opacity(enabled ? 1.0 : 0.45)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct GhostButton: View {
    @Environment(\.lvColors) private var c
    let text: String
    var height: CGFloat = 46
    var corner: CGFloat = 12
    var fontSize: CGFloat = 12
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(LvFont.sans(fontSize, .bold))
                .kerning(0.4)
                .foregroundColor(c.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(c.lineStrong, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 进度条 / 圆环

struct LvProgressBar: View {
    let fraction: CGFloat
    var height: CGFloat = 4
    var track: Color
    var start: Color
    var end: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule()
                    .fill(LinearGradient(colors: [start, end], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(0, min(1, fraction)) * geo.size.width)
            }
        }
        .frame(height: height)
    }
}

struct RingProgress<Content: View>: View {
    let percent: Int
    var size: CGFloat
    var strokeWidth: CGFloat
    var accent: Color
    var track: Color
    var centerBg: Color
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(track, lineWidth: strokeWidth)
            Circle()
                .trim(from: 0, to: CGFloat(max(0, min(100, percent))) / 100.0)
                .stroke(accent, style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle()
                .fill(centerBg)
                .padding(strokeWidth * 2)
            content()
        }
        .frame(width: size, height: size)
    }
}

// MARK: - 小圆点 / 颜色映射

struct Dot: View {
    let color: Color
    var size: CGFloat = 7

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
    }
}

func masteryColor(_ state: Mastery, _ c: LvColors) -> Color {
    switch state {
    case .precise: return c.lvPrecise
    case .know: return c.lvKnow
    case .fuzzy: return c.lvFuzzy
    case .new: return c.lvNew
    }
}

func gradeColor(_ grade: Grade, _ c: LvColors) -> Color {
    switch grade {
    case .forgot: return c.lvForgot
    case .fuzzy: return c.lvFuzzy
    case .know: return c.lvKnow
    case .precise: return c.lvPrecise
    }
}

func subjectColor(_ code: String, _ c: LvColors) -> Color {
    switch code {
    case "MF": return c.subjectMf
    case "FL": return c.subjectFl
    default: return c.subjectXz
    }
}

// MARK: - 富文本（主题色强调 / 红词高亮）

enum LvText {
    /// 标题里的数字、–、+ 用强调色（对应安卓版 accentDigits）。
    static func accentDigits(_ text: String, base: Color, accent: Color) -> AttributedString {
        var out = AttributedString()
        for ch in text {
            let isAccent = ch.isNumber || ch == "–" || ch == "+"
            var part = AttributedString(String(ch))
            part.foregroundColor = isAccent ? accent : base
            out.append(part)
        }
        return out
    }

    /// 把 keywords 在原文中命中处着强调色并加粗（互不重叠，长词优先）。
    static func highlightKeywords(text: String, keywords: [String], base: Color, accent: Color, prefixBar: Bool) -> AttributedString {
        var out = AttributedString()
        if prefixBar {
            var bar = AttributedString("▍ ")
            bar.foregroundColor = accent
            bar.inlinePresentationIntent = .stronglyEmphasized
            out.append(bar)
        }
        let ns = text as NSString
        var ranges: [NSRange] = []
        let unique = Array(Set(keywords.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }))
        let cleaned = unique.sorted { $0.count > $1.count }
        for kw in cleaned where !kw.isEmpty {
            var from = 0
            while from < ns.length {
                let searchRange = NSRange(location: from, length: ns.length - from)
                let r = ns.range(of: kw, options: [], range: searchRange)
                if r.location == NSNotFound || r.length == 0 { break }
                let overlaps = ranges.contains { $0.location <= r.location + r.length - 1 && r.location <= $0.location + $0.length - 1 }
                if !overlaps { ranges.append(r) }
                from = r.location + r.length
            }
        }
        ranges.sort { $0.location < $1.location }
        var cursor = 0
        for r in ranges {
            if r.location > cursor, let sr = Range(NSRange(location: cursor, length: r.location - cursor), in: text) {
                var seg = AttributedString(String(text[sr]))
                seg.foregroundColor = base
                out.append(seg)
            }
            if let sr = Range(r, in: text) {
                var seg = AttributedString(String(text[sr]))
                seg.foregroundColor = accent
                seg.inlinePresentationIntent = .stronglyEmphasized
                out.append(seg)
            }
            cursor = r.location + r.length
        }
        if cursor < ns.length, let sr = Range(NSRange(location: cursor, length: ns.length - cursor), in: text) {
            var seg = AttributedString(String(text[sr]))
            seg.foregroundColor = base
            out.append(seg)
        }
        return out
    }
}
