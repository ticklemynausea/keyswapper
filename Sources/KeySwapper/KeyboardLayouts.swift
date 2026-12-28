import Carbon
import Foundation

/// The physical shape of a keyboard, which decides how it is drawn and which keys sit where.
struct KeyboardShape: Codable, Hashable {
    /// ISO keyboards have the extra key next to Left Shift and the tall Return key.
    var iso = false
    /// Apple keyboards: § top-left on ISO, ⌃⌥⌘ modifier order and fn.
    var apple = false
}

/// A keyboard layout installed in macOS (an input source of the keyboard layout type).
struct LayoutInfo: Identifiable, Hashable {
    let id: String
    let name: String
    let language: String
}

/// macOS's keyboard layouts, which ones are enabled and selected, and what each key types with them.
/// Text Input Sources must be used on the main thread.
@MainActor
final class LayoutCatalog: ObservableObject {
    static let shared = LayoutCatalog()

    nonisolated static let fallbackID = "com.apple.keylayout.US"

    let layouts: [LayoutInfo]
    /// All layouts grouped by language, both sorted by name.
    let groups: [(language: String, layouts: [LayoutInfo])]
    @Published private(set) var enabledIDs: [String] = []
    @Published private(set) var currentID = LayoutCatalog.fallbackID

    private let byID: [String: LayoutInfo]
    private var keyLayoutData: [String: CFData] = [:]
    private var legendCache: [LegendKey: KeyLegend] = [:]

    private struct LegendKey: Hashable {
        let layoutID: String
        let shape: KeyboardShape
        let usage: UInt64
    }

    private init() {
        let sources = Self.keyboardLayouts(includeAllInstalled: true)
        layouts = sources.compactMap(Self.info)
        byID = Dictionary(layouts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        groups = Dictionary(grouping: layouts, by: \.language)
            .map { (language: $0.key, layouts: $0.value.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) }
            .sorted { $0.language.localizedStandardCompare($1.language) == .orderedAscending }
        refreshEnabled()
        refreshCurrent()

        let center = DistributedNotificationCenter.default()
        center.addObserver(forName: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
                           object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshCurrent() }
        }
        center.addObserver(forName: Notification.Name(kTISNotifyEnabledKeyboardInputSourcesChanged as String),
                           object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshEnabled() }
        }
    }

    func name(for id: String) -> String {
        byID[id]?.name ?? id.components(separatedBy: ".").last ?? id
    }

    /// U.S.-style layouts are usually sold on ANSI keyboards, most others on ISO ones.
    func defaultISO(for id: String) -> Bool {
        let ansi = ["US", "ABC", "USInternational-PC", "USExtended", "Colemak"]
        let suffix = id.components(separatedBy: ".").last ?? id
        return !(ansi.contains(suffix) || suffix.hasPrefix("Dvorak"))
    }

    /// What the key at this physical position shows with this layout: the characters it types
    /// unshifted and shifted, or its usual label for keys that type no character.
    func legend(for usage: UInt64, layoutID: String, shape: KeyboardShape) -> KeyLegend {
        let key = LegendKey(layoutID: layoutID, shape: shape, usage: usage)
        if let cached = legendCache[key] { return cached }
        let legend = translatedLegend(usage, layoutID: layoutID, shape: shape)
            ?? KeyLegends.label(for: usage, shape: shape)
        legendCache[key] = legend
        return legend
    }

    private func translatedLegend(_ usage: UInt64, layoutID: String, shape: KeyboardShape) -> KeyLegend? {
        guard let virtualKey = VirtualKeys.code(for: usage, shape: shape),
              let data = layoutData(layoutID) ?? layoutData(Self.fallbackID),
              let base = Self.translate(virtualKey, shift: false, data: data),
              let shifted = Self.translate(virtualKey, shift: true, data: data)
        else { return nil }
        // Letter keys are printed with the capital letter only.
        if (HIDKeys.kb(0x04)...HIDKeys.kb(0x1D)).contains(usage), base.uppercased() == shifted {
            return KeyLegend(base: shifted, shifted: nil)
        }
        return KeyLegend(base: base, shifted: shifted == base ? nil : shifted)
    }

    private func layoutData(_ id: String) -> CFData? {
        if let data = keyLayoutData[id] { return data }
        let filter = [kTISPropertyInputSourceID as String: id] as CFDictionary
        guard let source = (TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource])?.first,
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue()
        keyLayoutData[id] = data
        return data
    }

    /// The printable characters a virtual key types; dead keys give their accent instead of waiting.
    private static func translate(_ virtualKey: UInt16, shift: Bool, data: CFData) -> String? {
        guard let bytes = CFDataGetBytePtr(data) else { return nil }
        let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
        var deadKeyState: UInt32 = 0
        var length = 0
        var chars = [UniChar](repeating: 0, count: 4)
        let modifiers = shift ? UInt32(shiftKey >> 8) : 0
        let status = UCKeyTranslate(layout, virtualKey, UInt16(kUCKeyActionDisplay), modifiers, UInt32(LMGetKbdType()),
                                    OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeyState, chars.count, &length, &chars)
        guard status == noErr, length > 0 else { return nil }
        let text = String(utf16CodeUnits: chars, count: length)
        guard !text.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) || $0 == " " })
        else { return nil }
        return text
    }

    private func refreshEnabled() {
        enabledIDs = Self.keyboardLayouts(includeAllInstalled: false).compactMap { Self.string($0, kTISPropertyInputSourceID) }
    }

    private func refreshCurrent() {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let id = Self.string(source, kTISPropertyInputSourceID)
        else { return }
        currentID = id
    }

    private static func keyboardLayouts(includeAllInstalled: Bool) -> [TISInputSource] {
        let filter = [kTISPropertyInputSourceType as String: kTISTypeKeyboardLayout as String] as CFDictionary
        return (TISCreateInputSourceList(filter, includeAllInstalled)?.takeRetainedValue() as? [TISInputSource]) ?? []
    }

    private static func info(_ source: TISInputSource) -> LayoutInfo? {
        guard let id = string(source, kTISPropertyInputSourceID),
              let name = string(source, kTISPropertyLocalizedName)
        else { return nil }
        let code = (property(source, kTISPropertyInputSourceLanguages) as? [String])?.first
        let language = code.flatMap { Locale.current.localizedString(forLanguageCode: $0) } ?? "Other"
        return LayoutInfo(id: id, name: name, language: language)
    }

    private static func property(_ source: TISInputSource, _ key: CFString) -> AnyObject? {
        TISGetInputSourceProperty(source, key).map { Unmanaged<AnyObject>.fromOpaque($0).takeUnretainedValue() }
    }

    private static func string(_ source: TISInputSource, _ key: CFString) -> String? {
        property(source, key) as? String
    }
}

