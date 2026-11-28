import Foundation
import Testing
@testable import AtticShelfCore

@Suite struct ResetTextTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "pt_PT") // English output must not depend on the user's locale
        calendar.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return calendar
    }()
    // Saturday 2026-11-28 10:00 Lisbon (UTC+0 in winter).
    let now = Date(timeIntervalSince1970: 1_795_860_000)

    @Test func hoursAndMinutes() {
        let reset = now.addingTimeInterval(2 * 3600 + 14 * 60)
        #expect(ResetText.make(resetsAt: reset, now: now, calendar: calendar) == "resets in 2 h 14 min")
    }

    @Test func minutesOnly() {
        let reset = now.addingTimeInterval(9 * 60 + 30)
        #expect(ResetText.make(resetsAt: reset, now: now, calendar: calendar) == "resets in 9 min")
    }

    @Test func imminentOrPast() {
        #expect(ResetText.make(resetsAt: now.addingTimeInterval(30), now: now, calendar: calendar) == "resetting now")
        #expect(ResetText.make(resetsAt: now.addingTimeInterval(-60), now: now, calendar: calendar) == "resetting now")
    }

    @Test func moreThanADayShowsWeekday() {
        // Friday 2026-12-04 14:00 Lisbon.
        let reset = Date(timeIntervalSince1970: 1_796_392_800)
        #expect(ResetText.make(resetsAt: reset, now: now, calendar: calendar) == "resets Fri 14:00")
    }

    @Test func nilStaysNil() {
        #expect(ResetText.make(resetsAt: nil, now: now, calendar: calendar) == nil)
    }
}
