import Foundation

// MARK: - 本地日期与时间工具

enum DateUtil {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone.current
        c.locale = Locale(identifier: "en_US_POSIX")
        c.firstWeekday = 2
        return c
    }()

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = TimeZone.current
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func startOfDay(_ date: Date) -> Date { calendar.startOfDay(for: date) }

    static func dayString(_ date: Date) -> String { dayFormatter.string(from: date) }

    static func parseDay(_ s: String?) -> Date? {
        guard let s = s, !s.isEmpty else { return nil }
        return dayFormatter.date(from: s)
    }

    static func addDays(_ date: Date, _ n: Int) -> Date {
        calendar.date(byAdding: .day, value: n, to: date) ?? date.addingTimeInterval(TimeInterval(n) * 86400)
    }

    static func daysBetween(_ from: Date, _ to: Date) -> Int {
        calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }

    static func date(ms: Int) -> Date { Date(timeIntervalSince1970: Double(ms) / 1000.0) }

    static func ms(_ date: Date) -> Int { Int((date.timeIntervalSince1970 * 1000.0).rounded()) }

    static func nowMs() -> Int { ms(Date()) }

    static func year(_ date: Date) -> Int { calendar.component(.year, from: date) }
    static func month(_ date: Date) -> Int { calendar.component(.month, from: date) }
    static func day(_ date: Date) -> Int { calendar.component(.day, from: date) }
    static func hour(_ date: Date) -> Int { calendar.component(.hour, from: date) }
    /// 1 = 周日 … 7 = 周六
    static func weekday(_ date: Date) -> Int { calendar.component(.weekday, from: date) }
    static func daysInMonth(_ date: Date) -> Int { calendar.range(of: .day, in: .month, for: date)?.count ?? 30 }
}

// MARK: - 计分

/// 计分：v0.3「自评权重 × 用时系数」+ 时长通用工具。全部为纯函数。
enum Scoring {
    static let maxLoggedMs = 120_000
    static let minLoggedMs = 1_000
    static let dayMs = 86_400_000

    /// 用时系数：≤6s ×1 ｜ ≤15s ×0.9 ｜ ≤30s ×0.75 ｜ 更慢 ×0.55。
    static func speedFactor(_ elapsedMs: Int) -> Double {
        let seconds = Double(elapsedMs) / 1000.0
        if seconds <= 6.0 { return 1.0 }
        if seconds <= 15.0 { return 0.9 }
        if seconds <= 30.0 { return 0.75 }
        return 0.55
    }

    /// 计入学习时长的毫秒：下限 1s、单卡封顶 2 分钟。
    static func clampLoggedMs(_ elapsedMs: Int) -> Int {
        min(max(elapsedMs, minLoggedMs), maxLoggedMs)
    }

    static func weight(_ grade: Grade) -> Double { grade.weight }

    /// 单次得分 = 自评权重 × 用时系数。
    static func score(_ grade: Grade, _ elapsedMs: Int) -> Double {
        grade.weight * speedFactor(elapsedMs)
    }
}

/// 跨 00:00 的时长切分：把一次作答计入的时长按真实作答区间分到各本地自然日。
enum TimeAllocation {
    struct Slice: Equatable {
        let day: String
        let ms: Int
    }

