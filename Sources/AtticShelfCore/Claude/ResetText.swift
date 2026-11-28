import Foundation

/// Human text for "time until reset".
public enum ResetText {
    public static func make(resetsAt: Date?, now: Date, calendar: Calendar = .current) -> String? {
        guard let resetsAt else { return nil }
        let seconds = resetsAt.timeIntervalSince(now)
        if seconds < -60 { return nil }
        if seconds < 60 { return "resetting now" }
        if seconds > 24 * 3600 {
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = "EEE HH:mm"
            return "resets \(formatter.string(from: resetsAt))"
        }
        let totalMinutes = Int(seconds / 60)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 { return "resets in \(minutes) min" }
        return "resets in \(hours) h \(minutes) min"
    }
}
