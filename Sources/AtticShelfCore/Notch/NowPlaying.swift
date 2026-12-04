import AppKit
import Observation

public enum MediaApp: String, Sendable {
    case system, spotify, music

    var bundleID: String? {
        switch self {
        case .system: nil
        case .spotify: "com.spotify.client"
        case .music: "com.apple.Music"
        }
    }

    var scriptName: String {
        switch self {
        case .system: ""
        case .spotify: "Spotify"
        case .music: "Music"
        }
    }
}

public struct NowPlaying: Equatable, Sendable {
    public var title: String
    public var artist: String
    public var album: String
    public var isPlaying: Bool
    public var duration: Double
    public var elapsed: Double
    public var artworkURL: URL?
    public var artworkData: Data?
    public var app: MediaApp
    /// When `elapsed` was read, to keep the progress bar moving between reads.
    public var readAt: Date = Date()

    public init(title: String, artist: String, album: String, isPlaying: Bool, duration: Double, elapsed: Double,
                artworkURL: URL?, artworkData: Data? = nil, app: MediaApp) {
        self.title = title
        self.artist = artist
        self.album = album
        self.isPlaying = isPlaying
        self.duration = duration
        self.elapsed = elapsed
        self.artworkURL = artworkURL
        self.artworkData = artworkData
        self.app = app
    }

    public static func == (lhs: NowPlaying, rhs: NowPlaying) -> Bool {
        lhs.title == rhs.title && lhs.artist == rhs.artist && lhs.isPlaying == rhs.isPlaying
            && lhs.duration == rhs.duration && Int(lhs.elapsed) == Int(rhs.elapsed) && lhs.app == rhs.app
            && lhs.artworkURL == rhs.artworkURL && lhs.artworkData == rhs.artworkData
    }

    public var progress: Double { progress(at: readAt) }

    /// Progress at `date`, moving on from the last read while playing.
    public func progress(at date: Date) -> Double {
        guard duration > 0 else { return 0 }
        let moved = isPlaying ? max(0, date.timeIntervalSince(readAt)) : 0
        return min(1, max(0, (elapsed + moved) / duration))
    }

