import SwiftUI

struct MainView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selection: Profile.ID?

    var body: some View {
        VStack(spacing: 0) {
            if !model.hasInputMonitoring {
                PermissionBanner()
            }
            splitView
        }
        .frame(width: MainWindowController.contentWidth)
        .frame(minHeight: 640)
        .onAppear {
            if selection == nil { selection = model.profiles.first?.id }
        }
    }

    private var splitView: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach($model.profiles) { $profile in
                    HStack(spacing: 8) {
                        Toggle("Enabled", isOn: $profile.enabled)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(profile.name)
                            Text(model.targetDescription(profile.target))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tag(profile.id)
                    .contextMenu {
                        Button("Delete", role: .destructive) { delete(profile.id) }
                    }
                }
                .onMove { model.profiles.move(fromOffsets: $0, toOffset: $1) }
            }
            .onDeleteCommand { if let selection { delete(selection) } }
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 4) {
                    Button {
                        selection = model.addProfile(from: Profile.templates[0])
                    } label: {
                        Image(systemName: "plus")
                    }
                    .keyboardShortcut("n")
                    .help("New mapping (⌘N)")

                    Button {
                        if let selection { delete(selection) }
                    } label: {
                        Image(systemName: "minus")
                    }
                    .disabled(selection == nil)
                    .help("Delete mapping")

                    Spacer()

                    templateMenu
                        .fixedSize()
                }
                .buttonStyle(.borderless)
                .padding(10)
            }
            .navigationSplitViewColumnWidth(250)
        } detail: {
            if let selection, let profile = model.binding(for: selection) {
                ProfileEditor(profile: profile)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "keyboard")
                        .font(.system(size: 40))
                        .foregroundStyle(.tertiary)
                    Text(model.profiles.isEmpty ? "No mappings yet" : "Select a mapping")
                        .foregroundStyle(.secondary)
                    HStack {
                        Button("New Mapping") { selection = model.addProfile(from: Profile.templates[0]) }
                        templateMenu.fixedSize()
                    }
                    .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var templateMenu: some View {
        Menu("From Template") {
            ForEach(Profile.templates.dropFirst()) { template in
                Button(template.name) { selection = model.addProfile(from: template) }
            }
        }
    }

    private func delete(_ id: Profile.ID) {
        model.deleteProfile(id)
        if selection == id { selection = model.profiles.first?.id }
    }
}

private struct PermissionBanner: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Mappings won't take effect without Input Monitoring permission")
                    .fontWeight(.semibold)
                Text("Allow KeySwapper in System Settings › Privacy & Security › Input Monitoring. If macOS asks, quit and reopen KeySwapper.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Grant Access…") { model.requestInputMonitoring() }
                .buttonStyle(.borderedProminent)
            Button("Open System Settings") { model.openInputMonitoringSettings() }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.orange.opacity(0.15))
        .overlay(alignment: .bottom) { Divider() }
    }
}

struct ProfileEditor: View {
    @EnvironmentObject private var model: AppModel
    @Binding var profile: Profile

