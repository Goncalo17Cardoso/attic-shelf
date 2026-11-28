import Darwin

public struct NetCounters: Equatable, Sendable {
    public let received: UInt64
    public let sent: UInt64

    public init(received: UInt64, sent: UInt64) {
        self.received = received
        self.sent = sent
    }
}

public enum NetworkSampler {
    /// Bytes per second between two samples. Counter resets and a zero interval give 0.
    public static func rates(previous: NetCounters, current: NetCounters, interval: Double) -> (down: Double, up: Double) {
        guard interval > 0 else { return (0, 0) }
        let down = current.received >= previous.received ? Double(current.received - previous.received) / interval : 0
        let up = current.sent >= previous.sent ? Double(current.sent - previous.sent) / interval : 0
        return (down, up)
    }

    /// 64-bit byte counters summed over every interface that is up, except loopback.
    /// Uses `NET_RT_IFLIST2` because `getifaddrs` only has 32-bit counters, which wrap at 4 GB.
    public static func readCounters() -> NetCounters? {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var length = 0
        guard sysctl(&mib, UInt32(mib.count), nil, &length, nil, 0) == 0, length > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: length)
        guard sysctl(&mib, UInt32(mib.count), &buffer, &length, nil, 0) == 0 else { return nil }

        var received: UInt64 = 0
        var sent: UInt64 = 0
        buffer.withUnsafeBytes { raw in
            var offset = 0
            while offset + MemoryLayout<if_msghdr>.size <= length {
                let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
                if Int32(header.ifm_type) == RTM_IFINFO2 {
                    let message = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    let isUp = message.ifm_flags & IFF_UP != 0
                    let isLoopback = message.ifm_flags & IFF_LOOPBACK != 0
                    if isUp && !isLoopback {
                        received &+= message.ifm_data.ifi_ibytes
                        sent &+= message.ifm_data.ifi_obytes
                    }
                }
                guard header.ifm_msglen > 0 else { break }
                offset += Int(header.ifm_msglen)
            }
        }
        return NetCounters(received: received, sent: sent)
    }
}
