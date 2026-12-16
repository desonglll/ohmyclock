import Foundation

/// Pure value representation of a point in time for digital formatting, date/weekday display, and analog hand angles.
public struct TimeSnapshot: Equatable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int
    /// Calendar weekday: 1 = Sunday ... 7 = Saturday.
    public let weekday: Int
    public let hour24: Int
    public let minute: Int
    public let second: Int
    public let nanosecond: Int

    public init(date: Date, calendar: Calendar = .current) {
        let components = calendar.dateComponents(
            [.year, .month, .day, .weekday, .hour, .minute, .second, .nanosecond],
            from: date
        )
        self.year = components.year ?? 2026
        self.month = components.month ?? 1
        self.day = components.day ?? 1
        self.weekday = components.weekday ?? 1
        self.hour24 = components.hour ?? 0
        self.minute = components.minute ?? 0
        self.second = components.second ?? 0
        self.nanosecond = components.nanosecond ?? 0
    }

    public init(
        year: Int = 2026,
        month: Int = 1,
        day: Int = 1,
        weekday: Int = 5,
        hour24: Int,
        minute: Int,
        second: Int,
        nanosecond: Int = 0
    ) {
        self.year = year
        self.month = month
        self.day = day
        self.weekday = weekday
        self.hour24 = hour24
        self.minute = minute
        self.second = second
        self.nanosecond = nanosecond
    }

    public var isPM: Bool { hour24 >= 12 }

    public var meridiemText: String { isPM ? "PM" : "AM" }

    public func hourString(uses24HourFormat: Bool) -> String {
        if uses24HourFormat {
            return String(format: "%02d", hour24)
        }
        let converted = hour24 % 12
        let displayHour = converted == 0 ? 12 : converted
        return String(format: "%d", displayHour)
    }

    public var minuteString: String {
        String(format: "%02d", minute)
    }

    public var secondString: String {
        String(format: "%02d", second)
    }

    /// Localized readable month-day string, e.g. `"12月15日"` (zh-Hans) or `"Dec 15"` (en).
    public func dateString(language: AppLanguage? = nil) -> String {
        let resolved = (language ?? L10n.currentLanguage).resolvedLprojCode
        if resolved.hasPrefix("zh") {
            return "\(month)月\(day)日"
        }
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let monthLabel = (1...12).contains(month) ? months[month - 1] : "\(month)"
        return "\(monthLabel) \(day)"
    }

    public var dateString: String {
        dateString(language: nil)
    }

    /// Compact slash date string for smaller circular dial complication, e.g. `"12/15"`.
    public var compactDateString: String {
        "\(month)/\(day)"
    }

    /// Localized concise weekday label, e.g. `"周二"` (zh-Hans) or `"Tue"` (en).
    public func weekdayString(language: AppLanguage? = nil) -> String {
        let resolved = (language ?? L10n.currentLanguage).resolvedLprojCode
        if resolved.hasPrefix("zh") {
            switch weekday {
            case 1: return "周日"
            case 2: return "周一"
            case 3: return "周二"
            case 4: return "周三"
            case 5: return "周四"
            case 6: return "周五"
            case 7: return "周六"
            default: return ""
            }
        }
        switch weekday {
        case 1: return "Sun"
        case 2: return "Mon"
        case 3: return "Tue"
        case 4: return "Wed"
        case 5: return "Thu"
        case 6: return "Fri"
        case 7: return "Sat"
        default: return ""
        }
    }

    public var weekdayString: String {
        weekdayString(language: nil)
    }

    /// Combined optional metadata string respecting user's date, weekday, and interface language.
    public func metadataLine(
        showDate: Bool,
        showWeekday: Bool,
        compact: Bool = false,
        language: AppLanguage? = nil
    ) -> String? {
        let dateText = compact ? compactDateString : dateString(language: language)
        let weekdayText = weekdayString(language: language)
        switch (showDate, showWeekday) {
        case (true, true):
            return compact ? "\(dateText) \(weekdayText)" : "\(dateText) · \(weekdayText)"
        case (true, false):
            return dateText
        case (false, true):
            return weekdayText
        case (false, false):
            return nil
        }
    }

    /// Fractional seconds `[0, 60)` for smooth sweep hand.
    public var continuousSecond: Double {
        Double(second) + Double(nanosecond) / 1_000_000_000.0
    }

    /// Second hand angle in degrees clockwise from 12 o'clock.
    public func secondAngleDegrees(smooth: Bool) -> Double {
        let sec = smooth ? continuousSecond : Double(second)
        return sec * 6.0
    }

    /// Minute hand angle in degrees clockwise from 12 o'clock.
    public func minuteAngleDegrees(smooth: Bool) -> Double {
        let sec = smooth ? continuousSecond : Double(second)
        return (Double(minute) + sec / 60.0) * 6.0
    }

    /// Hour hand angle in degrees clockwise from 12 o'clock.
    public func hourAngleDegrees(smooth: Bool) -> Double {
        let sec = smooth ? continuousSecond : Double(second)
        let hour12 = Double(hour24 % 12)
        return (hour12 + Double(minute) / 60.0 + sec / 3600.0) * 30.0
    }
}
