import Darwin
import Foundation

public struct MemoryInfo: Equatable, Sendable {
    public let used: UInt64
    public let total: UInt64
}

public enum MemoryReader {
    /// "Used" matches Activity Monitor: app memory + wired + compressed.
    public static func read() -> MemoryInfo? {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let page = UInt64(getpagesize())
        let app = UInt64(stats.internal_page_count) - min(UInt64(stats.internal_page_count), UInt64(stats.purgeable_count))
        let used = (app + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)) * page
        return MemoryInfo(used: used, total: ProcessInfo.processInfo.physicalMemory)
    }
}
