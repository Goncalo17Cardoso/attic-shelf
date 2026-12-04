import Foundation
import Testing
@testable import AtticShelfCore

@Suite struct NowPlayingParsingTests {
    @Test func spotifyOutput() throws {
        let output = "playing||Blinding Lights||The Weeknd||After Hours||200040||63.5||https://i.scdn.co/image/abc\n"
        let item = try #require(NowPlaying.parseScript(output, app: .spotify))
        #expect(item.title == "Blinding Lights")
        #expect(item.artist == "The Weeknd")
        #expect(item.isPlaying)
        #expect(item.duration == 200.04)
        #expect(item.elapsed == 63.5)
        #expect(item.artworkURL == URL(string: "https://i.scdn.co/image/abc"))
        #expect(item.app == .spotify)
    }

    @Test func musicOutputUsesSecondsAndNoArtwork() throws {
        let output = "paused||Song||Artist||Album||245.3||12,5||"
        let item = try #require(NowPlaying.parseScript(output, app: .music))
        #expect(!item.isPlaying)
        #expect(item.duration == 245.3)
        #expect(item.elapsed == 12.5)
        #expect(item.artworkURL == nil)
    }

    @Test func stoppedOrEmptyIsNil() {
        #expect(NowPlaying.parseScript("stopped||||||||||||", app: .music) == nil)
        #expect(NowPlaying.parseScript("", app: .spotify) == nil)
    }

    @Test func progressIsClamped() {
        let item = NowPlaying(title: "t", artist: "a", album: "", isPlaying: true, duration: 100, elapsed: 150, artworkURL: nil, app: .music)
        #expect(item.progress == 1)
        #expect(NowPlaying(title: "t", artist: "a", album: "", isPlaying: true, duration: 0, elapsed: 5, artworkURL: nil, app: .music).progress == 0)
    }

    @Test func mediaRemoteDictionary() throws {
        let info: [String: Any] = [
            "kMRMediaRemoteNowPlayingInfoTitle": "T",
            "kMRMediaRemoteNowPlayingInfoArtist": "A",
            "kMRMediaRemoteNowPlayingInfoAlbum": "Al",
            "kMRMediaRemoteNowPlayingInfoDuration": 180.0,
            "kMRMediaRemoteNowPlayingInfoElapsedTime": 30.0,
            "kMRMediaRemoteNowPlayingInfoPlaybackRate": 1.0,
        ]
        let item = try #require(NowPlaying.parseMediaRemote(info))
        #expect(item.title == "T" && item.isPlaying && item.duration == 180 && item.app == .system)
        #expect(NowPlaying.parseMediaRemote([:]) == nil)
    }
}

@Suite struct MediaRoutingTests {
    @Test func spotifyIsControlledDirectlyWhenOpen() {
        #expect(MediaRouting.target(for: .system, running: ["com.spotify.client"]) == .spotify)
        #expect(MediaRouting.target(for: .spotify, running: ["com.spotify.client"]) == .spotify)
    }

    @Test func musicWhenItIsTheSource() {
        #expect(MediaRouting.target(for: .music, running: ["com.apple.Music", "com.spotify.client"]) == .music)
    }

    @Test func systemWhenNoSupportedAppIsOpen() {
        #expect(MediaRouting.target(for: .system, running: []) == .system)
        #expect(MediaRouting.target(for: nil, running: []) == .system)
    }

    @Test func idleSpotifyStillShowsControls() {
        let idle = NowPlaying.idle(.spotify)
        #expect(idle.title == "Spotify")
        #expect(!idle.isPlaying)
        #expect(NowPlaying.parseScript("stopped", app: .spotify) == nil)
    }
}
