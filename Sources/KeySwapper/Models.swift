import Foundation

struct KeyMapping: Codable, Hashable, Identifiable {
    var src: UInt64
    var dst: UInt64
    var id: UInt64 { src }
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

struct Profile: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var target: DeviceTarget = .allKeyboards
    var enabled = true
    /// The macOS keyboard layout whose characters are printed on the keys.
    var layoutID = LayoutCatalog.fallbackID
    var shape = KeyboardShape()
    var mappings: [KeyMapping] = []
    /// Keys the drawn layout lacks that the user added to assign them.
    var addedKeys: [UInt64] = []

    /// New profiles start disabled so they can be edited before they take effect.
    init(name: String) {
        self.name = name
        enabled = false
    }

    private enum LegacyKeys: String, CodingKey {
        case layout
    }

    /// Tolerates files saved by older versions, which lack newer fields.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        target = try c.decodeIfPresent(DeviceTarget.self, forKey: .target) ?? .allKeyboards
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        if let layoutID = try c.decodeIfPresent(String.self, forKey: .layoutID) {
            self.layoutID = layoutID
            shape = try c.decodeIfPresent(KeyboardShape.self, forKey: .shape) ?? KeyboardShape()
        } else {
            let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            (layoutID, shape) = Self.migrated(try legacy.decodeIfPresent(String.self, forKey: .layout))
        }
        mappings = try c.decodeIfPresent([KeyMapping].self, forKey: .mappings) ?? []
        addedKeys = try c.decodeIfPresent([UInt64].self, forKey: .addedKeys) ?? []
    }

    /// Sets `src` to produce `dst`, replacing any existing mapping for `src`. Mapping a key to itself removes it.
    mutating func setMapping(_ src: UInt64, _ dst: UInt64) {
        mappings.removeAll { $0.src == src }
        if src != dst { mappings.append(KeyMapping(src: src, dst: dst)) }
    }

    /// Makes `a` and `b` type each other. A key already swapped with a third one is first
    /// released from that swap, so its old partner goes back to typing itself.
    mutating func swapKeys(_ a: UInt64, _ b: UInt64) {
        for key in [a, b] {
            if let partner = mappings.first(where: { $0.src == key })?.dst,
               mappings.contains(KeyMapping(src: partner, dst: key)) {
                removeMapping(partner)
            }
        }
        setMapping(a, b)
        setMapping(b, a)
    }

    mutating func removeMapping(_ src: UInt64) {
        mappings.removeAll { $0.src == src }
    }

    /// Added keys plus any undrawn key a mapping uses, so every mapped key stays visible.
    var visibleAddedKeys: [UInt64] {
        let drawn = KeyboardLayout.drawnUsages(for: shape)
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

    /// The macOS layout and shape for a layout saved by versions with four built-in layouts.
    /// macOS has no Portuguese PC layout, so `pt_PT` uses the Apple one on a PC keyboard.
    static func migrated(_ legacyLayout: String?) -> (layoutID: String, shape: KeyboardShape) {
        switch legacyLayout {
        case "en_UK", "iso": return ("com.apple.keylayout.British-PC", KeyboardShape(iso: true, apple: false))
        case "pt_PT": return ("com.apple.keylayout.Portuguese", KeyboardShape(iso: true, apple: false))
        case "pt_PT_apple": return ("com.apple.keylayout.Portuguese", KeyboardShape(iso: true, apple: true))
        default: return (LayoutCatalog.fallbackID, KeyboardShape())
        }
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
