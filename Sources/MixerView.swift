import ServiceManagement
import SwiftUI

struct MixerView: View {
    @ObservedObject var mixer: Mixer
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Mixlet").font(.headline)
                Spacer()
                Text(mixer.deviceName).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }

            if mixer.permission != .granted { permissionNotice }

            if mixer.apps.isEmpty {
                Text("Play something and the app will appear here.")
                    .font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 16)
            } else {
                ForEach(mixer.apps) { app in AppRow(app: app, mixer: mixer) }
            }

            if let message = mixer.errorMessage {
                Text(message).font(.caption).foregroundStyle(.red)
            }

            if Updates.shared.isAvailable {
                HStack {
                    Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Check for Updates") { Updates.shared.checkNow() }.controlSize(.small)
                }
            }

            Divider()
            HStack {
                Toggle("Open at login", isOn: Binding(get: { launchAtLogin }, set: setLaunchAtLogin))
                    .toggleStyle(.checkbox)
                Spacer()
                Button("Reset all") { mixer.resetAll() }.disabled(mixer.settings.isEmpty)
                Button("Quit") { NSApp.terminate(nil) }
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(width: 340)
    }

    private var permissionNotice: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Allow “System Audio Recording” so Mixlet can adjust other apps. Audio is never saved or sent anywhere.")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open Privacy Settings") {
                let url = "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
                NSWorkspace.shared.open(URL(string: url)!)
            }
        }
        .padding(10)
        .background(.yellow.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Open at login: \(error.localizedDescription)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}

struct AppRow: View {
    let app: AudioApp
    @ObservedObject var mixer: Mixer

    var body: some View {
        let setting = mixer.setting(for: app.id)
        HStack(spacing: 10) {
            Button(action: bringToFront) {
                Image(nsImage: app.icon).resizable().frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .help("Show \(app.name)")
            .accessibilityLabel("Show \(app.name)")
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(app.name).lineLimit(1)
                    if app.isPlaying {
                        Image(systemName: "waveform").font(.caption).foregroundStyle(.green)
                    }
                    Spacer()
                    Text(setting.muted ? "Muted" : "\(Int((setting.volume * 100).rounded()))%")
                        .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                }
                VolumeSlider(
                    value: Double(setting.volume),
                    label: "\(app.name) volume",
                    onChange: { value in
                        mixer.update(app.id) { $0.volume = Float(value); $0.muted = false }
                    },
                    onDoubleClickKnob: {
                        mixer.update(app.id) {
                            let isFull = !$0.muted && $0.volume >= 0.999
                            $0.volume = isFull ? 0 : 1
                            $0.muted = false
                        }
                    }
                )
            }
            Button {
                mixer.update(app.id) { $0.muted.toggle() }
            } label: {
                Image(systemName: setting.muted || setting.volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .frame(width: 20)
            }
            .buttonStyle(.borderless)
            .help(setting.muted ? "Unmute" : "Mute")
        }
    }

    /// Same effect as clicking the app in the Dock: unhides it and brings its window forward.
    private func bringToFront() {
        guard let url = NSRunningApplication.runningApplications(withBundleIdentifier: app.id)
            .first?.bundleURL else { return }
        NSApp.keyWindow?.close()    // dismiss the mixer panel
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}
