import Testing
@testable import AtticShelfCore

/// Reads the real machine: only checks the values are plausible.
@Suite struct SystemReadersSmokeTests {
    @Test func readersReturnPlausibleValues() throws {
        let memory = try #require(MemoryReader.read())
        #expect(memory.used > 0 && memory.used < memory.total)
        let disk = try #require(DiskReader.read())
        #expect(disk.free < disk.total)
        #expect(CPUSampler.readTicks() != nil)
        let net = try #require(NetworkSampler.readCounters())
        print("SMOKE memory used GB:", Double(memory.used) / 1_073_741_824, "total:", Double(memory.total) / 1_073_741_824, "interfaces:", net.count)
    }
}
