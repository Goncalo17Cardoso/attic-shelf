import Foundation
import Testing
@testable import AtticShelfCore

@Suite struct NotchActivityQueueTests {
    let t0 = Date(timeIntervalSince1970: 1_000)
    func activity(_ title: String) -> NotchActivity { NotchActivity(symbol: "bolt", title: title) }

    @Test func showsOneAtATimeForItsDuration() {
        var queue = NotchActivityQueue()
        queue.enqueue(activity("A"), at: t0)
        queue.enqueue(activity("B"), at: t0)
        #expect(queue.current(at: t0)?.title == "A")
        #expect(queue.current(at: t0.addingTimeInterval(2.9))?.title == "A")
        #expect(queue.current(at: t0.addingTimeInterval(3.1))?.title == "B")
        #expect(queue.current(at: t0.addingTimeInterval(6.2)) == nil)
    }

    @Test func sameActivityWaitingIsNotQueuedTwice() {
        var queue = NotchActivityQueue()
        queue.enqueue(activity("A"), at: t0)
        queue.enqueue(activity("B"), at: t0)
        queue.enqueue(activity("B"), at: t0)
        #expect(queue.pendingCount == 2)
    }

    @Test func emptyQueue() {
        var queue = NotchActivityQueue()
        #expect(queue.current(at: t0) == nil)
    }
}

@Suite struct NotchEventDetectionTests {
    func battery(_ percent: Int, _ status: BatteryStatus) -> BatteryState {
        BatteryState(percent: percent, status: status, minutesRemaining: nil, cycleCount: nil, healthPercent: nil)
    }

    @Test func chargerConnectedAndDisconnected() {
        #expect(NotchEvents.battery(from: battery(50, .onBattery), to: battery(50, .charging))?.title == "Charging")
        #expect(NotchEvents.battery(from: battery(50, .charging), to: battery(50, .onBattery))?.title == "On battery")
        #expect(NotchEvents.battery(from: battery(80, .charging), to: battery(80, .charged)) == nil)
    }

    @Test func lowBatteryOnlyWhenCrossing20() {
        #expect(NotchEvents.battery(from: battery(21, .onBattery), to: battery(20, .onBattery))?.title == "Battery low")
        #expect(NotchEvents.battery(from: battery(19, .onBattery), to: battery(18, .onBattery)) == nil)
    }

    @Test func noEventOnFirstReading() {
        #expect(NotchEvents.battery(from: nil, to: battery(10, .onBattery)) == nil)
    }

    func usage(_ session: Double, resets: Date? = nil) -> ClaudeUsage {
        ClaudeUsage(fiveHour: UsageWindow(utilization: session, resetsAt: resets), sevenDay: nil)
    }

    @Test func claudeCrossing80AndReset() {
        #expect(NotchEvents.claude(from: usage(75), to: usage(81))?.title == "Claude session at 81%")
        #expect(NotchEvents.claude(from: usage(85), to: usage(90)) == nil)
        #expect(NotchEvents.claude(from: usage(60), to: usage(2))?.title == "Claude session reset")
        #expect(NotchEvents.claude(from: nil, to: usage(90)) == nil)
    }
}