    @State private var selectedKey: UInt64?
    @State private var swapMode = true
    @StateObject private var detector = KeyDetector()
    @ObservedObject private var catalog = LayoutCatalog.shared
    /// An input source picked to preview what keys would type; nil follows the one selected in macOS.
    @State private var previewInputSource: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                keyboardSection
                mappingList
                if let error = model.lastError {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { detector.onKey = tap }
        .onDisappear {
            detector.stop()
            // onKey captures this view, which holds the detector; clear it so both can be freed.
            detector.onKey = nil
        }
        // The editor is reused when another profile is selected; reset per-profile state.
        .onChange(of: profile.id) { _ in
            selectedKey = nil
            detector.stop()
            detector.onKey = tap
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("Name", text: $profile.name)
                    .textFieldStyle(.plain)
                    .font(.title.weight(.semibold))
                Toggle("Enabled", isOn: $profile.enabled)
                    .toggleStyle(.switch)
            }
            HStack(spacing: 20) {
                Picker("Device", selection: $profile.target) {
                    Text("All Keyboards").tag(DeviceTarget.allKeyboards)
                    Divider()
                    ForEach(deviceOptions, id: \.self) { ref in
                        Text(deviceLabel(ref)).tag(DeviceTarget.device(ref))
                    }
                }
                .frame(maxWidth: 420)

                LayoutPicker(title: "Physical Layout", label: catalog.name(for: profile.layoutID),
                             selection: profile.layoutID) { id in
                    guard let id else { return }
                    profile.layoutID = id
                    profile.shape.iso = catalog.defaultISO(for: id)
                }
                .help("The layout printed on your keyboard's keys.")

                LayoutPicker(title: "Input Source", label: inputSourceLabel, selection: previewInputSource,
                             followTitle: "Follow macOS (\(catalog.name(for: catalog.currentID)))") { id in
                    previewInputSource = id
                }
                .help("The macOS input source you type with (System Settings › Keyboard › Input Sources). It follows macOS; pick another to preview it. It only changes what keys show here; mappings work the same with any input source.")
            }
        }
    }

    private var keyboardSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Picker("Click mode", selection: $swapMode) {
                    Text("Swap Keys").tag(true)
                    Text("Remap One Way").tag(false)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()

                Text(instructions)
                    .foregroundStyle(.secondary)
            }

            Button {
                detector.isListening ? detector.stop() : detector.start()
            } label: {
                Label(detector.isListening ? "Stop Listening" : "Press Keys…",
                      systemImage: detector.isListening ? "stop.circle" : "keyboard.badge.ellipsis")
            }
            .help("Select keys by pressing them on the physical keyboard")

            if let error = detector.error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Text("Keyboard (\(catalog.name(for: profile.layoutID)), \(catalog.name(for: typedLayoutID)))")
                        .font(.headline)
                    HelpButton(text: Text("Keys show what is printed on your \(catalog.name(for: profile.layoutID)) keyboard. \(Text("Orange").foregroundColor(.orange)) marks what a key types with the \(catalog.name(for: typedLayoutID)) input source when that differs, and → shows what a remapped key types. ANSI or ISO and PC or Apple set the keyboard's shape."))
                    Spacer(minLength: 20)
                    Picker("Shape", selection: $profile.shape.iso) {
                        Text("ANSI").tag(false)
                        Text("ISO").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    .help("ISO keyboards have an extra key beside Left Shift and a tall Return key.")
                    Picker("Modifiers", selection: $profile.shape.apple) {
                        Text("PC").tag(false)
                        Text("Apple").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    .help("Apple keyboards have fn and the ⌃ ⌥ ⌘ modifier order.")
                }
                KeyboardView(
                    labels: labels,
                    showsOutput: choosingDestination,
                    mappings: profile.mappings,
                    selected: selectedKey,
                    onTap: tap,
                    onRemove: { profile.removeMapping($0) }
                )
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.primary.opacity(0.06)))
            .fixedSize()

            addedKeysSection
        }
    }

    /// Keys this layout does not draw: added from a menu, then assigned like any other key.
    private var addedKeysSection: some View {
        let keys = profile.visibleAddedKeys
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text("Additional Keys")
                    .font(.headline)
                HelpButton(text: Text("Add keys this keyboard does not show, like F13–F24, keypad or media keys, to assign them. Right-click an added key to remove it."))
                addKeyMenu
                    .padding(.leading, 6)
            }
            if !keys.isEmpty {
                AddedKeysView(
                    labels: labels,
                    showsOutput: choosingDestination,
                    mappings: profile.mappings,
                    selected: selectedKey,
                    keys: keys,
                    onTap: tap,
                    onRemove: { profile.removeMapping($0) },
                    onRemoveAdded: { usage in
                        if selectedKey == usage { selectedKey = nil }
                        profile.removeAddedKey(usage)
                    }
                )
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.primary.opacity(0.06)))
        .fixedSize()
    }

    private var mappingList: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                if profile.mappings.isEmpty {
                    Text("No keys remapped yet.")
                        .foregroundStyle(.secondary)
                }
                ForEach(profile.mappings) { mapping in
                    HStack {
                        keyDescription(mapping.src, legend: labels.printed(mapping.src))
                            .frame(width: 280, alignment: .leading)
                        Text("now types")
                            .foregroundStyle(.secondary)
                        keyDescription(mapping.dst, legend: labels.typed(mapping.dst))
                        Spacer()
                        Button {
                            profile.removeMapping(mapping.src)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help("Remove")
                    }
                }

                Divider()

                Button("Clear All Mappings", role: .destructive) { profile.mappings.removeAll() }
                    .disabled(profile.mappings.isEmpty)
            }
            .padding(6)
        } label: {
            Text("Mappings").font(.headline)
        }
    }

    /// Adds a key this layout does not draw to a row below the keyboard, so it can be assigned.
    private var addKeyMenu: some View {
        let shown = Set(profile.visibleAddedKeys)
        return Menu {
            ForEach(KeyboardLayout.missingKeys(for: profile.shape), id: \.title) { group in
                Section(group.title) {
                    ForEach(group.keys.filter { !shown.contains($0.usage) }) { key in
                        Button(key.name) { profile.addedKeys.append(key.usage) }
                    }
                }
            }
        } label: {
            Label("Add Key", systemImage: "plus.rectangle")
        }
        .fixedSize()
        .help("Add a key that is not drawn on this keyboard, such as F13–F24, keypad or media keys")
    }

    private var typedLayoutID: String { previewInputSource ?? catalog.currentID }

    private var labels: KeyLabels {
        KeyLabels(shape: profile.shape, printedLayoutID: profile.layoutID, typedLayoutID: typedLayoutID)
    }

    private var inputSourceLabel: String {
        previewInputSource.map(catalog.name(for:)) ?? "\(catalog.name(for: catalog.currentID)) (current)"
    }

    /// In one-way mode the second click picks what the key should type, so show output legends.
    private var choosingDestination: Bool {
        selectedKey != nil && !swapMode
    }

    private var instructions: String {
        let verb = detector.isListening ? "press" : "click"
        if let selectedKey {
            let legend = labels.printed(selectedKey).text
            return swapMode
                ? "Now \(verb) the key to swap with \(legend)."
                : "Now \(verb) the key that \(legend) should type (keys show \(catalog.name(for: typedLayoutID)) output)."
        }
        return swapMode
            ? "\(verb.capitalized) two keys to swap them. Right-click a mapped key to remove it."
            : "\(verb.capitalized) a key, then what it should type. Right-click a mapped key to remove it."
    }

    private func keyDescription(_ usage: UInt64, legend: KeyLegend) -> some View {
        HStack(spacing: 6) {
            Text(legend.text)
                .font(.body.monospaced().weight(.semibold))
            Text(HIDKeys.key(usage).name)
                .foregroundStyle(.secondary)
        }
    }

    private func tap(_ usage: UInt64) {
        guard let source = selectedKey else {
            selectedKey = usage
            return
        }
        selectedKey = nil
        guard source != usage else { return }
        if swapMode {
            profile.swapKeys(source, usage)
        } else {
            profile.setMapping(source, usage)
        }
        detector.stop()
    }

    /// Connected keyboards, plus this profile's device if it is currently unplugged.
    private var deviceOptions: [DeviceRef] {
        var refs = model.devices.map(\.ref)
        if case .device(let ref) = profile.target, !refs.contains(ref) {
            refs.append(ref)
        }
        return refs
    }

    private func deviceLabel(_ ref: DeviceRef) -> String {
        let suffix = model.isConnected(ref) ? "" : " (not connected)"
        return "\(ref.name) — \(ref.idString)\(suffix)"
    }
}

