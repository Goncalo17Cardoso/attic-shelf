import Foundation

/// Human text for "time until reset", in Portuguese.
public enum ResetText {
    public static func make(resetsAt: Date?, now: Date, calendar: Calendar = .current) -> String? {
        guard let resetsAt else { return nil }
        let seconds = resetsAt.timeIntervalSince(now)
        if seconds < -60 { return nil }
        if seconds < 60 { return "a reiniciar" }
        if seconds > 24 * 3600 {
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.locale = calendar.locale ?? Locale(identifier: "pt_PT")
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = "EEE HH:mm"
            return "reinicia \(formatter.string(from: resetsAt))"
        }
        let totalMinutes = Int(seconds / 60)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 { return "reinicia em \(minutes) min" }
        return "reinicia em \(hours) h \(minutes) min"
    }
}
