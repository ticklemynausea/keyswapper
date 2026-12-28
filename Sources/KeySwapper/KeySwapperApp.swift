import AppKit
import SwiftUI

@main
struct KeySwapperApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel.shared

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(model)
        } label: {
            Image(nsImage: MenuBarIcon.image)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let model = AppModel.shared
        // Stay in the menu bar when started at login; otherwise the user opened the app to use it.
        if !launchedAsLoginItem || model.profiles.isEmpty {
            MainWindowController.shared.show()
        } else if model.quitAfterApplyingAtLogin {
            model.quitOnceApplied()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated { AppModel.shared.savePendingChanges() }
    }

    /// Opening the app again (Finder, Dock, `open`) while it runs shows the editor,
    /// since the menu bar icon may be hidden behind the notch.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MainWindowController.shared.show()
        return false
    }

    private var launchedAsLoginItem: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent else { return false }
        return event.eventID == kAEOpenApplication
            && event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }
}

/// The editor window is managed manually so the app stays a pure menu bar app until it is opened.
@MainActor
final class MainWindowController: NSObject, NSWindowDelegate {
    static let shared = MainWindowController()

    /// Fits the sidebar and the keyboard drawing, which has a fixed size; extra width would only be empty.
    static let contentWidth: CGFloat = 1180

    private var window: NSWindow?

    var isOpen: Bool { window != nil }

    func show() {
        if window == nil {
            let hosting = NSHostingController(rootView: MainView().environmentObject(AppModel.shared))
            let window = NSWindow(contentViewController: hosting)
            window.title = "KeySwapper"
            // Only the height changes, for longer mapping lists; the green button zooms to full height.
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.collectionBehavior.insert(.fullScreenNone)
            window.contentMinSize = NSSize(width: Self.contentWidth, height: 640)
            window.contentMaxSize = NSSize(width: Self.contentWidth, height: .greatestFiniteMagnitude)
            window.setContentSize(NSSize(width: Self.contentWidth, height: 720))
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            window.setFrameAutosaveName("KeySwapperMainWindow")
            // A frame saved while the window was still resizable may be wider.
            window.setContentSize(NSSize(width: Self.contentWidth, height: window.contentLayoutRect.height))
            self.window = window
        }
        // Show in the Dock and app switcher while the editor is open.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    /// Drops the window so its views stop updating in the background; it is rebuilt when shown again.
    func windowWillClose(_ notification: Notification) {
        window = nil
        NSApp.setActivationPolicy(.accessory)
    }
}
