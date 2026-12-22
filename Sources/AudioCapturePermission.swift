import Foundation

/// macOS gates process taps behind "System Audio Recording". Without it a tap delivers
/// silence while still muting the app, so we check before tapping anything.
/// There is no public status API, so this looks up the TCC functions at run time.
enum AudioCapturePermission {
    enum Status { case granted, denied, undetermined }

    private typealias Preflight = @convention(c) (CFString, CFDictionary?) -> Int
    private typealias Request = @convention(c) (CFString, CFDictionary?, @escaping @convention(block) (Bool) -> Void) -> Void

    private static let service = "kTCCServiceAudioCapture" as CFString
    private static let handle = dlopen("/System/Library/PrivateFrameworks/TCC.framework/Versions/A/TCC", RTLD_NOW)

    private static func symbol<T>(_ name: String, as type: T.Type) -> T? {
        guard let handle, let pointer = dlsym(handle, name) else { return nil }
        return unsafeBitCast(pointer, to: type)
    }

    static var status: Status {
        guard let preflight = symbol("TCCAccessPreflight", as: Preflight.self) else { return .undetermined }
        switch preflight(service, nil) {
        case 0: return .granted
        case 1: return .denied
        default: return .undetermined
        }
    }

    /// Shows the system prompt if the user hasn't decided yet.
    static func request(_ completion: @escaping (Bool) -> Void) {
        guard let request = symbol("TCCAccessRequest", as: Request.self) else { return completion(false) }
        request(service, nil) { granted in
            DispatchQueue.main.async { completion(granted) }
        }
    }
}
