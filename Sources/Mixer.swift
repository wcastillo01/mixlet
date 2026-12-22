import AppKit
import CoreAudio

struct AudioApp: Identifiable {
    let id: String          // bundle identifier
    let name: String
    let icon: NSImage
    var processes: [AudioObjectID]
    var isPlaying: Bool
}

struct Setting: Codable, Equatable {
    var volume: Float = 1
    var muted = false
    var gain: Float { muted ? 0 : volume * volume }   // squared: closer to perceived loudness
    var isDefault: Bool { !muted && volume >= 0.999 }
}

final class Mixer: ObservableObject {
    @Published private(set) var apps: [AudioApp] = []
    @Published private(set) var settings: [String: Setting] = [:]
    @Published private(set) var permission = AudioCapturePermission.status
    @Published private(set) var deviceName = ""
    @Published private(set) var errorMessage: String?

    private var taps: [String: AppTap] = [:]
    private var seen: Set<String> = []      // apps that have played since launch stay listed
    private var timer: Timer?
    private static let storageKey = "appVolumes"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode([String: Setting].self, from: data) {
            settings = saved
        }
        AudioObjectID.system.observe(kAudioHardwarePropertyProcessObjectList) { [weak self] in self?.refresh() }
        AudioObjectID.system.observe(kAudioHardwarePropertyDefaultOutputDevice) { [weak self] in
            self?.taps.removeAll()          // rebuild on the new device
            self?.refresh()
        }
        // "Is playing" has no system-wide notification, so poll it.
        timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(timer!, forMode: .common)
        refresh()
        requestPermissionIfNeeded()
    }

    func setting(for id: String) -> Setting { settings[id] ?? Setting() }

    func update(_ id: String, _ change: (inout Setting) -> Void) {
        var value = setting(for: id)
        change(&value)
        settings[id] = value.isDefault ? nil : value
        save()
        requestPermissionIfNeeded()
        apply()
    }

    func resetAll() {
        settings.removeAll()
        save()
        apply()
    }

    private func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(settings), forKey: Self.storageKey)
    }

    private func requestPermissionIfNeeded() {
        guard permission == .undetermined else { return }
        AudioCapturePermission.request { [weak self] _ in
            self?.permission = AudioCapturePermission.status
            self?.apply()
        }
    }

    func refresh() {
        let current = AudioCapturePermission.status
        if current != permission { permission = current }

        let name = OutputDevice.current.readString(kAudioObjectPropertyName) ?? "No output"
        if name != deviceName { deviceName = name }

        var found: [String: AudioApp] = [:]
        for object in AudioObjectID.system.readObjectList(kAudioHardwarePropertyProcessObjectList) {
            let pid: pid_t = object.read(kAudioProcessPropertyPID, default: -1)
            guard pid > 0, let app = ProcessOwner.application(for: pid),
                  app.processIdentifier != getpid(), let id = app.bundleIdentifier else { continue }
            let playing: UInt32 = object.read(kAudioProcessPropertyIsRunningOutput, default: 0)
            var entry = found[id] ?? AudioApp(id: id, name: app.localizedName ?? id,
                                              icon: app.icon ?? NSImage(), processes: [], isPlaying: false)
            entry.processes.append(object)
            entry.isPlaying = entry.isPlaying || playing != 0
            found[id] = entry
        }
        for app in found.values where app.isPlaying { seen.insert(app.id) }

        apps = found.values
            .filter { seen.contains($0.id) || settings[$0.id] != nil }
            .map { app in
                var app = app
                app.processes.sort()
                return app
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        apply()
    }

    /// Creates, updates or removes taps so they match the settings.
    /// Apps at 100% are left completely untouched.
    private func apply() {
        var wanted: Set<String> = []
        var failure: String?
        if permission == .granted {
            for app in apps {
                guard let setting = settings[app.id] else { continue }
                wanted.insert(app.id)
                if let tap = taps[app.id], tap.processes == app.processes {
                    tap.gain = setting.gain
                    continue
                }
                taps[app.id] = nil
                do {
                    taps[app.id] = try AppTap(processes: app.processes, gain: setting.gain,
                                              device: OutputDevice.current)
                } catch {
                    failure = "\(app.name): \(error.localizedDescription)"
                }
            }
        }
        for id in Array(taps.keys) where !wanted.contains(id) { taps[id] = nil }
        if failure != errorMessage { errorMessage = failure }
    }
}
