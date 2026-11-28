import Testing
@testable import AtticShelfCore

@Suite struct SystemMathTests {
    @Test func cpuUsage() {
        let previous = CPUTicks(user: 100, system: 50, idle: 850, nice: 0)
        let current = CPUTicks(user: 200, system: 100, idle: 1650, nice: 0)
        #expect(abs(CPUSampler.usage(previous: previous, current: current) - 15.789) < 0.01)
    }

    @Test func cpuIdenticalTicksIsZero() {
        let ticks = CPUTicks(user: 1, system: 1, idle: 1, nice: 0)
        #expect(CPUSampler.usage(previous: ticks, current: ticks) == 0)
    }

    @Test func cpuCounterResetIsZero() {
        let previous = CPUTicks(user: 500, system: 500, idle: 500, nice: 0)
        let current = CPUTicks(user: 10, system: 10, idle: 10, nice: 0)
        #expect(CPUSampler.usage(previous: previous, current: current) == 0)
    }

    @Test func networkRates() {
        let rates = NetworkSampler.rates(
            previous: NetCounters(received: 0, sent: 0),
            current: NetCounters(received: 1_048_576, sent: 0),
            interval: 2
        )
        #expect(rates.down == 524_288)
        #expect(rates.up == 0)
    }

    @Test func networkCounterResetIsZero() {
        let rates = NetworkSampler.rates(
            previous: NetCounters(received: 5000, sent: 5000),
            current: NetCounters(received: 10, sent: 10),
            interval: 2
        )
        #expect(rates.down == 0 && rates.up == 0)
    }

    @Test func networkZeroInterval() {
        let rates = NetworkSampler.rates(
            previous: NetCounters(received: 0, sent: 0),
            current: NetCounters(received: 100, sent: 100),
            interval: 0
        )
        #expect(rates.down == 0 && rates.up == 0)
    }
}

@Suite struct PerInterfaceRatesTests {
    @Test func interfaceComingBackUpDoesNotSpike() {
        let previous: [UInt32: NetCounters] = [1: NetCounters(received: 1_000, sent: 1_000)]
        let current: [UInt32: NetCounters] = [
            1: NetCounters(received: 3_000, sent: 1_000),
            7: NetCounters(received: 5_000_000_000, sent: 5_000_000_000),
        ]
        let rates = NetworkSampler.rates(previous: previous, current: current, interval: 2)
        #expect(rates.down == 1_000)
        #expect(rates.up == 0)
    }

    @Test func interfaceGoingDownKeepsOthers() {
        let previous: [UInt32: NetCounters] = [
            1: NetCounters(received: 1_000, sent: 0),
            7: NetCounters(received: 9_000, sent: 0),
        ]
        let current: [UInt32: NetCounters] = [1: NetCounters(received: 2_000, sent: 0)]
        #expect(NetworkSampler.rates(previous: previous, current: current, interval: 1).down == 1_000)
    }
}
