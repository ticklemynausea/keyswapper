import Foundation
import IOKit
import IOKit.hid

/// Lists connected keyboards straight from the IORegistry and reports plug/unplug events.
/// Reading registry properties needs no Input Monitoring permission.
@MainActor
final class DeviceMonitor {
    var onChange: (([KeyboardDevice]) -> Void)?

    private var port: IONotificationPortRef?
    private var addedIterator: io_iterator_t = 0
    private var removedIterator: io_iterator_t = 0
    private var refreshTask: Task<Void, Never>?

    func start() {
        guard port == nil else { return }
        let port = IONotificationPortCreate(kIOMainPortDefault)
        IONotificationPortSetDispatchQueue(port, .main)
        self.port = port

        let refcon = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOServiceMatchingCallback = { refcon, iterator in
            DeviceMonitor.drain(iterator)
            guard let refcon else { return }
            let monitor = Unmanaged<DeviceMonitor>.fromOpaque(refcon).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.scheduleRefresh() }
        }

        IOServiceAddMatchingNotification(port, kIOFirstMatchNotification, Self.keyboardMatching(), callback, refcon, &addedIterator)
        Self.drain(addedIterator)
        IOServiceAddMatchingNotification(port, kIOTerminatedNotification, Self.keyboardMatching(), callback, refcon, &removedIterator)
        Self.drain(removedIterator)

        refresh()
    }

    /// Devices attach as several HID services in quick succession; coalesce them.
    func scheduleRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 750_000_000)
            guard !Task.isCancelled else { return }
            self?.refresh()
        }
    }

    func refresh() {
        onChange?(Self.enumerateKeyboards())
    }

    private nonisolated static func drain(_ iterator: io_iterator_t) {
        while case let service = IOIteratorNext(iterator), service != 0 {
            IOObjectRelease(service)
        }
    }

    static func enumerateKeyboards() -> [KeyboardDevice] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, keyboardMatching(), &iterator) == KERN_SUCCESS else {
            return []
        }
        defer { IOObjectRelease(iterator) }

        var found: [String: KeyboardDevice] = [:]
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            guard isKeyboard(service),
                  let vendorID = property(service, kIOHIDVendorIDKey) as? Int,
                  let productID = property(service, kIOHIDProductIDKey) as? Int,
                  vendorID != 0 || productID != 0
            else { continue }

            let device = KeyboardDevice(
                vendorID: vendorID,
                productID: productID,
                name: property(service, kIOHIDProductKey) as? String ?? "Unknown Keyboard",
                transport: property(service, kIOHIDTransportKey) as? String,
                builtIn: property(service, kIOHIDBuiltInKey) as? Bool ?? false
            )
            found[device.id] = found[device.id] ?? device
        }

        return found.values.sorted {
            if $0.builtIn != $1.builtIn { return $0.builtIn }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    /// HID services with a keyboard usage, so mice, trackpads and other HID devices
    /// coming and going don't wake the app.
    private nonisolated static func keyboardMatching() -> CFDictionary {
        let matching = IOServiceMatching(kIOHIDDeviceKey) as NSMutableDictionary
        matching[kIOHIDDeviceUsagePageKey] = 0x01
        matching[kIOHIDDeviceUsageKey] = 0x06
        return matching
    }

    private static func property(_ service: io_service_t, _ key: String) -> Any? {
        IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    /// Generic Desktop (0x01) / Keyboard (0x06), as either a primary or secondary usage.
    private static func isKeyboard(_ service: io_service_t) -> Bool {
        if let pairs = property(service, kIOHIDDeviceUsagePairsKey) as? [[String: Any]] {
            return pairs.contains {
                ($0[kIOHIDDeviceUsagePageKey] as? Int) == 0x01 && ($0[kIOHIDDeviceUsageKey] as? Int) == 0x06
            }
        }
        return (property(service, kIOHIDPrimaryUsagePageKey) as? Int) == 0x01
            && (property(service, kIOHIDPrimaryUsageKey) as? Int) == 0x06
    }
}
