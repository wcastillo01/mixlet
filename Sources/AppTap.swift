import CoreAudio
import Foundation

/// State shared with the real-time audio thread. Plain memory only: no locks, no allocation.
struct RenderState {
    var targetGain: Float
    var currentGain: Float
    var leftChannel: Int
    var rightChannel: Int
    var inputPeak: Float
    var outputPeak: Float
}

/// Taps one app's audio, mutes its direct path to the speakers, and replays it
/// to the default output device at the chosen gain.
final class AppTap {
    let processes: [AudioObjectID]
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private let state: UnsafeMutablePointer<RenderState>

    var gain: Float {
        get { state.pointee.targetGain }
        set { state.pointee.targetGain = newValue }
    }

    /// Loudest samples seen since start (used by the self-test).
    var peaks: (input: Float, output: Float) { (state.pointee.inputPeak, state.pointee.outputPeak) }

    struct Failure: LocalizedError {
        let step: String
        let status: OSStatus
        var errorDescription: String? { "\(step) failed (error \(status))" }
    }

    init(processes: [AudioObjectID], gain: Float, device: AudioObjectID) throws {
        self.processes = processes
        state = .allocate(capacity: 1)
        state.initialize(to: RenderState(targetGain: gain, currentGain: gain,
                                         leftChannel: 0, rightChannel: 1,
                                         inputPeak: 0, outputPeak: 0))
        do {
            try start(device: device)
        } catch {
            stop()
            throw error
        }
    }

    deinit {
        stop()
        state.deallocate()
    }

    private func check(_ status: OSStatus, _ step: String) throws {
        if status != noErr { throw Failure(step: step, status: status) }
    }

    private func start(device: AudioObjectID) throws {
        guard let deviceUID = device.readString(kAudioDevicePropertyDeviceUID) else {
            throw Failure(step: "Finding the output device", status: kAudioHardwareBadDeviceError)
        }

        var stereo: (UInt32, UInt32) = (1, 2)
        stereo = device.read(kAudioDevicePropertyPreferredChannelsForStereo,
                             scope: kAudioObjectPropertyScopeOutput, default: stereo)
        state.pointee.leftChannel = max(0, Int(stereo.0) - 1)
        state.pointee.rightChannel = max(0, Int(stereo.1) - 1)

        let description = CATapDescription(stereoMixdownOfProcesses: processes)
        description.uuid = UUID()
        description.name = "Volume Mixer"
        description.isPrivate = true
        description.muteBehavior = .mutedWhenTapped
        try check(AudioHardwareCreateProcessTap(description, &tapID), "Creating the audio tap")

        let composition: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Volume Mixer",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: deviceUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[
                kAudioSubDeviceUIDKey: deviceUID,
                // Don't open the device's microphone (keeps headsets in high-quality mode).
                kAudioSubDeviceInputChannelsKey: 0,
            ]],
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapUIDKey: description.uuid.uuidString,
                kAudioSubTapDriftCompensationKey: true,
            ]],
        ]
        try check(AudioHardwareCreateAggregateDevice(composition as CFDictionary, &aggregateID),
                  "Creating the playback device")

        let state = self.state
        try check(AudioDeviceCreateIOProcIDWithBlock(&procID, aggregateID, nil) { _, input, _, output, _ in
            AppTap.render(input: input, output: output, state: state)
        }, "Creating the audio callback")
        try check(AudioDeviceStart(aggregateID, procID), "Starting playback")
    }

    func stop() {
        if aggregateID != kAudioObjectUnknown {
            if let procID {
                AudioDeviceStop(aggregateID, procID)
                AudioDeviceDestroyIOProcID(aggregateID, procID)
            }
            AudioHardwareDestroyAggregateDevice(aggregateID)
        }
        if tapID != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tapID)
        }
        procID = nil
        aggregateID = AudioObjectID(kAudioObjectUnknown)
        tapID = AudioObjectID(kAudioObjectUnknown)
    }

    /// Real-time thread. The tap's stream is the last input buffer (interleaved Float32 stereo).
    private static func render(input: UnsafePointer<AudioBufferList>,
                               output: UnsafeMutablePointer<AudioBufferList>,
                               state: UnsafeMutablePointer<RenderState>) {
        let inputs = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        let outputs = UnsafeMutableAudioBufferListPointer(output)
        for buffer in outputs {
            if let data = buffer.mData { memset(data, 0, Int(buffer.mDataByteSize)) }
        }
        guard inputs.count > 0 else { return }
        let source = inputs[inputs.count - 1]
        guard let sourceData = source.mData?.assumingMemoryBound(to: Float.self),
              source.mNumberChannels > 0 else { return }
        let sourceChannels = Int(source.mNumberChannels)
        let frames = Int(source.mDataByteSize) / (MemoryLayout<Float>.size * sourceChannels)
        guard frames > 0 else { return }

        // Ramp toward the target across the buffer so slider moves don't click.
        let startGain = state.pointee.currentGain
        let step = (state.pointee.targetGain - startGain) / Float(frames)
        let left = state.pointee.leftChannel
        let right = state.pointee.rightChannel
        var inputPeak = state.pointee.inputPeak
        var outputPeak = state.pointee.outputPeak

        var firstChannel = 0
        for buffer in outputs {
            let channels = Int(buffer.mNumberChannels)
            defer { firstChannel += channels }
            guard channels > 0, let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
            let count = min(frames, Int(buffer.mDataByteSize) / (MemoryLayout<Float>.size * channels))
            for channel in 0..<channels {
                let absolute = firstChannel + channel
                let sourceChannel: Int
                if absolute == left {
                    sourceChannel = 0
                } else if absolute == right {
                    sourceChannel = min(1, sourceChannels - 1)
                } else {
                    continue
                }
                for frame in 0..<count {
                    let sample = sourceData[frame * sourceChannels + sourceChannel]
                    let scaled = sample * (startGain + step * Float(frame + 1))
                    data[frame * channels + channel] = scaled
                    inputPeak = max(inputPeak, abs(sample))
                    outputPeak = max(outputPeak, abs(scaled))
                }
            }
        }
        state.pointee.currentGain = state.pointee.targetGain
        state.pointee.inputPeak = inputPeak
        state.pointee.outputPeak = outputPeak
    }
}
