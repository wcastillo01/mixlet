import AppKit

/// Audio often comes from a helper (browser renderers, WebKit's GPU process).
/// This maps any such process back to the app the user recognizes.
enum ProcessOwner {
    private typealias Responsible = @convention(c) (pid_t) -> pid_t

    private static let responsible: Responsible? = {
        guard let pointer = dlsym(UnsafeMutableRawPointer(bitPattern: -2),
                                  "responsibility_get_pid_responsible_for_pid") else { return nil }
        return unsafeBitCast(pointer, to: Responsible.self)
    }()

    static func application(for pid: pid_t) -> NSRunningApplication? {
        var candidates: [pid_t] = []
        if let owner = responsible?(pid), owner > 0 { candidates.append(owner) }
        var current = pid
        while current > 1, candidates.count < 8 {
            candidates.append(current)
            current = parent(of: current)
        }
        // Prefer apps with a Dock icon; fall back to menu bar apps. System daemons are skipped.
        let apps = candidates.compactMap { NSRunningApplication(processIdentifier: $0) }
        return apps.first { $0.activationPolicy == .regular }
            ?? apps.first { $0.activationPolicy == .accessory && $0.bundleURL?.path.hasPrefix("/System/") == false }
    }

    private static func parent(of pid: pid_t) -> pid_t {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return 0 }
        return info.kp_eproc.e_ppid
    }
}
