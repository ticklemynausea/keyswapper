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
    @State private var currentInputSource = InputSource.current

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
        .onDisappear { detector.stop() }
        // The editor is reused when another profile is selected; reset per-profile state.
        .onChange(of: profile.id) { _ in
            selectedKey = nil
            detector.stop()
            detector.onKey = tap
            currentInputSource = InputSource.current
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

                Picker("Physical Layout", selection: $profile.layout) {
                    ForEach(KeyboardLayoutKind.allCases) { Text($0.title).tag($0) }
                }
                .fixedSize()
                .help("The layout printed on your keyboard's keys.")

                Picker("Input Source", selection: $profile.typingAs) {
                    ForEach(InputSource.allCases) { source in
                        Text(source == currentInputSource ? "\(source.title) (current)" : source.title).tag(source)
                    }
                }
                .fixedSize()
                .help("The macOS input source you type with (System Settings › Keyboard › Input Sources). It only changes what keys show here; mappings work the same with any input source.")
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
                    Text("Keyboard (\(profile.layout.title), \(profile.typingAs.title))")
                        .font(.headline)
                    HelpButton(text: Text("Keys show what is printed on your \(profile.layout.title) keyboard. \(Text("Orange").foregroundColor(.orange)) marks what a key types with the \(profile.typingAs.title) input source when that differs, and → shows what a remapped key types."))
                }
                KeyboardView(
                    layout: profile.layout,
                    typingAs: profile.typingAs,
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
                    layout: profile.layout,
                    typingAs: profile.typingAs,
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
                        keyDescription(mapping.src, legend: profile.layout.legend(for: mapping.src))
                            .frame(width: 280, alignment: .leading)
                        Text("now types")
                            .foregroundStyle(.secondary)
                        keyDescription(mapping.dst, legend: profile.typingAs.legend(for: mapping.dst))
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
            ForEach(KeyboardLayout.missingKeys(for: profile.layout), id: \.title) { group in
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

    /// In one-way mode the second click picks what the key should type, so show output legends.
    private var choosingDestination: Bool {
        selectedKey != nil && !swapMode
    }

    private var instructions: String {
        let verb = detector.isListening ? "press" : "click"
        if let selectedKey {
            let legend = profile.layout.legend(for: selectedKey).text
            return swapMode
                ? "Now \(verb) the key to swap with \(legend)."
                : "Now \(verb) the key that \(legend) should type (keys show \(profile.typingAs.title) output)."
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
        profile.setMapping(source, usage)
        if swapMode { profile.setMapping(usage, source) }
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
