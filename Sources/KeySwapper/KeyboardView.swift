import SwiftUI

enum LayoutItem {
    case key(UInt64, CGFloat)
    case gap(CGFloat)
}

/// Tenkeyless keyboard layouts, widths in key units.
enum KeyboardLayout {
    private static func k(_ usage: UInt64, _ width: CGFloat = 1) -> LayoutItem { .key(HIDKeys.kb(usage), width) }
    private static func keys(_ usages: [UInt64]) -> [LayoutItem] { usages.map { k($0) } }

    static func rows(for shape: KeyboardShape) -> [[LayoutItem]] {
        let iso = shape.iso
        let apple = shape.apple
        // Apple ISO keyboards swap these two keys' usages relative to PC keyboards.
        let topLeft: UInt64 = apple ? 0x64 : 0x35
        let besideShift: UInt64 = apple ? 0x35 : 0x64

        var functionRow: [LayoutItem] = [k(0x29), .gap(1)]
        functionRow += keys([0x3A, 0x3B, 0x3C, 0x3D])
        functionRow.append(.gap(0.5))
        functionRow += keys([0x3E, 0x3F, 0x40, 0x41])
        functionRow.append(.gap(0.5))
        functionRow += keys([0x42, 0x43, 0x44, 0x45])
        functionRow.append(.gap(0.25))
        functionRow += keys([0x46, 0x47, 0x48])

        var numberRow: [LayoutItem] = keys([topLeft])
        numberRow += keys(Array(0x1E...0x27))
        numberRow += keys([0x2D, 0x2E])
        numberRow += [k(0x2A, 2), .gap(0.25)]
        numberRow += keys([0x49, 0x4A, 0x4B])

        var topRow: [LayoutItem] = [k(0x2B, 1.5)]
        topRow += keys([0x14, 0x1A, 0x08, 0x15, 0x17, 0x1C, 0x18, 0x0C, 0x12, 0x13, 0x2F, 0x30])
        topRow.append(iso ? k(0x28, 1.5) : k(0x31, 1.5))
        topRow.append(.gap(0.25))
        topRow += keys([0x4C, 0x4D, 0x4E])

        var homeRow: [LayoutItem] = [k(0x39, 1.75)]
        homeRow += keys([0x04, 0x16, 0x07, 0x09, 0x0A, 0x0B, 0x0D, 0x0E, 0x0F, 0x33, 0x34])
        homeRow += iso ? [k(0x32), k(0x28, 1.25)] : [k(0x28, 2.25)]

        var bottomRow: [LayoutItem] = iso ? [k(0xE1, 1.25), k(besideShift)] : [k(0xE1, 2.25)]
        bottomRow += keys([0x1D, 0x1B, 0x06, 0x19, 0x05, 0x11, 0x10, 0x36, 0x37, 0x38])
        bottomRow += [k(0xE5, 2.75), .gap(0.25), .gap(1), k(0x52)]

        var spaceRow: [LayoutItem]
        if apple {
            spaceRow = [.key(0xFF_0000_0003, 1.25), k(0xE0, 1.25), k(0xE2, 1.25), k(0xE3, 1.5), k(0x2C, 5.5)]
            spaceRow += [k(0xE7, 1.5), k(0xE6, 1.25), .gap(1.5), .gap(0.25)]
        } else {
            spaceRow = [k(0xE0, 1.25), k(0xE3, 1.25), k(0xE2, 1.25), k(0x2C, 6.25)]
            spaceRow += [k(0xE6, 1.25), k(0xE7, 1.25), k(0x65, 1.25), k(0xE4, 1.25), .gap(0.25)]
        }
        spaceRow += keys([0x50, 0x51, 0x4F])

        return [functionRow, numberRow, topRow, homeRow, bottomRow, spaceRow]
    }

    static func drawnUsages(for shape: KeyboardShape) -> Set<UInt64> {
        var drawn = Set<UInt64>()
        for row in rows(for: shape) {
            for case .key(let usage, _) in row { drawn.insert(usage) }
        }
        return drawn
    }

