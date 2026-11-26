import PullTimerCore
import SwiftUI

struct SettingsView: View {
    @Binding var settings: PullTimerSettings
    let onPreviewSound: (String) -> Void
    let onLaunchAtLoginChanged: (Bool) -> Void
    let onHotKeyToggled: (Bool) -> Void

    var body: some View {
        Form {
            Toggle("Show live countdown in menu bar", isOn: $settings.showMenuBarCountdown)
            Toggle("Haptic feedback while pulling", isOn: $settings.hapticFeedbackEnabled)
            Toggle("Persistent alert banner", isOn: $settings.persistentAlertBanner)
            Toggle("Play alert sound", isOn: $settings.soundEnabled)

            if settings.soundEnabled {
                HStack {
                    Picker("Sound", selection: $settings.alertSoundName) {
                        ForEach(PullTimerSettings.availableSounds, id: \.self) { sound in
                            Text(sound).tag(sound)
                        }
                    }
                    Button {
                        onPreviewSound(settings.alertSoundName)
                    } label: {
                        Image(systemName: "speaker.wave.2")
                    }
                    .buttonStyle(.borderless)
                    .help("Preview sound")
                }
            }

            Stepper("Max pull range: \(settings.maxDragHours) hrs", value: $settings.maxDragHours, in: 1...24)

            Toggle("Global shortcut (⌘⇧G)", isOn: $settings.globalShortcutEnabled)
                .onChange(of: settings.globalShortcutEnabled) { _, newValue in
                    onHotKeyToggled(newValue)
                }

            Toggle("Launch at login", isOn: $settings.launchAtLogin)
                .onChange(of: settings.launchAtLogin) { _, newValue in
                    onLaunchAtLoginChanged(newValue)
                }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .padding(.vertical, 4)
    }
}
