import CoreAudio
import Foundation

extension AudioObjectID {
    static let system = AudioObjectID(kAudioObjectSystemObject)

    private func address(_ selector: AudioObjectPropertySelector,
                         _ scope: AudioObjectPropertyScope) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    /// Reads a fixed-size, plain-data property.
    func read<T>(_ selector: AudioObjectPropertySelector,
                 scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                 default value: T) -> T {
        var address = address(selector, scope)
        var size = UInt32(MemoryLayout<T>.size)
        var result = value
        let status = withUnsafeMutablePointer(to: &result) {
            AudioObjectGetPropertyData(self, &address, 0, nil, &size, $0)
        }
        return status == noErr ? result : value
    }

    func readString(_ selector: AudioObjectPropertySelector) -> String? {
        var address = address(selector, kAudioObjectPropertyScopeGlobal)
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var result: Unmanaged<CFString>?
        let status = AudioObjectGetPropertyData(self, &address, 0, nil, &size, &result)
        guard status == noErr else { return nil }
        return result?.takeRetainedValue() as String?
    }

    func readObjectList(_ selector: AudioObjectPropertySelector) -> [AudioObjectID] {
        var address = address(selector, kAudioObjectPropertyScopeGlobal)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(self, &address, 0, nil, &size) == noErr else { return [] }
        var list = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(self, &address, 0, nil, &size, &list) == noErr else { return [] }
        return Array(list.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }

    /// Calls `handler` on the main queue whenever the property changes.
    func observe(_ selector: AudioObjectPropertySelector, _ handler: @escaping () -> Void) {
        var address = address(selector, kAudioObjectPropertyScopeGlobal)
        AudioObjectAddPropertyListenerBlock(self, &address, .main) { _, _ in handler() }
    }
}

enum OutputDevice {
    static var current: AudioObjectID {
        AudioObjectID.system.read(kAudioHardwarePropertyDefaultOutputDevice,
                                  default: AudioObjectID(kAudioObjectUnknown))
    }
}
