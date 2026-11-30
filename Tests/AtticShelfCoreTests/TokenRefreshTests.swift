import Foundation
import Testing
@testable import AtticShelfCore

@Suite struct CredentialsJSONTests {
    let stored = Data(#"{"claudeAiOauth":{"accessToken":"old","refreshToken":"r1","expiresAt":1000,"scopes":["user:inference"],"subscriptionType":"max"},"other":1}"#.utf8)

    @Test func parsesRefreshTokenAndKeepsRawJSON() throws {
        let credentials = try ClaudeCredentials.parse(stored)
        #expect(credentials.refreshToken == "r1")
        #expect(credentials.raw == stored)
    }

    @Test func updatingTokensKeepsEveryOtherField() throws {
        let expiry = Date(timeIntervalSince1970: 2_000_000)
        let updated = try ClaudeCredentials.updatingTokens(in: stored, accessToken: "new", refreshToken: "r2", expiresAt: expiry)
        let object = try #require(try JSONSerialization.jsonObject(with: updated) as? [String: Any])
        let oauth = try #require(object["claudeAiOauth"] as? [String: Any])
        #expect(oauth["accessToken"] as? String == "new")
        #expect(oauth["refreshToken"] as? String == "r2")
        #expect((oauth["expiresAt"] as? NSNumber)?.int64Value == 2_000_000_000)
        #expect(oauth["subscriptionType"] as? String == "max")
        #expect(oauth["scopes"] as? [String] == ["user:inference"])
        #expect(object["other"] as? Int == 1)
    }

    @Test func parsesRefreshResponse() throws {
        let now = Date(timeIntervalSince1970: 1_000)
        let tokens = try RefreshedTokens.parse(Data(#"{"access_token":"a","refresh_token":"b","expires_in":28800,"token_type":"Bearer"}"#.utf8), now: now)
        #expect(tokens == RefreshedTokens(accessToken: "a", refreshToken: "b", expiresAt: Date(timeIntervalSince1970: 29_800)))
    }

    @Test func refreshResponseWithoutNewRefreshTokenKeepsTheOldOne() throws {
        let tokens = try RefreshedTokens.parse(Data(#"{"access_token":"a","expires_in":60}"#.utf8), now: Date(timeIntervalSince1970: 0), previousRefreshToken: "old")
        #expect(tokens.refreshToken == "old")
    }
}

actor FakeRefresher: TokenRefreshing {
    var result: Result<RefreshedTokens, any Error>
    private(set) var calls: [String] = []
    init(_ result: Result<RefreshedTokens, any Error>) { self.result = result }
    func refresh(refreshToken: String) async throws -> RefreshedTokens {
        calls.append(refreshToken)
        return try result.get()
    }
}

actor TokenRecordingFetcher: UsageFetching {
    var unauthorizedTokens: Set<String>
    private(set) var tokens: [String] = []
    init(unauthorized: Set<String> = []) { unauthorizedTokens = unauthorized }
    func fetch(token: String) async throws -> ClaudeUsage {
        tokens.append(token)
        if unauthorizedTokens.contains(token) { throw ClaudeUsageError.unauthorized }
        return sample
    }
}

@MainActor @Suite struct StoreRefreshTests {
    final class Saved: @unchecked Sendable { var data: Data? }
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let raw = Data(#"{"claudeAiOauth":{"accessToken":"old","refreshToken":"r1","expiresAt":1000}}"#.utf8)
    var expired: ClaudeCredentials { ClaudeCredentials(accessToken: "old", expiresAt: Date(timeIntervalSince1970: 1), refreshToken: "r1", raw: raw) }
    var fresh: RefreshedTokens { RefreshedTokens(accessToken: "new", refreshToken: "r2", expiresAt: now.addingTimeInterval(28_800)) }

    func store(credentials: ClaudeCredentials, fetcher: TokenRecordingFetcher, refresher: FakeRefresher, running: Bool, saved: Saved) -> ClaudeUsageStore {
        let now = self.now
        return ClaudeUsageStore(
            credentials: { credentials },
            fetcher: fetcher,
            now: { now },
            refresher: refresher,
            saveCredentials: { saved.data = $0 },
            isClaudeCodeRunning: { running }
        )
    }

    @Test func expiredSessionIsRenewedWhenClaudeCodeIsClosed() async throws {
        let fetcher = TokenRecordingFetcher()
        let refresher = FakeRefresher(.success(fresh))
        let saved = Saved()
        let store = store(credentials: expired, fetcher: fetcher, refresher: refresher, running: false, saved: saved)
        await store.refresh(force: true)
        #expect(store.state == .loaded(sample))
        #expect(await refresher.calls == ["r1"])
        #expect(await fetcher.tokens == ["new"])
        let savedCredentials = try ClaudeCredentials.parse(try #require(saved.data))
        #expect(savedCredentials.accessToken == "new")
        #expect(savedCredentials.refreshToken == "r2")
    }

    @Test func neverRenewsWhileClaudeCodeIsRunning() async {
        let refresher = FakeRefresher(.success(fresh))
        let saved = Saved()
        let store = store(credentials: expired, fetcher: TokenRecordingFetcher(), refresher: refresher, running: true, saved: saved)
        await store.refresh(force: true)
        #expect(store.state == .sessionExpired)
        #expect(await refresher.calls.isEmpty)
        #expect(saved.data == nil)
    }

    @Test func unauthorizedTokenIsRenewedAndRetriedOnce() async {
        let valid = ClaudeCredentials(accessToken: "old", expiresAt: now.addingTimeInterval(3_600), refreshToken: "r1", raw: raw)
        let fetcher = TokenRecordingFetcher(unauthorized: ["old"])
        let store = store(credentials: valid, fetcher: fetcher, refresher: FakeRefresher(.success(fresh)), running: false, saved: Saved())
        await store.refresh(force: true)
        #expect(store.state == .loaded(sample))
        #expect(await fetcher.tokens == ["old", "new"])
    }

    @Test func failedRenewalSavesNothing() async {
        let saved = Saved()
        let store = store(credentials: expired, fetcher: TokenRecordingFetcher(), refresher: FakeRefresher(.failure(ClaudeUsageError.http(400))), running: false, saved: saved)
        await store.refresh(force: true)
        #expect(store.state == .sessionExpired)
        #expect(saved.data == nil)
    }
}

@Suite struct MenuBarClaudeTextTests {
    let usage = ClaudeUsage(fiveHour: UsageWindow(utilization: 42, resetsAt: nil), sevenDay: UsageWindow(utilization: 17.4, resetsAt: nil))

    @Test func sessionWeekAndBoth() {
        #expect(MenuBarText.claudeSession.claudeText(for: usage) == "42%")
        #expect(MenuBarText.claudeWeek.claudeText(for: usage) == "17%")
        #expect(MenuBarText.claudeBoth.claudeText(for: usage) == "42% · 17%")
        #expect(MenuBarText.claudeBoth.title == "Claude session + week")
    }

    @Test func missingWeekShowsOnlySession() {
        let partial = ClaudeUsage(fiveHour: UsageWindow(utilization: 42, resetsAt: nil), sevenDay: nil)
        #expect(MenuBarText.claudeBoth.claudeText(for: partial) == "42%")
    }
}

@Suite struct ClaudeCodeProcessMatchTests {
    @Test func nativeInstall() {
        #expect(ClaudeCodeProcess.matches(path: "/Users/me/.local/share/claude/versions/2.1.332", arguments: []))
        #expect(ClaudeCodeProcess.matches(path: "/opt/homebrew/bin/claude", arguments: []))
    }

    @Test func npmInstallRunsUnderNode() {
        #expect(ClaudeCodeProcess.matches(path: "/opt/homebrew/bin/node", arguments: ["node", "/opt/homebrew/lib/node_modules/@anthropic-ai/claude-code/cli.js"]))
        #expect(!ClaudeCodeProcess.matches(path: "/opt/homebrew/bin/node", arguments: ["node", "server.js"]))
    }

    @Test func otherAppsDontMatch() {
        #expect(!ClaudeCodeProcess.matches(path: "/Applications/Claude.app/Contents/MacOS/Claude", arguments: []))
        #expect(!ClaudeCodeProcess.matches(path: "/usr/bin/zsh", arguments: []))
    }
}
