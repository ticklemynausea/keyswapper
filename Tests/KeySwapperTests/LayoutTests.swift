import Testing
@testable import KeySwapper

/// Legends now come from macOS's layouts; these tables were hand-written for the built-in layouts
/// they replaced, and macOS must still produce them.
@MainActor
struct LayoutTests {
    private typealias Table = [UInt64: (String, String?)]

    private static let pcUS: Table = [
        0x35: ("`", "~"), 0x1E: ("1", "!"), 0x1F: ("2", "@"), 0x20: ("3", "#"), 0x21: ("4", "$"),
        0x22: ("5", "%"), 0x23: ("6", "^"), 0x24: ("7", "&"), 0x25: ("8", "*"), 0x26: ("9", "("),
        0x27: ("0", ")"), 0x2D: ("-", "_"), 0x2E: ("=", "+"), 0x2F: ("[", "{"), 0x30: ("]", "}"),
        0x31: ("\\", "|"), 0x33: (";", ":"), 0x34: ("'", "\""), 0x36: (",", "<"), 0x37: (".", ">"),
        0x38: ("/", "?"),
    ]

    private static let pcUK: Table = pcUS.merging([
        0x35: ("`", "¬"), 0x1F: ("2", "\""), 0x20: ("3", "£"), 0x32: ("#", "~"), 0x34: ("'", "@"),
        0x64: ("\\", "|"),
    ]) { _, new in new }.filter { $0.key != 0x31 }

    private static let applePT: Table = [
        0x64: ("§", "±"), 0x1E: ("1", "!"), 0x1F: ("2", "\""), 0x20: ("3", "#"), 0x21: ("4", "$"),
        0x22: ("5", "%"), 0x23: ("6", "&"), 0x24: ("7", "/"), 0x25: ("8", "("), 0x26: ("9", ")"),
        0x27: ("0", "="), 0x2D: ("'", "?"), 0x2E: ("+", "*"), 0x2F: ("º", "ª"), 0x30: ("´", "`"),
        0x33: ("ç", "Ç"), 0x34: ("~", "^"), 0x32: ("\\", "|"), 0x35: ("<", ">"), 0x36: (",", ";"),
        0x37: (".", ":"), 0x38: ("-", "_"),
    ]

    private static let macUS: Table = pcUS.merging([0x64: ("§", "±"), 0x32: ("\\", "|")]) { _, new in new }

    private func expect(_ table: Table, layoutID: String, shape: KeyboardShape) {
        for (usage, (base, shifted)) in table {
            let legend = LayoutCatalog.shared.legend(for: HIDKeys.kb(usage), layoutID: layoutID, shape: shape)
            #expect(legend.base == base && legend.shifted == shifted,
                    "\(layoutID) 0x\(String(usage, radix: 16)): \(legend.text), expected \(base) \(shifted ?? "")")
        }
    }

    @Test func usOnPCANSI() {
        expect(Self.pcUS, layoutID: "com.apple.keylayout.US", shape: KeyboardShape(iso: false, apple: false))
    }

    @Test func usOnAppleISO() {
        expect(Self.macUS, layoutID: "com.apple.keylayout.US", shape: KeyboardShape(iso: true, apple: true))
    }

    @Test func britishPCOnPCISO() {
        expect(Self.pcUK, layoutID: "com.apple.keylayout.British-PC", shape: KeyboardShape(iso: true, apple: false))
    }

    @Test func portugueseOnAppleISO() {
        expect(Self.applePT, layoutID: "com.apple.keylayout.Portuguese", shape: KeyboardShape(iso: true, apple: true))
    }

    @Test func lettersShowTheCapitalOnly() {
        let shape = KeyboardShape(iso: true, apple: false)
        let legend = LayoutCatalog.shared.legend(for: HIDKeys.kb(0x04), layoutID: "com.apple.keylayout.French", shape: shape)
        #expect(legend.base == "Q" && legend.shifted == nil)  // AZERTY: Q where QWERTY has A
    }

    @Test func unknownLayoutsFallBackToUS() {
        let legend = LayoutCatalog.shared.legend(for: HIDKeys.kb(0x1F), layoutID: "com.example.missing", shape: KeyboardShape())
        #expect(legend.base == "2" && legend.shifted == "@")
    }

    @Test func modifierLabelsFollowTheShape() {
        let catalog = LayoutCatalog.shared
        #expect(catalog.legend(for: HIDKeys.kb(0xE3), layoutID: LayoutCatalog.fallbackID, shape: KeyboardShape(iso: false, apple: true)).base == "⌘ cmd")
        #expect(catalog.legend(for: HIDKeys.kb(0xE6), layoutID: LayoutCatalog.fallbackID, shape: KeyboardShape(iso: true, apple: false)).base == "alt gr")
    }
}