    static func split(rawElapsedMs: Int, endMs: Int) -> [Slice] {
        let logged = Scoring.clampLoggedMs(max(0, rawElapsedMs))
        if rawElapsedMs <= 0 {
            return [Slice(day: DateUtil.dayString(DateUtil.date(ms: endMs)), ms: logged)]
        }
        // 极端情况（App 长期后台）只回看最近 7 天
        let effectiveRaw = min(rawElapsedMs, 7 * Scoring.dayMs)
        let startMs = endMs - effectiveRaw

        var parts: [(day: String, raw: Int)] = []
        var cursor = startMs
        while cursor < endMs {
            let cursorDate = DateUtil.date(ms: cursor)
            let day = DateUtil.dayString(cursorDate)
            let dayStart = DateUtil.startOfDay(cursorDate)
            let nextMidnight = DateUtil.addDays(dayStart, 1)
            let nextMs = DateUtil.ms(nextMidnight)
            let segEnd = min(endMs, nextMs)
            let seg = segEnd - cursor
            if seg > 0 {
                if let last = parts.last, last.day == day {
                    parts[parts.count - 1].raw += seg
                } else {
                    parts.append((day, seg))
                }
            }
            if segEnd <= cursor { break }
            cursor = segEnd
        }
        if parts.isEmpty {
            return [Slice(day: DateUtil.dayString(DateUtil.date(ms: endMs)), ms: logged)]
        }
        if parts.count == 1 {
            return [Slice(day: parts[0].day, ms: logged)]
        }

        // 按原始占比分配计入时长，余数落在最后一天，保证总量精确等于 logged
        var result: [Slice] = []
        var remaining = logged
        for (index, part) in parts.enumerated() {
            let share: Int
            if index == parts.count - 1 {
                share = remaining
            } else {
                let raw = Int((Double(logged) * Double(part.raw) / Double(effectiveRaw)).rounded())
                let clamped = min(max(raw, 0), remaining)
                remaining -= clamped
                share = clamped
            }
            if share > 0 || index == parts.count - 1 {
                result.append(Slice(day: part.day, ms: share))
            }
        }
        return result
    }
}

// MARK: - 文案格式化

enum Fmt {
    private static let weekdayShort = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]

    /// 千分位整数：4217 → 4,217
    static func int(_ n: Int) -> String {
        let neg = n < 0
        let digits = Array(String(abs(n)))
        var out: [Character] = []
        var count = 0
        for ch in digits.reversed() {
            if count == 3 {
                out.append(",")
                count = 0
            }
            out.append(ch)
            count += 1
        }
        return (neg ? "-" : "") + String(out.reversed())
    }

    /// 42 分钟 / 3 小时 / 1 小时 27 分
    static func dur(_ ms: Int) -> String {
        let m = max(Int((Double(ms) / 60000.0).rounded()), 0)
        if m < 60 { return "\(m) 分钟" }
        let h = m / 60
        let r = m % 60
        return r == 0 ? "\(h) 小时" : "\(h) 小时 \(r) 分"
    }

    /// 42m / 21h40m
    static func durShort(_ ms: Int) -> String {
        let m = max(Int((Double(ms) / 60000.0).rounded()), 0)
        let h = m / 60
        let r = m % 60
        if h > 0 {
            return "\(h)h" + (r < 10 ? "0\(r)" : "\(r)") + "m"
        }
        return "\(r)m"
    }

    static func weekdayLabel(_ date: Date) -> String {
        let idx = (DateUtil.weekday(date) + 5) % 7
        return weekdayShort[idx]
    }

    /// 2026.12.24 周四
    static func dateDot(_ date: Date) -> String {
        let y = DateUtil.year(date)
        let m = DateUtil.month(date)
        let d = DateUtil.day(date)
        return "\(y).\(pad2(m)).\(pad2(d)) \(weekdayLabel(date))"
    }

    /// 12 月 24 日 周四
    static func monthDay(_ date: Date) -> String {
        "\(DateUtil.month(date)) 月 \(DateUtil.day(date)) 日 \(weekdayLabel(date))"
    }

    static func iso(_ date: Date) -> String { DateUtil.dayString(date) }

    static func parseIso(_ s: String?) -> Date? { DateUtil.parseDay(s) }

    /// 今日时段问候
    static func greeting(_ hour: Int) -> String {
        if hour < 6 { return "夜深了" }
        if hour < 12 { return "早上好" }
        if hour < 18 { return "下午好" }
        return "晚上好"
    }

    static func pad2(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }

    /// 12-27 19:05（用于「上次同步」等时间显示）
    static func monthDayTime(_ ms: Int) -> String {
        let d = DateUtil.date(ms: ms)
        let minute = DateUtil.calendar.component(.minute, from: d)
        return "\(pad2(DateUtil.month(d)))-\(pad2(DateUtil.day(d))) \(pad2(DateUtil.hour(d))):\(pad2(minute))"
    }
}

enum FmtSigned {
    static func delta(_ d: Double) -> String {
        let r = (d * 100).rounded() / 100
        let s: String
        if r == Double(Int(r)) {
            s = "\(Int(r))"
        } else {
            s = "\(r)"
        }
        return (r >= 0 ? "+" : "") + s
    }
}