/// A (?) button that shows an explanation in a popover when clicked.
private struct HelpButton: View {
    let text: Text
    @State private var isShown = false

    var body: some View {
        Button { isShown.toggle() } label: {
            Image(systemName: "questionmark.circle")
        }
        .buttonStyle(.borderless)
        .help("Help")
        .popover(isPresented: $isShown, arrowEdge: .bottom) {
            text
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 320)
                .padding(12)
        }
    }
}

/// A button showing the chosen keyboard layout; clicking it opens a searchable list of macOS's layouts,
/// with the enabled input sources first and the rest grouped by language.
private struct LayoutPicker: View {
    let title: String
    let label: String
    let selection: String?
    /// When set, a first row selects nil, meaning "follow macOS".
    var followTitle: String?
    let onSelect: (String?) -> Void

    @ObservedObject private var catalog = LayoutCatalog.shared
    @State private var isShown = false
    @State private var search = ""

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
            Button { isShown.toggle() } label: {
                HStack(spacing: 4) {
                    Text(label)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                }
            }
            .popover(isPresented: $isShown, arrowEdge: .bottom) { list }
        }
        .fixedSize()
    }

    private var list: some View {
        VStack(spacing: 8) {
            TextField("Search layouts", text: $search)
                .textFieldStyle(.roundedBorder)
            // A plain scrolling list: headers scroll away and rows have no separators, like a menu.
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if let followTitle, search.isEmpty {
                        row(followTitle, id: nil)
                    }
                    let enabled = catalog.enabledIDs.filter { matches(catalog.name(for: $0), language: nil) }
                    if !enabled.isEmpty {
                        header("Enabled in macOS")
                        ForEach(enabled, id: \.self) { row(catalog.name(for: $0), id: $0) }
                    }
                    ForEach(filteredGroups, id: \.language) { group in
                        header(group.language)
                        ForEach(group.layouts) { row($0.name, id: $0.id) }
                    }
                }
            }
        }
        .padding(10)
        .frame(width: 320, height: 420)
    }

    private var filteredGroups: [(language: String, layouts: [LayoutInfo])] {
        guard !search.isEmpty else { return catalog.groups }
        return catalog.groups.compactMap { group in
            let layouts = group.layouts.filter { matches($0.name, language: group.language) }
            return layouts.isEmpty ? nil : (group.language, layouts)
        }
    }

    private func matches(_ name: String, language: String?) -> Bool {
        search.isEmpty || name.localizedCaseInsensitiveContains(search)
            || (language?.localizedCaseInsensitiveContains(search) ?? false)
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.top, 10)
            .padding(.bottom, 2)
    }

    private func row(_ name: String, id: String?) -> some View {
        LayoutRow(name: name, isSelected: selection == id) {
            onSelect(id)
            isShown = false
        }
    }
}

/// A row in the layout list, highlighted under the pointer like a menu item.
private struct LayoutRow: View {
    let name: String
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.semibold))
                    .opacity(isSelected ? 1 : 0)
                Text(name)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .foregroundStyle(isHovered ? Color.white : Color.primary)
            .background(RoundedRectangle(cornerRadius: 5).fill(isHovered ? Color.accentColor : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