    /// Keys the drawn layout lacks, grouped for the Add Key menu.
    static func missingKeys(for shape: KeyboardShape) -> [(title: String, keys: [HIDKey])] {
        let drawn = drawnUsages(for: shape)
        let missing = HIDKeys.all.filter { !drawn.contains($0.usage) }
        let isFunctionKey: (HIDKey) -> Bool = { (HIDKeys.kb(0x68)...HIDKeys.kb(0x73)).contains($0.usage) }
        let isKeypad: (HIDKey) -> Bool = {
            (HIDKeys.kb(0x53)...HIDKeys.kb(0x63)).contains($0.usage) || $0.usage == HIDKeys.kb(0x67)
        }
        let groups: [(title: String, keys: [HIDKey])] = [
            ("F13–F24", missing.filter(isFunctionKey)),
            ("Keypad", missing.filter(isKeypad)),
            ("Other", missing.filter { !isFunctionKey($0) && !isKeypad($0) }),
        ]
        return groups.filter { !$0.keys.isEmpty }
    }
}

/// What keys show: the characters printed on them, and the ones they type with the input source.
@MainActor
struct KeyLabels {
    let shape: KeyboardShape
    let printedLayoutID: String
    let typedLayoutID: String

    func printed(_ usage: UInt64) -> KeyLegend {
        LayoutCatalog.shared.legend(for: usage, layoutID: printedLayoutID, shape: shape)
    }

    func typed(_ usage: UInt64) -> KeyLegend {
        LayoutCatalog.shared.legend(for: usage, layoutID: typedLayoutID, shape: shape)
    }
}

/// Builds keycaps with the legends, mapping state and actions shared by the keyboard and the added keys.
@MainActor
private struct KeyCapFactory {
    static let unit: CGFloat = 42
    static let spacing: CGFloat = 4

    let labels: KeyLabels
    let showsOutput: Bool
    let destinations: [UInt64: UInt64]
    let selected: UInt64?
    let onTap: (UInt64) -> Void
    let onRemove: (UInt64) -> Void

    init(labels: KeyLabels, showsOutput: Bool, mappings: [KeyMapping],
         selected: UInt64?, onTap: @escaping (UInt64) -> Void, onRemove: @escaping (UInt64) -> Void) {
        self.labels = labels
        self.showsOutput = showsOutput
        self.destinations = Dictionary(mappings.map { ($0.src, $0.dst) }, uniquingKeysWith: { _, last in last })
        self.selected = selected
        self.onTap = onTap
        self.onRemove = onRemove
    }

    func keyCap(_ usage: UInt64, width: CGFloat, removeFromKeyboard: (() -> Void)? = nil) -> some View {
        KeyCap(
            key: HIDKeys.key(usage),
            legend: showsOutput ? labels.typed(usage) : labels.printed(usage),
            width: Self.points(width),
            height: Self.unit,
            mappedTo: destinations[usage].map(HIDKeys.key),
            mappedLegend: destinations[usage].map(labels.typed),
            typedLegend: showsOutput ? nil : typedDifference(usage),
            isSelected: selected == usage,
            action: { onTap(usage) },
            remove: { onRemove(usage) },
            removeFromKeyboard: removeFromKeyboard
        )
    }

    /// What the key types with the input source, when that differs from what is printed on it.
    private func typedDifference(_ usage: UInt64) -> KeyLegend? {
        let isCharacterKey = (HIDKeys.kb(0x1E)...HIDKeys.kb(0x38)).contains(usage) || usage == HIDKeys.kb(0x64)
        guard isCharacterKey else { return nil }
        let printed = labels.printed(usage)
        let typed = labels.typed(usage)
        return printed.base.lowercased() == typed.base.lowercased() ? nil : typed
    }

    /// Width so that rows of mixed key sizes line up, accounting for inter-key spacing.
    static func points(_ units: CGFloat) -> CGFloat {
        units * unit + (units - 1) * spacing
    }
}

struct KeyboardView: View {
    let labels: KeyLabels
    /// Show what each key types with the input source instead of what is printed on it.
    let showsOutput: Bool
    let mappings: [KeyMapping]
    let selected: UInt64?
    let onTap: (UInt64) -> Void
    let onRemove: (UInt64) -> Void

