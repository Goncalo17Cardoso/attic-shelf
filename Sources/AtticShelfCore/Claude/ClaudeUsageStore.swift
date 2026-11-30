import Foundation
import Observation

public enum ClaudeUsageState: Equatable, Sendable {
    case loading
    case loaded(ClaudeUsage)
    case noCredentials
    case sessionExpired
    /// The user denied keychain access; automatic refresh waits for `retry()`.
    case accessDenied
    /// The request failed and there is no earlier data to show.
    case unavailable
}

@MainActor @Observable
public final class ClaudeUsageStore {
    public static let refreshInterval: TimeInterval = 300
    public static let minimumInterval: TimeInterval = 60

    public private(set) var state: ClaudeUsageState = .loading
    public private(set) var lastUpdated: Date?
    public private(set) var isStale = false
    /// The last usage that loaded, kept across later errors.
    public private(set) var lastUsage: ClaudeUsage?
    /// True after a keychain denial, so macOS doesn't prompt every few minutes.
    public private(set) var pausedUntilRetry = false

    private let credentials: @Sendable () throws -> ClaudeCredentials
    private let fetcher: any UsageFetching
    private let now: () -> Date
    private let refresher: any TokenRefreshing
    private let saveCredentials: @Sendable (Data) throws -> Void
    private let isClaudeCodeRunning: @Sendable () -> Bool
    private var lastAttempt: Date?
    private var loop: Task<Void, Never>?

    public init(
        credentials: @escaping @Sendable () throws -> ClaudeCredentials = ClaudeCredentials.readFromKeychain,
        fetcher: any UsageFetching = ClaudeUsageClient(),
        now: @escaping () -> Date = Date.init,
        refresher: any TokenRefreshing = ClaudeTokenRefresher(),
        saveCredentials: @escaping @Sendable (Data) throws -> Void = ClaudeCredentials.saveToKeychain,
        isClaudeCodeRunning: @escaping @Sendable () -> Bool = ClaudeCodeProcess.isRunning
    ) {
        self.credentials = credentials
        self.fetcher = fetcher
        self.now = now
        self.refresher = refresher
        self.saveCredentials = saveCredentials
        self.isClaudeCodeRunning = isClaudeCodeRunning
    }

    /// Refreshes every `refreshInterval` seconds until the app quits.
    public func start() {
        guard loop == nil else { return }
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh(force: true)
                try? await Task.sleep(for: .seconds(Self.refreshInterval))
            }
        }
    }

    /// Tries again after a keychain denial (asks macOS once more).
    public func retry() async {
        pausedUntilRetry = false
        await refresh(force: true)
    }

    public func refresh(force: Bool) async {
        guard !pausedUntilRetry else { return }
        let current = now()
        if !force, let lastAttempt, current.timeIntervalSince(lastAttempt) < Self.minimumInterval { return }
        lastAttempt = current

        var session: ClaudeCredentials
        do {
            // Off the main thread: the keychain may show a permission prompt and block.
            let read = credentials
            session = try await Task.detached { try read() }.value
        } catch ClaudeCredentialsError.accessDenied {
            state = .accessDenied
            pausedUntilRetry = true
            return
        } catch {
            state = .noCredentials
            return
        }
        if let expiry = session.expiresAt, expiry <= current {
            guard let renewed = await renew(session) else {
                state = .sessionExpired
                return
            }
            session = renewed
        }
        do {
            let usage: ClaudeUsage
            do {
                usage = try await fetcher.fetch(token: session.accessToken)
            } catch ClaudeUsageError.unauthorized {
                // Revoked before its expiry date: renew once and retry.
                guard let renewed = await renew(session) else { throw ClaudeUsageError.unauthorized }
                usage = try await fetcher.fetch(token: renewed.accessToken)
            }
            state = .loaded(usage)
            lastUsage = usage
            lastUpdated = now()
            isStale = false
        } catch ClaudeUsageError.unauthorized {
            state = .sessionExpired
        } catch {
            if case .loaded = state {
                isStale = true
            } else {
                state = .unavailable
            }
        }
    }

    /// Renews an expired session so usage shows while Claude Code is closed.
    /// Never runs while Claude Code is open: two apps renewing the same session at once
    /// would leave one of them signed out. The new session is saved where Claude Code reads it.
    private func renew(_ session: ClaudeCredentials) async -> ClaudeCredentials? {
        guard let refreshToken = session.refreshToken else { return nil }
        let running = isClaudeCodeRunning
        guard await Task.detached(operation: { running() }).value == false else { return nil }
        do {
            let tokens = try await refresher.refresh(refreshToken: refreshToken)
            let data = try ClaudeCredentials.updatingTokens(
                in: session.raw,
                accessToken: tokens.accessToken,
                refreshToken: tokens.refreshToken,
                expiresAt: tokens.expiresAt
            )
            let save = saveCredentials
            try await Task.detached { try save(data) }.value
            return ClaudeCredentials(accessToken: tokens.accessToken, expiresAt: tokens.expiresAt, refreshToken: tokens.refreshToken, raw: data)
        } catch {
            return nil
        }
    }
}
