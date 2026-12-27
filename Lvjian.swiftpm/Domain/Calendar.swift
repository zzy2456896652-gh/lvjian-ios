import Foundation

/// 打卡连续天数。
enum StreakCalculator {
    /// 今天已签则算到今天；今天未签但昨天签了，返回截至昨天的连续天数；断签从 1 重新计；从未签到为 0。
    static func streak(checkedDays: Set<String>, today: Date) -> Int {
        let todayStr = DateUtil.dayString(today)
        var cursor = checkedDays.contains(todayStr) ? today : DateUtil.addDays(today, -1)
        var count = 0
        while checkedDays.contains(DateUtil.dayString(cursor)) {
            count += 1
            cursor = DateUtil.addDays(cursor, -1)
        }
        return count
    }
}

enum CellKind: Equatable, Hashable {
    case blank, off, rest, lv1, lv2, lv3, lv4, future, today
}

struct CalendarCell: Equatable, Identifiable {
    let dayOfMonth: Int?
    let kind: CellKind
    /// 当天学习分钟数；仅 TODAY / 有记录的日期有意义
    let minutes: Int?

    var id: Int { dayOfMonth ?? 0 }
}

struct CalendarData: Equatable {
    let year: Int
    let month: Int
    let leadingBlanks: Int
    let cells: [CalendarCell]
    let studyDays: Int
    let restDays: Int
    let todayMinutes: Int
    let weekAvgMinutes: Int

    var weekAvgMs: Int { weekAvgMinutes * 60_000 }
}

/// 学习日历与时长统计。`dailyMs` 以 "yyyy-MM-dd" 为键。
enum CalendarBuilder {
    /// 强度四档：≤60 / ≤85 / ≤105 / >105 分钟。
    static func levelOf(_ minutes: Int) -> CellKind {
        if minutes <= 0 { return .rest }
        if minutes <= 60 { return .lv1 }
        if minutes <= 85 { return .lv2 }
        if minutes <= 105 { return .lv3 }
        return .lv4
    }

    static func minutesOf(_ ms: Int) -> Int {
        max(Int((Double(ms) / 60000.0).rounded()), 0)
    }

    static func build(dailyMs: [String: Int], today: Date, planStart: Date?) -> CalendarData {
        let year = DateUtil.year(today)
        let month = DateUtil.month(today)
        let daysInMonth = DateUtil.daysInMonth(today)
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = 1
        let firstOfMonth = DateUtil.calendar.date(from: comps) ?? today
        let leading = (DateUtil.weekday(firstOfMonth) + 5) % 7 // 周一 = 0
        let todayStr = DateUtil.dayString(today)
        let todayDay = DateUtil.day(today)
        let todayMinutes = minutesOf(dailyMs[todayStr] ?? 0)
        var cells: [CalendarCell] = []
        cells.reserveCapacity(daysInMonth)
        var studyDays = 0
        var restDays = 0
        for d in 1...daysInMonth {
            let date = DateUtil.addDays(firstOfMonth, d - 1)
            let ds = DateUtil.dayString(date)
            if d == todayDay {
                cells.append(CalendarCell(dayOfMonth: d, kind: .today, minutes: todayMinutes))
                if todayMinutes > 0 { studyDays += 1 } else { restDays += 1 }
            } else if ds > todayStr {
                cells.append(CalendarCell(dayOfMonth: d, kind: .future, minutes: nil))
            } else if let ps = planStart, ds < DateUtil.dayString(ps) {
                cells.append(CalendarCell(dayOfMonth: d, kind: .off, minutes: nil))
            } else {
                let m = minutesOf(dailyMs[ds] ?? 0)
                if m <= 0 {
                    cells.append(CalendarCell(dayOfMonth: d, kind: .rest, minutes: 0))
                    restDays += 1
                } else {
                    cells.append(CalendarCell(dayOfMonth: d, kind: levelOf(m), minutes: m))
                    studyDays += 1
                }
            }
        }
        // 近 7 天日均 =（前 6 天 + 今天）/ 7，四舍五入
        var sum7 = 0
        for i in 0...6 {
            let ds = DateUtil.dayString(DateUtil.addDays(today, -i))
            sum7 += minutesOf(dailyMs[ds] ?? 0)
        }
        let weekAvg = Int((Double(sum7) / 7.0).rounded())
        return CalendarData(
            year: year, month: month, leadingBlanks: leading, cells: cells,
            studyDays: studyDays, restDays: restDays, todayMinutes: todayMinutes, weekAvgMinutes: weekAvg
        )
    }
}
