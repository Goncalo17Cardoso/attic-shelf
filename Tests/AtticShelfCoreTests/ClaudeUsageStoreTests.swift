import Foundation
import Testing
@testable import AtticShelfCore

actor FakeFetcher: UsageFetching {
    var results: [Result<ClaudeUsage, any Error>]
    private(set) var calls = 0

    init(_ results: [Result<ClaudeUsage, any Error>]) { self.results = results }

    func fetch(token: String) async throws -> ClaudeUsage {
        calls += 1
        let result = results.count > 1 ? results.removeFirst() : results[0]
        return try result.get()
    }
}

let sample = ClaudeUsage(fiveHour: UsageWindow(utilization: 42, resetsAt: nil), sevenDay: nil)
let valid = ClaudeCredentials(accessToken: "t", expiresAt: Date(timeIntervalSince1970: 2_000_000_000))

@MainActor @Suite struct ClaudeUsageStoreTests {
    final class Clock { var now = Date(timeIntervalSince1970: 1_800_000_000) }

    func makeStore(
        credentials: @escaping @Sendable () throws -> ClaudeCredentials = { valid },
        fetcher: FakeFetcher,
        clock: Clock = Clock()
    ) -> ClaudeUsageStore {
        ClaudeUsageStore(credentials: credentials, fetcher: fetcher, now: { clock.now })
    }

    @Test func success() async {
        let store = makeStore(fetcher: FakeFetcher([.success(sample)]))
        await store.refresh(force: true)
        #expect(store.state == .loaded(sample))
        #expect(store.isStale == false)
    }

    @Test func noCredentials() async {
        let store = makeStore(credentials: { throw ClaudeCredentialsError.notFound }, fetcher: FakeFetcher([.success(sample)]))
        await store.refresh(force: true)
        #expect(store.state == .noCredentials)
    }

    @Test func unauthorizedIsExpired() async {
        let store = makeStore(fetcher: FakeFetcher([.failure(ClaudeUsageError.unauthorized)]))
        await store.refresh(force: true)
        #expect(store.state == .sessionExpired)
    }

    @Test func expiredTokenSkipsFetch() async {
        let fetcher = FakeFetcher([.success(sample)])
        let expired = ClaudeCredentials(accessToken: "t", expiresAt: Date(timeIntervalSince1970: 1_000))
        let store = makeStore(credentials: { expired }, fetcher: fetcher)
        await store.refresh(force: true)
        #expect(store.state == .sessionExpired)
        #expect(await fetcher.calls == 0)
    }

    @Test func networkErrorAfterSuccessIsStale() async {
        let fetcher = FakeFetcher([.success(sample), .failure(URLError(.notConnectedToInternet))])
        let store = makeStore(fetcher: fetcher)
        await store.refresh(force: true)
        await store.refresh(force: true)
        #expect(store.state == .loaded(sample))
        #expect(store.isStale == true)
    }

    @Test func networkErrorWithoutDataIsUnavailable() async {
        let store = makeStore(fetcher: FakeFetcher([.failure(URLError(.notConnectedToInternet))]))
        await store.refresh(force: true)
        #expect(store.state == .unavailable)
    }

    @Test func throttlesNonForcedRefresh() async {
        let fetcher = FakeFetcher([.success(sample)])
        let clock = Clock()
        let store = makeStore(fetcher: fetcher, clock: clock)
        await store.refresh(force: false)
        clock.now += 30
        await store.refresh(force: false)
        #expect(await fetcher.calls == 1)
        clock.now += 31
        await store.refresh(force: false)
        #expect(await fetcher.calls == 2)
    }
}