    var body: some View {
        let factory = KeyCapFactory(labels: labels, showsOutput: showsOutput,
                                    mappings: mappings, selected: selected, onTap: onTap, onRemove: onRemove)
        VStack(alignment: .leading, spacing: KeyCapFactory.spacing) {
            ForEach(Array(KeyboardLayout.rows(for: labels.shape).enumerated()), id: \.offset) { index, row in
                HStack(spacing: KeyCapFactory.spacing) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, item in
                        switch item {
                        case .gap(let width):
                            Color.clear.frame(width: KeyCapFactory.points(width), height: KeyCapFactory.unit)
                        case .key(let usage, let width):
                            factory.keyCap(usage, width: width)
                        }
                    }
                }
                // Extra space below the function row, like a real keyboard.
                .padding(.bottom, index == 0 ? 8 : 0)
            }
        }
        .fixedSize()
    }
}

/// Keys the layout does not draw, added by the user so they can be assigned like any other.
struct AddedKeysView: View {
    let labels: KeyLabels
    let showsOutput: Bool
    let mappings: [KeyMapping]
    let selected: UInt64?
    let keys: [UInt64]
    let onTap: (UInt64) -> Void
    let onRemove: (UInt64) -> Void
    let onRemoveAdded: (UInt64) -> Void

    /// About a keyboard's width per row.
    private let perRow = 18

    var body: some View {
        let factory = KeyCapFactory(labels: labels, showsOutput: showsOutput,
                                    mappings: mappings, selected: selected, onTap: onTap, onRemove: onRemove)
        VStack(alignment: .leading, spacing: KeyCapFactory.spacing) {
            ForEach(Array(stride(from: 0, to: keys.count, by: perRow)), id: \.self) { start in
                HStack(spacing: KeyCapFactory.spacing) {
                    ForEach(keys[start..<min(start + perRow, keys.count)], id: \.self) { usage in
                        factory.keyCap(usage, width: 1, removeFromKeyboard: { onRemoveAdded(usage) })
                    }
                }
            }
        }
        .fixedSize()
    }
}

private struct KeyCap: View {
    let key: HIDKey
    let legend: KeyLegend
    let width: CGFloat
    let height: CGFloat
    let mappedTo: HIDKey?
    let mappedLegend: KeyLegend?
    let typedLegend: KeyLegend?
    let isSelected: Bool
    let action: () -> Void
    let remove: () -> Void
    let removeFromKeyboard: (() -> Void)?

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                // Shifted legend above the base one, like a printed keycap; the mapping takes its place.
                if let mappedLegend {
                    Text(legend.base)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("→ \(mappedLegend.base)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.accentColor)
                } else {
                    if let shifted = legend.shifted {
                        Text(shifted)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    Text(legend.base)
                        .font(.system(size: 11, weight: .medium))
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 3)
            .frame(width: width, height: height)
            .background(RoundedRectangle(cornerRadius: 6).fill(fill))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.18),
                                  lineWidth: isSelected ? 2.5 : 1)
            )
            .overlay(alignment: .bottomTrailing) {
                if let typedLegend, mappedLegend == nil {
                    Text(typedLegend.base)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.orange)
                        .padding(.trailing, 4)
                        .padding(.bottom, 2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(helpText)
        .contextMenu(mappedTo == nil && removeFromKeyboard == nil ? nil : ContextMenu {
            if mappedTo != nil {
                Button("Remove Mapping", action: remove)
            }
            if let removeFromKeyboard {
                Button("Remove from Keyboard", action: removeFromKeyboard)
            }
        })
    }

    private var helpText: String {
        if let mappedTo, let mappedLegend {
            return "\(legend.text) (\(key.name)) now types \(mappedLegend.text) (\(mappedTo.name))"
        }
        if let typedLegend {
            return "\(legend.text) (\(key.name)) types \(typedLegend.text) with this input source"
        }
        return key.name
    }

    private var fill: Color {
        if isSelected { return Color.accentColor.opacity(0.28) }
        if mappedTo != nil { return Color.accentColor.opacity(0.14) }
        return Color(nsColor: .controlBackgroundColor)
    }
}
