import Foundation
import Observation

/// Samples CPU, memory, disk and network every 2 s, only while someone needs it.
@MainActor @Observable
public final class SystemStatsStore {
    public enum Reason: Hashable, Sendable { case panel, menuBar }

    public static let interval: TimeInterval = 2

    public private(set) var cpu: Double = 0
    public private(set) var memory: MemoryInfo?
    public private(set) var disk: DiskInfo?
    public private(set) var down: Double = 0
    public private(set) var up: Double = 0

    private var reasons: Set<Reason> = []
    private var loop: Task<Void, Never>?
    private var lastTicks: CPUTicks?
    private var lastNet: (counters: [UInt32: NetCounters], at: Date)?

    public init() {}

    public func setActive(_ active: Bool, reason: Reason = .panel) {
        if active { reasons.insert(reason) } else { reasons.remove(reason) }
        if reasons.isEmpty {
            loop?.cancel()
            loop = nil
        } else if loop == nil {
            loop = Task { [weak self] in
                while !Task.isCancelled {
                    self?.sample()
                    try? await Task.sleep(for: .seconds(Self.interval))
                }
            }
        }
    }

    private func sample() {
        if let ticks = CPUSampler.readTicks() {
            if let lastTicks { cpu = CPUSampler.usage(previous: lastTicks, current: ticks) }
            lastTicks = ticks
        }
        memory = MemoryReader.read()
        disk = DiskReader.read()
        if let counters = NetworkSampler.readCounters() {
            let now = Date()
            if let lastNet {
                (down, up) = NetworkSampler.rates(previous: lastNet.counters, current: counters, interval: now.timeIntervalSince(lastNet.at))
            }
            lastNet = (counters, now)
        }
    }
}
