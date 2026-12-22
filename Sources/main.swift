import CoreAudio
import SwiftUI

struct MixletApp: App {
    // Created at launch, not on first click, so saved volumes apply right away.
    private let mixer = Mixer()

    init() { Updates.shared.start() }

    var body: some Scene {
        MenuBarExtra("Mixlet", systemImage: "slider.vertical.3") {
            MixerView(mixer: mixer)
        }
        .menuBarExtraStyle(.window)
    }
}

/// `--selftest <pid> <report file>`: taps that process at 25% for two seconds
/// and records the loudest input and output samples.
func runSelfTest(pid: pid_t, report: String) {
    func finish(_ text: String) -> Never {
        try? text.write(toFile: report, atomically: true, encoding: .utf8)
        exit(0)
    }
    guard AudioCapturePermission.status == .granted else {
        finish("permission: \(AudioCapturePermission.status)\n")
    }
    let objects = AudioObjectID.system.readObjectList(kAudioHardwarePropertyProcessObjectList)
        .filter { $0.read(kAudioProcessPropertyPID, default: pid_t(-1)) == pid }
    guard !objects.isEmpty else { finish("no audio process for pid \(pid)\n") }
    do {
        let tap = try AppTap(processes: objects, gain: 0.25, device: OutputDevice.current)
        Thread.sleep(forTimeInterval: 2)
        let peaks = tap.peaks
        tap.stop()
        finish("input peak: \(peaks.input)\noutput peak: \(peaks.output)\n")
    } catch {
        finish("error: \(error.localizedDescription)\n")
    }
}

let arguments = CommandLine.arguments
if arguments.count == 4, arguments[1] == "--selftest", let pid = pid_t(arguments[2]) {
    runSelfTest(pid: pid, report: arguments[3])
} else {
    MixletApp.main()
}
