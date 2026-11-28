import Foundation

public struct DiskInfo: Equatable, Sendable {
    public let free: UInt64
    public let total: UInt64
}

public enum DiskReader {
    public static func read() -> DiskInfo? {
        let keys: Set<URLResourceKey> = [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]
        guard let values = try? URL(fileURLWithPath: "/").resourceValues(forKeys: keys),
              let free = values.volumeAvailableCapacityForImportantUsage,
              let total = values.volumeTotalCapacity
        else { return nil }
        return DiskInfo(free: UInt64(max(0, free)), total: UInt64(max(0, total)))
    }
}
