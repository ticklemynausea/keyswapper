import Foundation

/// What is printed on a keycap: the base character and, optionally, the shifted one.
struct KeyLegend {
    let base: String
    let shifted: String?

    var text: String { shifted.map { "\(base) \($0)" } ?? base }
}

private typealias LegendTable = [UInt64: (String, String?)]

private func lookup(_ table: LegendTable, _ usage: UInt64) -> KeyLegend {
    if usage >> 32 == 0x7, let (base, shifted) = table[usage & 0xFFFF_FFFF] {
        return KeyLegend(base: base, shifted: shifted)
    }
    return KeyLegend(base: HIDKeys.key(usage).label, shifted: nil)
}

extension KeyboardLayoutKind {
    /// What is printed on the key at this physical position (HID usage) for this keyboard.
    func legend(for usage: UInt64) -> KeyLegend {
        switch self {
        case .enUS: return lookup(Legends.pcUS, usage)
        case .enUK: return lookup(Legends.pcUK, usage)
        case .ptPT: return lookup(Legends.pcPT, usage)
        case .ptPTApple: return lookup(Legends.applePT, usage)
        }
    }
}

extension InputSource {
    /// What macOS types for this HID usage with this input source selected.
    func legend(for usage: UInt64) -> KeyLegend {
        switch self {
        case .us: return lookup(Legends.macUS, usage)
        case .british: return lookup(Legends.macBritish, usage)
        case .portuguese: return lookup(Legends.applePT, usage)
        }
    }
}

private enum Legends {
    static let pcUS: LegendTable = [
        0x35: ("`", "~"), 0x1E: ("1", "!"), 0x1F: ("2", "@"), 0x20: ("3", "#"), 0x21: ("4", "$"),
        0x22: ("5", "%"), 0x23: ("6", "^"), 0x24: ("7", "&"), 0x25: ("8", "*"), 0x26: ("9", "("),
        0x27: ("0", ")"), 0x2D: ("-", "_"), 0x2E: ("=", "+"), 0x2F: ("[", "{"), 0x30: ("]", "}"),
        0x31: ("\\", "|"), 0x33: (";", ":"), 0x34: ("'", "\""), 0x36: (",", "<"), 0x37: (".", ">"),
        0x38: ("/", "?"),
    ]

    static let pcUK: LegendTable = pcUS.merging([
        0x35: ("`", "¬"), 0x1F: ("2", "\""), 0x20: ("3", "£"), 0x32: ("#", "~"), 0x34: ("'", "@"),
        0x64: ("\\", "|"), 0xE6: ("alt gr", nil),
    ]) { _, new in new }

    static let pcPT: LegendTable = [
        0x35: ("\\", "|"), 0x1E: ("1", "!"), 0x1F: ("2", "\""), 0x20: ("3", "#"), 0x21: ("4", "$"),
        0x22: ("5", "%"), 0x23: ("6", "&"), 0x24: ("7", "/"), 0x25: ("8", "("), 0x26: ("9", ")"),
        0x27: ("0", "="), 0x2D: ("'", "?"), 0x2E: ("«", "»"), 0x2F: ("+", "*"), 0x30: ("´", "`"),
        0x32: ("~", "^"), 0x33: ("ç", "Ç"), 0x34: ("º", "ª"), 0x64: ("<", ">"), 0x36: (",", ";"),
        0x37: (".", ":"), 0x38: ("-", "_"), 0xE6: ("alt gr", nil),
    ]

    /// Apple ISO keyboards report § as 0x64 and the key next to Left Shift as 0x35.
    private static let appleModifiers: LegendTable = [
        0xE0: ("⌃ control", nil), 0xE2: ("⌥ option", nil), 0xE3: ("⌘ cmd", nil),
        0xE4: ("⌃ control", nil), 0xE6: ("⌥ option", nil), 0xE7: ("⌘ cmd", nil),
    ]

    static let applePT: LegendTable = appleModifiers.merging([
        0x64: ("§", "±"), 0x1E: ("1", "!"), 0x1F: ("2", "\""), 0x20: ("3", "#"), 0x21: ("4", "$"),
        0x22: ("5", "%"), 0x23: ("6", "&"), 0x24: ("7", "/"), 0x25: ("8", "("), 0x26: ("9", ")"),
        0x27: ("0", "="), 0x2D: ("'", "?"), 0x2E: ("+", "*"), 0x2F: ("º", "ª"), 0x30: ("´", "`"),
        0x33: ("ç", "Ç"), 0x34: ("~", "^"), 0x32: ("\\", "|"), 0x35: ("<", ">"), 0x36: (",", ";"),
        0x37: (".", ":"), 0x38: ("-", "_"),
    ]) { _, new in new }

    static let macUS: LegendTable = pcUS.merging(appleModifiers) { _, new in new }.merging([
        0x64: ("§", "±"), 0x32: ("\\", "|"),
    ]) { _, new in new }

    static let macBritish: LegendTable = macUS.merging([
        0x20: ("3", "£"),
    ]) { _, new in new }
}