    /// Parses `state||title||artist||album||duration||position||artworkURL` from the AppleScripts below.
    /// Spotify reports duration in milliseconds, Music in seconds.
    static func parseScript(_ output: String, app: MediaApp) -> NowPlaying? {
        let fields = output.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "||")
        guard fields.count >= 6, fields[0] == "playing" || fields[0] == "paused", !fields[1].isEmpty else { return nil }
        func number(_ text: String) -> Double { Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0 }
        let duration = number(fields[4]) / (app == .spotify ? 1000 : 1)
        let artwork = fields.count > 6 && !fields[6].isEmpty ? URL(string: fields[6]) : nil
        return NowPlaying(title: fields[1], artist: fields[2], album: fields[3], isPlaying: fields[0] == "playing",
                          duration: duration, elapsed: number(fields[5]), artworkURL: artwork, app: app)
    }

    static func parseMediaRemote(_ info: [String: Any]) -> NowPlaying? {
        guard let title = info["kMRMediaRemoteNowPlayingInfoTitle"] as? String, !title.isEmpty else { return nil }
        let rate = (info["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? Double) ?? 0
        return NowPlaying(
            title: title,
            artist: info["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? "",
            album: info["kMRMediaRemoteNowPlayingInfoAlbum"] as? String ?? "",
            isPlaying: rate > 0,
            duration: info["kMRMediaRemoteNowPlayingInfoDuration"] as? Double ?? 0,
            elapsed: info["kMRMediaRemoteNowPlayingInfoElapsedTime"] as? Double ?? 0,
            artworkURL: nil,
            artworkData: info["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data,
            app: .system
        )
    }
}

extension NowPlaying {
    /// An open media app with nothing loaded: shows its controls so playback can start.
    static func idle(_ app: MediaApp) -> NowPlaying {
        NowPlaying(title: app.scriptName, artist: "Not playing", album: "", isPlaying: false,
                   duration: 0, elapsed: 0, artworkURL: nil, app: app)
    }
}

/// Which app a play/pause/next/previous goes to.
public enum MediaRouting {
    /// Spotify and Music are controlled directly with AppleScript, which macOS always allows;
    /// the system-wide command is only a fallback.
    public static func target(for source: MediaApp?, running: Set<String>) -> MediaApp {
        if let source, source != .system { return source }
        if running.contains(MediaApp.spotify.bundleID!) { return .spotify }
        if running.contains(MediaApp.music.bundleID!) { return .music }
        return .system
    }
}

public enum MediaCommand: Sendable {
    case playPause, next, previous

    var mediaRemoteCode: Int32 {
        switch self {
        case .playPause: 2
        case .next: 4
        case .previous: 5
        }
    }

    var scriptVerb: String {
        switch self {
        case .playPause: "playpause"
        case .next: "next track"
        case .previous: "previous track"
        }
    }
}

/// Reads what is playing: first through macOS's MediaRemote (any app, when macOS allows it),
/// then from Spotify or Music with AppleScript — only when that app is already open.
@MainActor @Observable
public final class NowPlayingStore {
    public private(set) var current: NowPlaying?
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var interval: Duration = .seconds(2)

    public init() {}

    public func start() {
        guard loop == nil else { return }
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.read()
                try? await Task.sleep(for: self?.interval ?? .seconds(2))
            }
        }
    }

    /// Shows a fixed item without reading anything (README images).
    public func showPreview(_ item: NowPlaying) {
        loop?.cancel()
        current = item
    }

    /// Faster reads while the island is open.
    public func setFast(_ fast: Bool) { interval = fast ? .seconds(1) : .seconds(2) }

    public func send(_ command: MediaCommand) {
        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        let app = MediaRouting.target(for: current?.app, running: running)
        Task.detached {
            if app == .system {
                MediaRemote.send(command)
            } else {
                _ = Self.runScript("if application \"\(app.scriptName)\" is running then tell application \"\(app.scriptName)\" to \(command.scriptVerb)")
            }
        }
        Task { try? await Task.sleep(for: .milliseconds(300)); await read() }
    }

    /// Spotify and Music first (richer and always allowed), then the system-wide source.
    private func read() async {
        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        var found: [NowPlaying] = []
        var idle: NowPlaying?
        for app in [MediaApp.spotify, .music] where running.contains(app.bundleID ?? "") {
            let script = Self.script(for: app)
            let output = await Task.detached(operation: { Self.runScript(script) }).value
            if let output, let item = NowPlaying.parseScript(output, app: app) {
                found.append(item)
            } else if idle == nil {
                idle = .idle(app)
            }
        }
        if let playing = found.first(where: \.isPlaying) {
            update(playing)
        } else if let info = await MediaRemote.nowPlayingInfo(), let item = NowPlaying.parseMediaRemote(info) {
            update(item)
        } else {
            update(found.first ?? idle)
        }
    }

    private func update(_ item: NowPlaying?) {
        if item != current { current = item } else if let item { current?.elapsed = item.elapsed; current?.readAt = item.readAt }
    }

    static func script(for app: MediaApp) -> String {
        let artwork = app == .spotify ? "(artwork url of t)" : "\"\""
        return """
        if application "\(app.scriptName)" is running then
          tell application "\(app.scriptName)"
            set s to player state as string
            if s is "stopped" then return "stopped"
            set t to current track
            return s & "||" & (name of t) & "||" & (artist of t) & "||" & (album of t) & "||" & (duration of t) & "||" & (player position) & "||" & \(artwork)
          end tell
        end if
        """
    }

    nonisolated static func runScript(_ source: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", source]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
}

/// Thin wrapper over the private MediaRemote framework, loaded at runtime.
enum MediaRemote {
    private typealias GetInfo = @convention(c) (DispatchQueue, @escaping ([String: Any]?) -> Void) -> Void
    private typealias SendCommand = @convention(c) (Int32, CFDictionary?) -> Bool

    nonisolated(unsafe) private static let bundle: CFBundle? = CFBundleCreate(
        kCFAllocatorDefault, NSURL(fileURLWithPath: "/System/Library/PrivateFrameworks/MediaRemote.framework")
    )

    private static func function<T>(_ name: String, as type: T.Type) -> T? {
        guard let bundle, let pointer = CFBundleGetFunctionPointerForName(bundle, name as CFString) else { return nil }
        return unsafeBitCast(pointer, to: type)
    }

    static func nowPlayingInfo() async -> [String: Any]? {
        guard let getInfo = function("MRMediaRemoteGetNowPlayingInfo", as: GetInfo.self) else { return nil }
        let box: InfoBox = await withCheckedContinuation { continuation in
            let resumed = OnceFlag()
            getInfo(DispatchQueue.global()) { info in
                if resumed.claim() { continuation.resume(returning: InfoBox(info)) }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 1) {
                if resumed.claim() { continuation.resume(returning: InfoBox(nil)) }
            }
        }
        return box.info
    }

    static func send(_ command: MediaCommand) {
        _ = function("MRMediaRemoteSendCommand", as: SendCommand.self)?(command.mediaRemoteCode, nil)
    }
}

private struct InfoBox: @unchecked Sendable {
    let info: [String: Any]?
    init(_ info: [String: Any]?) { self.info = info }
}

private final class OnceFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false
    func claim() -> Bool { lock.withLock { if done { return false }; done = true; return true } }
}
