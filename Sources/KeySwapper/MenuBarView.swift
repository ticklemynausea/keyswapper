import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if !model.hasInputMonitoring {
            Button("⚠︎ Input Monitoring Needed — Mappings Inactive…") { model.requestInputMonitoring() }
            Divider()
        }
        if model.profiles.isEmpty {
            Text("No mappings yet")
        }
        ForEach($model.profiles) { $profile in
            Toggle("\(profile.name) — \(model.targetDescription(profile.target))", isOn: $profile.enabled)
        }

        Divider()

        Button("Open KeySwapper…") { MainWindowController.shared.show() }
            .keyboardShortcut(",")
        Button("Reapply Mappings") { model.reapply() }
        Button("Disable All") { model.disableAll() }
            .disabled(!model.profiles.contains { $0.enabled })

        if let error = model.lastError {
            Divider()
            Text("⚠︎ \(error)")
        }

        Divider()

        Toggle("Launch at Login", isOn: Binding(
            get: { model.launchAtLogin },
            set: { model.launchAtLogin = $0 }
        ))
        Toggle("Quit After Applying at Login", isOn: $model.quitAfterApplyingAtLogin)
            .disabled(!model.launchAtLogin)
        Button("Quit KeySwapper") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
