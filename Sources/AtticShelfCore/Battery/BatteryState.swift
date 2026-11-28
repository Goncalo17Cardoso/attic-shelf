import IOKit.ps

public enum BatteryStatus: Equatable, Sendable {
    case charging, charged, onBattery
}

public struct BatteryState: Equatable, Sendable {
    public let percent: Int
    public let status: BatteryStatus
    /// Minutes to full when charging, to empty on battery; nil while macOS is calculating.
    public let minutesRemaining: Int?
    public let cycleCount: Int?
    public let healthPercent: Int?

    /// Builds the state from an IOPowerSources description and the
    /// optional `AppleSmartBattery` registry properties.
    public static func from(powerSource: [String: Any], smartBattery: [String: Any]?) -> BatteryState? {
        guard let current = powerSource[kIOPSCurrentCapacityKey] as? Int,
              let max = powerSource[kIOPSMaxCapacityKey] as? Int, max > 0
        else { return nil }

        let onAC = (powerSource[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
        let charging = (powerSource[kIOPSIsChargingKey] as? Bool) ?? false
        let status: BatteryStatus = charging ? .charging : (onAC ? .charged : .onBattery)

        let minutesKey = switch status {
        case .charging: kIOPSTimeToFullChargeKey
        case .onBattery: kIOPSTimeToEmptyKey
        case .charged: ""
        }
        let minutes = (powerSource[minutesKey] as? Int).flatMap { $0 > 0 ? $0 : nil }

        var health: Int?
        if let raw = smartBattery?["AppleRawMaxCapacity"] as? Int,
           let design = smartBattery?["DesignCapacity"] as? Int, design > 0 {
            health = min(100, Int((Double(raw) / Double(design) * 100).rounded()))
        }

        return BatteryState(
            percent: Int((Double(current) / Double(max) * 100).rounded()),
            status: status,
            minutesRemaining: minutes,
            cycleCount: smartBattery?["CycleCount"] as? Int,
            healthPercent: health
        )
    }
}
