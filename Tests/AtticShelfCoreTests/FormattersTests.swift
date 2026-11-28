import Testing
@testable import AtticShelfCore

@Suite struct FormattersTests {
    @Test func bytes() {
        #expect(Formatters.bytes(1_288_490_189) == "1.2 GB")
        #expect(Formatters.bytes(0) == "0 B")
    }

    @Test func rate() {
        #expect(Formatters.rate(348_160) == "340 KB/s")
    }

    @Test func percent() {
        #expect(Formatters.percent(41.6) == "42%")
        #expect(Formatters.percent(130) == "100%")
        #expect(Formatters.percent(-3) == "0%")
    }
}
