import AppKit
import Sparkle

/// Automatic updates. Stays off in builds that have no update signing key.
final class Updates: NSObject, SPUUpdaterDelegate {
    static let shared = Updates()
    private var controller: SPUStandardUpdaterController?

    var isAvailable: Bool { controller != nil }

    func start() {
        guard Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil else { return }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self,
                                                  userDriverDelegate: nil)
    }

    func checkNow() {
        NSApp.activate(ignoringOtherApps: true)   // menu bar apps aren't frontmost
        controller?.checkForUpdates(nil)
    }

    /// A menu bar app is rarely quit, so install a downloaded update right away
    /// and relaunch instead of waiting for quit.
    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
                 immediateInstallationBlock: @escaping () -> Void) -> Bool {
        DispatchQueue.main.async(execute: immediateInstallationBlock)
        return true
    }
}
