import Foundation
import IOKit
import IOKit.ps
import Observation

/// Keeps `state` current using IOKit power-source notifications (no polling).
/// `state` stays nil on Macs without a battery.
@MainActor @Observable
public final class BatteryMonitor {
    public private(set) var state: BatteryState?
    @ObservationIgnored private var source: CFRunLoopSource?

    public init() {}

    public func start() {
        guard source == nil else { return }
        read()
        let context = Unmanaged.passUnretained(self).toOpaque()
        let created = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let monitor = Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.read() }
        }, context)
        if let created = created?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), created, .defaultMode)
            source = created
        }
    }

    private func read() {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { state = nil; return }

        let battery = list.lazy
            .compactMap { IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] }
            .first { ($0[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType }
        guard let battery else { state = nil; return }
        state = BatteryState.from(powerSource: battery, smartBattery: Self.smartBattery())
    }

    private static func smartBattery() -> [String: Any]? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var properties: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS else { return nil }
        return properties?.takeRetainedValue() as? [String: Any]
    }
}