/// HID usages of character keys and the macOS virtual key codes their layouts are defined by.
private enum VirtualKeys {
    private static let codes: [UInt64: UInt16] = [
        0x04: 0x00, 0x05: 0x0B, 0x06: 0x08, 0x07: 0x02, 0x08: 0x0E, 0x09: 0x03, 0x0A: 0x05, 0x0B: 0x04,
        0x0C: 0x22, 0x0D: 0x26, 0x0E: 0x28, 0x0F: 0x25, 0x10: 0x2E, 0x11: 0x2D, 0x12: 0x1F, 0x13: 0x23,
        0x14: 0x0C, 0x15: 0x0F, 0x16: 0x01, 0x17: 0x11, 0x18: 0x20, 0x19: 0x09, 0x1A: 0x0D, 0x1B: 0x07,
        0x1C: 0x10, 0x1D: 0x06,
        0x1E: 0x12, 0x1F: 0x13, 0x20: 0x14, 0x21: 0x15, 0x22: 0x17, 0x23: 0x16, 0x24: 0x1A, 0x25: 0x1C,
        0x26: 0x19, 0x27: 0x1D,
        0x2D: 0x1B, 0x2E: 0x18, 0x2F: 0x21, 0x30: 0x1E, 0x31: 0x2A, 0x32: 0x2A, 0x33: 0x29, 0x34: 0x27,
        0x36: 0x2B, 0x37: 0x2F, 0x38: 0x2C,
    ]

    /// The top-left key and the key beside Left Shift are looked up by position: on ISO keyboards
    /// macOS treats the top-left key as § (ISO Section) and the other as ` (Grave), on ANSI the
    /// top-left key is `. Apple ISO keyboards report those positions with each other's usages.
    static func code(for usage: UInt64, shape: KeyboardShape) -> UInt16? {
        guard usage >> 32 == 0x7 else { return nil }
        let page7 = usage & 0xFFFF_FFFF
        let topLeft: UInt64 = shape.apple ? 0x64 : 0x35
        switch page7 {
        case 0x35, 0x64:
            let isTopLeft = page7 == topLeft
            return shape.iso == isTopLeft ? 0x0A : 0x32
        default:
            return codes[page7]
        }
    }
}
