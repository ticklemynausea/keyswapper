import AppKit
import IOKit.hid

/// Reports raw key presses straight from keyboards, before any UserKeyMapping is applied,
/// so a physical key can be identified by pressing it. Needs Input Monitoring permission,
/// which is only requested when listening starts. Listening stops when the app loses focus,
/// so keys typed in other apps are never read.
@MainActor
final class KeyDetector: ObservableObject {
    @Published private(set) var isListening = false
    @Published private(set) var error: String?

    var onKey: ((UInt64) -> Void)?

    private var manager: IOHIDManager?
    private var resignObserver: NSObjectProtocol?

    func start() {
        guard !isListening else { return }
        guard IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
            || IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        else {
            error = "Allow KeySwapper in System Settings › Privacy & Security › Input Monitoring, then try again."
            return
        }

        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let matching = [kIOHIDDeviceUsagePageKey: 0x01, kIOHIDDeviceUsageKey: 0x06] as CFDictionary
        IOHIDManagerSetDeviceMatching(manager, matching)

        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterInputValueCallback(manager, { context, _, _, value in
            guard let context, IOHIDValueGetIntegerValue(value) == 1 else { return }
            let element = IOHIDValueGetElement(value)
            let page = UInt64(IOHIDElementGetUsagePage(element))
            let usage = UInt64(IOHIDElementGetUsage(element))
            let isKey = (page == 0x07 && (0x04...0xE7).contains(usage)) || (page == 0xFF && usage == 0x03)
            guard isKey else { return }
            let detector = Unmanaged<KeyDetector>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated {
                guard NSApp.isActive else { return }
                detector.onKey?(page << 32 | usage)
            }
        }, context)

        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        guard IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else {
            IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
            error = "Could not listen to keyboards. Check Input Monitoring in System Settings › Privacy & Security."
            return
        }

        self.manager = manager
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
        error = nil
        isListening = true
    }

    func stop() {
        guard let manager else { return }
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        self.manager = nil
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
        isListening = false
    }

    /// The input callback holds an unretained pointer to the detector, so the manager must not outlive it.
    deinit {
        if let manager {
            IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
    }
}
