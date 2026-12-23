import Carbon
import Foundation

struct KeyMapping: Codable, Hashable, Identifiable {
    var src: UInt64
    var dst: UInt64
    var id: UInt64 { src }
}

enum KeyboardLayoutKind: String, Codable, CaseIterable, Identifiable {
    case enUS = "en_US"
    case enUK = "en_UK"
    case ptPT = "pt_PT"
    case ptPTApple = "pt_PT_apple"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .enUS: return "English (US)"
        case .enUK: return "English (UK)"
        case .ptPT: return "Português (PT)"
        case .ptPTApple: return "Português (PT, Apple)"
        }
    }

    /// ISO keyboards have the extra key next to Left Shift and the tall Return key.
    var isISO: Bool { self != .enUS }

    /// Apple keyboards: § top-left, ⌃⌥⌘ modifier order and fn.
    var isApple: Bool { self == .ptPTApple }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        switch raw {
        // Values saved before locale layouts existed.
        case "ansi": self = .enUS
        case "iso": self = .enUK
        default: self = KeyboardLayoutKind(rawValue: raw) ?? .enUS
        }
    }
}

/// A saved reference to a keyboard. Identity is vendor + product ID; the name is only for display.
struct DeviceRef: Codable, Hashable {
    var vendorID: Int
    var productID: Int
    var name: String

    static func == (a: DeviceRef, b: DeviceRef) -> Bool {
        a.vendorID == b.vendorID && a.productID == b.productID
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(vendorID)
        hasher.combine(productID)
    }

    var idString: String { String(format: "%04X:%04X", vendorID, productID) }
}

enum DeviceTarget: Codable, Hashable {
    case allKeyboards
    case device(DeviceRef)
}

/// The macOS input source the user types with; it decides what a remapped key produces.
enum InputSource: String, Codable, CaseIterable, Identifiable {
    case us, british, portuguese

    var id: String { rawValue }

    var title: String {
        switch self {
        case .us: return "U.S."
        case .british: return "British"
        case .portuguese: return "Portuguese"
        }
    }

    /// The input source currently selected in macOS, if it is one we know.
    static var current: InputSource? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyInputSourceID)
        else { return nil }
        switch Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String {
        case "com.apple.keylayout.US": return .us
        case "com.apple.keylayout.British": return .british
        case "com.apple.keylayout.Portuguese": return .portuguese
        default: return nil
        }
    }
}

struct Profile: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var target: DeviceTarget = .allKeyboards
    var enabled = true
    var layout: KeyboardLayoutKind = .enUS
    var typingAs: InputSource = .us
    var mappings: [KeyMapping] = []
    /// Keys the drawn layout lacks that the user added to assign them.
    var addedKeys: [UInt64] = []

    /// New profiles start disabled so they can be edited before they take effect.
    init(name: String) {
        self.name = name
        enabled = false
        typingAs = InputSource.current ?? .us
    }

    /// Tolerates files saved by older versions, which lack newer fields.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        target = try c.decodeIfPresent(DeviceTarget.self, forKey: .target) ?? .allKeyboards
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        layout = try c.decodeIfPresent(KeyboardLayoutKind.self, forKey: .layout) ?? .enUS
        typingAs = try c.decodeIfPresent(InputSource.self, forKey: .typingAs) ?? .us
        mappings = try c.decodeIfPresent([KeyMapping].self, forKey: .mappings) ?? []
        addedKeys = try c.decodeIfPresent([UInt64].self, forKey: .addedKeys) ?? []
    }

    /// Sets `src` to produce `dst`, replacing any existing mapping for `src`. Mapping a key to itself removes it.
    mutating func setMapping(_ src: UInt64, _ dst: UInt64) {
        mappings.removeAll { $0.src == src }
        if src != dst { mappings.append(KeyMapping(src: src, dst: dst)) }
    }

    mutating func removeMapping(_ src: UInt64) {
        mappings.removeAll { $0.src == src }
    }

    /// Added keys plus any undrawn key a mapping uses, so every mapped key stays visible.
    var visibleAddedKeys: [UInt64] {
        let drawn = KeyboardLayout.drawnUsages(for: layout)
        var keys = addedKeys.filter { !drawn.contains($0) }
        for usage in mappings.flatMap({ [$0.src, $0.dst] }) where !drawn.contains(usage) && !keys.contains(usage) {
            keys.append(usage)
        }
        return keys
    }

    /// Removes an added key along with any mapping that uses it.
    mutating func removeAddedKey(_ usage: UInt64) {
        addedKeys.removeAll { $0 == usage }
        mappings.removeAll { $0.src == usage || $0.dst == usage }
    }
}

extension Profile {
    struct Template: Identifiable {
        let name: String
        let mappings: [(UInt64, UInt64)]
        var id: String { name }
    }

    static let templates: [Template] = {
        let k = HIDKeys.kb
        return [
            Template(name: "Empty", mappings: []),
            Template(name: "Windows Keyboard (swap ⌘/⌥)", mappings: [
                (k(0xE2), k(0xE3)), (k(0xE3), k(0xE2)),
                (k(0xE6), k(0xE7)), (k(0xE7), k(0xE6)),
            ]),
            Template(name: "Caps Lock → Escape", mappings: [(k(0x39), k(0x29))]),
            Template(name: "Caps Lock ↔ Escape", mappings: [(k(0x39), k(0x29)), (k(0x29), k(0x39))]),
        ]
    }()

    init(template: Template) {
        self.init(name: template.name == "Empty" ? "New Mapping" : template.name)
        for (src, dst) in template.mappings { setMapping(src, dst) }
    }
}

struct KeyboardDevice: Identifiable, Hashable {
    let vendorID: Int
    let productID: Int
    let name: String
    let transport: String?
    let builtIn: Bool

    var ref: DeviceRef { DeviceRef(vendorID: vendorID, productID: productID, name: name) }
    var id: String { ref.idString }
}
