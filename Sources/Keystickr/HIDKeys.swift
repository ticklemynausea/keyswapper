import Foundation

/// A key identified by its full HID usage (usage page << 32 | usage), the format
/// expected by `hidutil`'s UserKeyMapping.
/// Reference: https://developer.apple.com/library/archive/technotes/tn2450/_index.html
struct HIDKey: Identifiable, Hashable {
    let usage: UInt64
    let label: String
    let name: String
    var id: UInt64 { usage }
}

enum HIDKeys {
    /// Full usage for a key on the keyboard/keypad usage page (0x07).
    static func kb(_ usage: UInt64) -> UInt64 { 0x7_0000_0000 | usage }

    static let all: [HIDKey] = {
        var keys: [HIDKey] = []
        func add(_ usage: UInt64, _ label: String, _ name: String? = nil) {
            keys.append(HIDKey(usage: kb(usage), label: label, name: name ?? label))
        }

        for (i, c) in "ABCDEFGHIJKLMNOPQRSTUVWXYZ".enumerated() { add(0x04 + UInt64(i), String(c)) }
        for (i, c) in "1234567890".enumerated() { add(0x1E + UInt64(i), String(c)) }

        add(0x28, "⏎", "Return")
        add(0x29, "esc", "Escape")
        add(0x2A, "⌫", "Backspace")
        add(0x2B, "⇥", "Tab")
        add(0x2C, "space", "Space")
        add(0x2D, "-", "Minus")
        add(0x2E, "=", "Equals")
        add(0x2F, "[", "Left Bracket")
        add(0x30, "]", "Right Bracket")
        add(0x31, "\\", "Backslash")
        add(0x32, "#", "Non-US # (ISO, next to Return)")
        add(0x33, ";", "Semicolon")
        add(0x34, "'", "Quote")
        add(0x35, "`", "Grave Accent")
        add(0x36, ",", "Comma")
        add(0x37, ".", "Period")
        add(0x38, "/", "Slash")
        add(0x39, "⇪ caps", "Caps Lock")
        add(0x64, "ISO \\", "Non-US \\ (ISO, next to Left Shift)")

        for i in 0..<12 { add(0x3A + UInt64(i), "F\(i + 1)") }
        for i in 0..<12 { add(0x68 + UInt64(i), "F\(i + 13)") }

        add(0x46, "prt sc", "Print Screen")
        add(0x47, "scr lk", "Scroll Lock")
        add(0x48, "pause", "Pause")
        add(0x49, "ins", "Insert")
        add(0x4A, "home", "Home")
        add(0x4B, "pg up", "Page Up")
        add(0x4C, "del", "Forward Delete")
        add(0x4D, "end", "End")
        add(0x4E, "pg dn", "Page Down")
        add(0x4F, "→", "Right Arrow")
        add(0x50, "←", "Left Arrow")
        add(0x51, "↓", "Down Arrow")
        add(0x52, "↑", "Up Arrow")
        add(0x65, "menu", "Application / Menu")

        add(0xE0, "⌃ ctrl", "Left Control")
        add(0xE1, "⇧ shift", "Left Shift")
        add(0xE2, "⌥ alt", "Left Option / Alt")
        add(0xE3, "⌘ win", "Left Command / Windows")
        add(0xE4, "⌃ ctrl", "Right Control")
        add(0xE5, "⇧ shift", "Right Shift")
        add(0xE6, "⌥ alt", "Right Option / Alt")
        add(0xE7, "⌘ win", "Right Command / Windows")

        add(0x53, "num", "Keypad Num Lock")
        add(0x54, "/", "Keypad /")
        add(0x55, "*", "Keypad *")
        add(0x56, "-", "Keypad -")
        add(0x57, "+", "Keypad +")
        add(0x58, "⌤", "Keypad Enter")
        for i in 0..<9 { add(0x59 + UInt64(i), "\(i + 1)", "Keypad \(i + 1)") }
        add(0x62, "0", "Keypad 0")
        add(0x63, ".", "Keypad .")
        add(0x67, "=", "Keypad =")

        add(0x7F, "mute", "Mute")
        add(0x80, "vol+", "Volume Up")
        add(0x81, "vol-", "Volume Down")

        // Apple's fn key lives on the vendor-defined usage page.
        keys.append(HIDKey(usage: 0xFF_0000_0003, label: "fn", name: "fn (Apple)"))
        return keys
    }()

    static let byUsage: [UInt64: HIDKey] = Dictionary(all.map { ($0.usage, $0) }, uniquingKeysWith: { a, _ in a })

    static func key(_ usage: UInt64) -> HIDKey {
        byUsage[usage] ?? HIDKey(usage: usage, label: String(format: "0x%llX", usage), name: String(format: "Usage 0x%llX", usage))
    }
}
