import Foundation

/// A global keyboard shortcut: a virtual key code plus modifiers.
public struct Hotkey: Codable, Hashable, Sendable {
    public struct Modifiers: OptionSet, Codable, Hashable, Sendable {
        public let rawValue: UInt32
        public init(rawValue: UInt32) { self.rawValue = rawValue }

        public static let control = Modifiers(rawValue: 1 << 0)
        public static let option = Modifiers(rawValue: 1 << 1)
        public static let shift = Modifiers(rawValue: 1 << 2)
        public static let command = Modifiers(rawValue: 1 << 3)
    }

    public let keyCode: UInt32
    public let modifiers: Modifiers

    public init(keyCode: UInt32, modifiers: Modifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// Symbols in the standard macOS order, e.g. "⌃⌥←".
    public var display: String {
        var text = ""
        if modifiers.contains(.control) { text += "⌃" }
        if modifiers.contains(.option) { text += "⌥" }
        if modifiers.contains(.shift) { text += "⇧" }
        if modifiers.contains(.command) { text += "⌘" }
        return text + (Self.keyNames[keyCode] ?? "#\(keyCode)")
    }

    static let keyNames: [UInt32: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
        11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 31: "O", 32: "U",
        34: "I", 35: "P", 37: "L", 38: "J", 40: "K", 45: "N", 46: "M",
        18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9", 29: "0",
        36: "↩", 48: "⇥", 49: "Espaço", 51: "⌫", 53: "⎋",
        123: "←", 124: "→", 125: "↓", 126: "↑",
    ]
}

public enum HotkeyAction: String, CaseIterable, Codable, Sendable {
    case leftHalf, rightHalf, topHalf, bottomHalf
    case topLeft, topRight, bottomLeft, bottomRight
    case maximize, center, clipboard

    public static let defaults: [HotkeyAction: Hotkey] = {
        let mods: Hotkey.Modifiers = [.control, .option]
        let codes: [HotkeyAction: UInt32] = [
            .leftHalf: 123, .rightHalf: 124, .topHalf: 126, .bottomHalf: 125,
            .topLeft: 32, .topRight: 34, .bottomLeft: 38, .bottomRight: 40,
            .maximize: 36, .center: 8, .clipboard: 9,
        ]
        return codes.mapValues { Hotkey(keyCode: $0, modifiers: mods) }
    }()

    public var title: String {
        switch self {
        case .leftHalf: "Metade esquerda"
        case .rightHalf: "Metade direita"
        case .topHalf: "Metade de cima"
        case .bottomHalf: "Metade de baixo"
        case .topLeft: "Quarto superior esquerdo"
        case .topRight: "Quarto superior direito"
        case .bottomLeft: "Quarto inferior esquerdo"
        case .bottomRight: "Quarto inferior direito"
        case .maximize: "Maximizar"
        case .center: "Centrar"
        case .clipboard: "Histórico do clipboard"
        }
    }
}
