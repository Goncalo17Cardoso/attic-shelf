import Foundation
import Testing
@testable import AtticShelfCore

@Suite struct ClaudeUsageTests {
    @Test func parsesBothWindows() throws {
        let json = """
        {"five_hour":{"utilization":42.0,"resets_at":"2026-11-28T15:00:00.123456+00:00"},
         "seven_day":{"utilization":17,"resets_at":"2026-12-04T14:00:00Z"},
         "seven_day_opus":null}
        """
        let usage = try ClaudeUsage.parse(Data(json.utf8))
        #expect(usage.fiveHour?.utilization == 42)
        #expect(usage.sevenDay?.utilization == 17)
        let fiveReset = try #require(usage.fiveHour?.resetsAt)
        #expect(abs(fiveReset.timeIntervalSince1970 - 1_795_878_000.123456) < 0.001)
        #expect(usage.sevenDay?.resetsAt == Date(timeIntervalSince1970: 1_796_392_800))
    }

    @Test func nullResetAndMissingWeek() throws {
        let usage = try ClaudeUsage.parse(Data(#"{"five_hour":{"utilization":5,"resets_at":null}}"#.utf8))
        #expect(usage.fiveHour == UsageWindow(utilization: 5, resetsAt: nil))
        #expect(usage.sevenDay == nil)
    }

    @Test func keepsUtilizationAbove100() throws {
        let usage = try ClaudeUsage.parse(Data(#"{"five_hour":{"utilization":130,"resets_at":null}}"#.utf8))
        #expect(usage.fiveHour?.utilization == 130)
    }

    @Test func invalidJSONThrows() {
        #expect(throws: (any Error).self) { try ClaudeUsage.parse(Data("nope".utf8)) }
    }
}
