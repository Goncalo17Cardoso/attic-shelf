import Foundation
import Testing
@testable import AtticShelfCore

@Suite struct ClaudeCredentialsTests {
    @Test func parsesTokenAndExpiry() throws {
        let json = #"{"claudeAiOauth":{"accessToken":"sk-ant-oat01-x","refreshToken":"r","expiresAt":1764340000000}}"#
        let credentials = try ClaudeCredentials.parse(Data(json.utf8))
        #expect(credentials.accessToken == "sk-ant-oat01-x")
        #expect(credentials.expiresAt == Date(timeIntervalSince1970: 1_764_340_000))
    }

    @Test func missingOAuthThrows() {
        #expect(throws: ClaudeCredentialsError.malformed) {
            try ClaudeCredentials.parse(Data(#"{"other":{}}"#.utf8))
        }
    }
}
