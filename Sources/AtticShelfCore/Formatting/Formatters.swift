import Foundation

/// Compact, Portuguese-formatted numbers for the panel.
public enum Formatters {
    private static let units = ["B", "KB", "MB", "GB", "TB"]

    /// Bytes with base 1024. B and KB are whole numbers; MB and above keep one decimal.
    public static func bytes(_ value: UInt64) -> String {
        format(Double(value))
    }

    /// A transfer rate, e.g. "340 KB/s".
    public static func rate(_ bytesPerSecond: Double) -> String {
        format(max(0, bytesPerSecond)) + "/s"
    }

    /// A rounded percentage clamped to 0...100, e.g. "42%".
    public static func percent(_ value: Double) -> String {
        let clamped = min(100, max(0, value.isFinite ? value : 0))
        return "\(Int(clamped.rounded()))%"
    }

    private static func format(_ value: Double) -> String {
        var amount = value
        var index = 0
        while amount >= 1024, index < units.count - 1 {
            amount /= 1024
            index += 1
        }
        if index < 2 {
            return "\(Int(amount.rounded())) \(units[index])"
        }
        let text = String(format: "%.1f", amount).replacingOccurrences(of: ".", with: ",")
        return "\(text) \(units[index])"
    }
}
