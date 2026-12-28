import Foundation

/// What is printed on a keycap: the base character and, optionally, the shifted one.
struct KeyLegend {
    let base: String
    let shifted: String?

    var text: String { shifted.map { "\(base) \($0)" } ?? base }
}

/// Labels for keys that type no character, which depend on the keyboard's shape rather than its layout.
enum KeyLegends {
    private static let appleModifiers: [UInt64: String] = [
        0xE0: "⌃ control", 0xE2: "⌥ option", 0xE3: "⌘ cmd",
        0xE4: "⌃ control", 0xE6: "⌥ option", 0xE7: "⌘ cmd",
    ]

    static func label(for usage: UInt64, shape: KeyboardShape) -> KeyLegend {
        let page7 = usage >> 32 == 0x7 ? usage & 0xFFFF_FFFF : nil
        if shape.apple, let page7, let label = appleModifiers[page7] {
            return KeyLegend(base: label, shifted: nil)
        }
        // PC ISO keyboards label Right Alt as AltGr, which types the third character on many keys.
        if !shape.apple, shape.iso, page7 == 0xE6 {
            return KeyLegend(base: "alt gr", shifted: nil)
        }
        return KeyLegend(base: HIDKeys.key(usage).label, shifted: nil)
    }
}
