import Foundation
import Testing
@testable import AtticShelfCore

@MainActor final class FakeTap: KeyboardTapping {
    var installResult = true
    var reenableResult = true
    var installs = 0
    var removes = 0
    var onDisabled: (() -> Void)?

    func install(onDisabled: @escaping () -> Void) -> Bool {
        installs += 1
        self.onDisabled = onDisabled
        return installResult
    }
    func reenable() -> Bool { reenableResult }
    func remove() { removes += 1 }
}

@MainActor @Suite struct KeyboardCleanerTests {
    let instant: @Sendable (Duration) async throws -> Void = { _ in }
    let forever: @Sendable (Duration) async throws -> Void = { _ in try await Task.sleep(for: .seconds(3600)) }

    @Test func endsAfterDuration() async {
        final class Clock: @unchecked Sendable { var now = Date(timeIntervalSince1970: 0) }
        let clock = Clock()
        let tap = FakeTap()
        let cleaner = KeyboardCleaner(duration: 60, tap: tap, sleep: { _ in clock.now += 1 }, now: { clock.now })
        cleaner.start()
        #expect(cleaner.isActive)
        #expect(tap.installs == 1)
        await cleaner.countdown?.value
        #expect(!cleaner.isActive)
        #expect(cleaner.secondsLeft == 0)
        #expect(tap.removes == 1)
    }

    @Test func reenablesWhenMacOSDisablesTap() {
        let tap = FakeTap()
        let cleaner = KeyboardCleaner(duration: 60, tap: tap, sleep: forever)
        cleaner.start()
        tap.onDisabled?()
        #expect(cleaner.isActive)
        cleaner.stop()
    }

    @Test func stopsWhenTapCannotBeReenabled() {
        let tap = FakeTap()
        tap.reenableResult = false
        let cleaner = KeyboardCleaner(duration: 60, tap: tap, sleep: forever)
        cleaner.start()
        tap.onDisabled?()
        #expect(!cleaner.isActive)
        #expect(tap.removes == 1)
    }

    @Test func noPermissionStaysInactive() {
        let tap = FakeTap()
        tap.installResult = false
        let cleaner = KeyboardCleaner(duration: 60, tap: tap, sleep: forever)
        cleaner.start()
        #expect(!cleaner.isActive)
    }

    @Test func stopTwiceRemovesOnce() {
        let tap = FakeTap()
        let cleaner = KeyboardCleaner(duration: 60, tap: tap, sleep: forever)
        cleaner.start()
        cleaner.stop()
        cleaner.stop()
        #expect(tap.removes == 1)
    }
}
