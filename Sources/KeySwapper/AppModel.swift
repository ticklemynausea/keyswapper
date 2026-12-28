import AppKit
import IOKit.hid
import ServiceManagement
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published var profiles: [Profile] {
        didSet {
            scheduleSave()
            scheduleApply()
        }
    }
    @Published private(set) var devices: [KeyboardDevice] = []
    /// Kept apart so that applying mappings, which happens often, doesn't clear a failed save.
    @Published private var loadError: String?
    @Published private var saveError: String?
    @Published private var applyError: String?
    @Published private var loginItemError: String?
    /// Mappings set by the app were seen to have no effect without Input Monitoring.
    @Published private(set) var hasInputMonitoring = AppModel.checkInputMonitoring()

    private let monitor = DeviceMonitor()
    private let applier = MappingApplier()
    private var applyTask: Task<Void, Never>?
    private var saveTask: Task<Void, Never>?
    private var permissionTimer: Timer?

    private static var storeURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("KeySwapper", isDirectory: true).appendingPathComponent("profiles.json")
    }

    private init() {
        (profiles, loadError) = Self.loadProfiles()
        // Mappings loaded from the old Keystickr location move to the new one right away.
        if !profiles.isEmpty, !FileManager.default.fileExists(atPath: Self.storeURL.path) {
            save()
        }

        monitor.onChange = { [weak self] devices in
            guard let self else { return }
            self.devices = devices
            // A (re)connected keyboard is a fresh HID service without our mappings.
            self.scheduleApply()
        }
        monitor.start()

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.monitor.refresh()
                self?.scheduleApply()
            }
        }

        // Permission changes in System Settings send no notification; poll while it is missing,
        // and check whenever the app comes to the front.
        updatePermissionPolling()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refreshPermissions() }
        }
    }

    var lastError: String? {
        let errors = [loadError, saveError, applyError, loginItemError].compactMap { $0 }
        return errors.isEmpty ? nil : errors.joined(separator: "\n")
    }

    // MARK: - Permissions

    private static func checkInputMonitoring() -> Bool {
        IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
    }

    func refreshPermissions() {
        let granted = Self.checkInputMonitoring()
        guard granted != hasInputMonitoring else { return }
        hasInputMonitoring = granted
        updatePermissionPolling()
        // Mappings applied before the permission was granted may have been ignored.
        if granted { scheduleApply() }
    }

    /// Polls only while the permission is missing. Once granted, a revocation is caught
    /// when the app next comes to the front.
    private func updatePermissionPolling() {
        if hasInputMonitoring {
            permissionTimer?.invalidate()
            permissionTimer = nil
        } else if permissionTimer == nil {
            permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.refreshPermissions() }
            }
        }
    }

    /// Shows the system prompt the first time; once denied, macOS only allows changing it in System Settings.
    func requestInputMonitoring() {
        if !IOHIDRequestAccess(kIOHIDRequestTypeListenEvent) {
            openInputMonitoringSettings()
        }
        refreshPermissions()
    }

    func openInputMonitoringSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
    }

    // MARK: - Persistence

    /// Where mappings were saved when the app was called Keystickr.
    private static var legacyStoreURL: URL {
        storeURL.deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Keystickr", isDirectory: true).appendingPathComponent("profiles.json")
    }

    private static func loadProfiles() -> (profiles: [Profile], error: String?) {
        let url = FileManager.default.fileExists(atPath: storeURL.path) ? storeURL : legacyStoreURL
        guard FileManager.default.fileExists(atPath: url.path) else { return ([], nil) }
        do {
            return (try JSONDecoder().decode([Profile].self, from: Data(contentsOf: url)), nil)
        } catch {
            let message = "Could not read saved mappings (\(error.localizedDescription))."
            // The legacy file is never written to; the current one would be replaced by the next save.
            guard url == storeURL else { return ([], "\(message) They are still in \(url.path).") }
            let backup = url.deletingLastPathComponent()
                .appendingPathComponent("profiles-unreadable-\(Int(Date().timeIntervalSince1970)).json")
            do {
                try FileManager.default.moveItem(at: url, to: backup)
                return ([], "\(message) The file was kept as \(backup.path).")
            } catch {
                return ([], "\(message) Could not keep a copy: \(error.localizedDescription)")
            }
        }
    }

    /// Typing a profile's name changes the profiles on every keystroke; write once typing pauses.
    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            self?.saveTask = nil
            self?.save()
        }
    }

    /// Writes a save still waiting on `scheduleSave`, so quitting doesn't lose the last change.
    func savePendingChanges() {
        guard let saveTask else { return }
        saveTask.cancel()
        self.saveTask = nil
        save()
    }

    private func save() {
        do {
            let url = Self.storeURL
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(profiles).write(to: url, options: .atomic)
            if saveError != nil { saveError = nil }
        } catch {
            saveError = "Could not save mappings: \(error.localizedDescription)"
        }
    }

    // MARK: - Applying

    /// The merged mappings for a device: "All Keyboards" profiles first, device-specific ones override them.
    func mappings(for device: KeyboardDevice) -> [KeyMapping] {
        var merged: [UInt64: UInt64] = [:]
        var order: [UInt64] = []
        func add(_ profile: Profile) {
            for mapping in profile.mappings {
                if merged[mapping.src] == nil { order.append(mapping.src) }
                merged[mapping.src] = mapping.dst
            }
        }
        for profile in profiles where profile.enabled && profile.target == .allKeyboards { add(profile) }
        for profile in profiles where profile.enabled && profile.target == .device(device.ref) { add(profile) }
        return order.map { KeyMapping(src: $0, dst: merged[$0]!) }
    }

    /// Always pushes the full state: hidutil calls are cheap, and skipping "unchanged" plans
    /// can leave a keyboard out of sync with what is shown.
    func scheduleApply() {
        applyTask?.cancel()
        applyTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            await self?.applyNow()
        }
    }

    func reapply() {
        monitor.refresh()
        scheduleApply()
    }

    private func applyNow() async {
        // Only per-device mappings: a device-independent `hidutil --set` issued alongside them
        // left keyboards reporting mappings that had no effect. Per-device mappings take
        // precedence over device-independent ones anyway.
        let steps = devices.map { MappingApplier.Step(device: $0, mappings: mappings(for: $0)) }

        let errors = await applier.apply(steps)
        applyError = errors.isEmpty ? nil : errors.joined(separator: "\n")
    }

    // MARK: - Profiles

    func binding(for id: Profile.ID) -> Binding<Profile>? {
        guard let initial = profiles.first(where: { $0.id == id }) else { return nil }
        return Binding(
            get: { [weak self] in self?.profiles.first { $0.id == id } ?? initial },
            set: { [weak self] newValue in
                guard let self, let index = self.profiles.firstIndex(where: { $0.id == id }) else { return }
                self.profiles[index] = newValue
            }
        )
    }

    @discardableResult
    func addProfile(from template: Profile.Template) -> Profile.ID {
        var profile = Profile(template: template)
        // Start from the layout the user types with, which usually matches what is printed on the keys.
        let catalog = LayoutCatalog.shared
        profile.layoutID = catalog.currentID
        profile.shape.iso = catalog.defaultISO(for: catalog.currentID)
        profiles.append(profile)
        return profile.id
    }

    func deleteProfile(_ id: Profile.ID) {
        profiles.removeAll { $0.id == id }
    }

    func disableAll() {
        for index in profiles.indices { profiles[index].enabled = false }
    }

    func isConnected(_ ref: DeviceRef) -> Bool {
        devices.contains { $0.ref == ref }
    }

    func targetDescription(_ target: DeviceTarget) -> String {
        switch target {
        case .allKeyboards:
            return "All keyboards"
        case .device(let ref):
            return isConnected(ref) ? ref.name : "\(ref.name) · not connected"
        }
    }

    // MARK: - Launch at login

    private static let quitAfterApplyingKey = "QuitAfterApplyingAtLogin"

    /// Applied mappings stay set after quitting, until a keyboard reconnects or the Mac sleeps.
    @Published var quitAfterApplyingAtLogin = UserDefaults.standard.bool(forKey: AppModel.quitAfterApplyingKey) {
        didSet { UserDefaults.standard.set(quitAfterApplyingAtLogin, forKey: Self.quitAfterApplyingKey) }
    }

    /// Waits for keyboards that connect shortly after login, such as Bluetooth ones, then quits.
    /// Stays running when something went wrong, so the menu bar can show it, or when the editor was opened.
    func quitOnceApplied() {
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            guard let self, self.quitAfterApplyingAtLogin else { return }
            self.applyTask?.cancel()
            self.monitor.refresh()
            await self.applyNow()
            guard self.hasInputMonitoring, self.lastError == nil, !MainWindowController.shared.isOpen else { return }
            NSApp.terminate(nil)
        }
    }

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            objectWillChange.send()
            do {
                if newValue {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
                loginItemError = nil
            } catch {
                loginItemError = "Could not change login item: \(error.localizedDescription)"
            }
        }
    }
}
