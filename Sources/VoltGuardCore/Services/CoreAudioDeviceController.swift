import AudioToolbox
import CoreAudio
import Foundation

public struct AudioOutputSnapshot: Sendable, Equatable {
    public let deviceID: AudioDeviceID
    public let volume: Float32?
    public let isMuted: Bool?

    public init(deviceID: AudioDeviceID, volume: Float32?, isMuted: Bool?) {
        self.deviceID = deviceID
        self.volume = volume
        self.isMuted = isMuted
    }
}

/// Low-level CoreAudio HAL controller for routing audio to built-in speakers,
/// overriding mute, enforcing maximum volume, and restoring the user's original state.
public final class CoreAudioDeviceController {
    public init() {}

    public func captureSnapshot() -> AudioOutputSnapshot? {
        guard let currentDevice = defaultOutputDeviceID() else {
            return nil
        }
        return AudioOutputSnapshot(
            deviceID: currentDevice,
            volume: volume(for: currentDevice),
            isMuted: isMuted(for: currentDevice)
        )
    }

    public func restore(_ snapshot: AudioOutputSnapshot) {
        _ = setDefaultOutputDevice(snapshot.deviceID)
        if let volume = snapshot.volume {
            setVolume(volume, for: snapshot.deviceID)
        }
        if let isMuted = snapshot.isMuted {
            setMuted(isMuted, for: snapshot.deviceID)
        }
    }

    public func enforceMaximumOutput(forceBuiltInSpeakers: Bool, lockMaxVolume: Bool) {
        var targetDevice = defaultOutputDeviceID()

        if forceBuiltInSpeakers, let builtIn = builtInSpeakerDeviceID() {
            if targetDevice != builtIn {
                _ = setDefaultOutputDevice(builtIn)
            }
            targetDevice = builtIn
        }

        guard let device = targetDevice else { return }

        if lockMaxVolume {
            setMuted(false, for: device)
            setVolume(1.0, for: device)
        }
    }

    public func defaultOutputDeviceID() -> AudioDeviceID? {
        var deviceID = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        guard status == noErr, deviceID != kAudioObjectUnknown else {
            return nil
        }
        return deviceID
    }

    @discardableResult
    public func setDefaultOutputDevice(_ deviceID: AudioDeviceID) -> Bool {
        var mutableDeviceID = deviceID
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            size,
            &mutableDeviceID
        )
        return status == noErr
    }

    public func builtInSpeakerDeviceID() -> AudioDeviceID? {
        let outputDevices = allDeviceIDs().filter { hasOutputStreams($0) }

        // First preference: built-in transport whose name explicitly references speakers.
        if let builtInSpeakers = outputDevices.first(where: { device in
            transportType(for: device) == kAudioDeviceTransportTypeBuiltIn &&
            (deviceName(for: device)?.localizedCaseInsensitiveContains("speaker") == true)
        }) {
            return builtInSpeakers
        }

        // Second preference: any built-in output device that isn't explicitly headphones.
        if let builtInOutput = outputDevices.first(where: { device in
            transportType(for: device) == kAudioDeviceTransportTypeBuiltIn &&
            !(deviceName(for: device)?.localizedCaseInsensitiveContains("headphone") == true)
        }) {
            return builtInOutput
        }

        // Final fallback: any built-in output device.
        return outputDevices.first(where: { transportType(for: $0) == kAudioDeviceTransportTypeBuiltIn })
    }

    public func volume(for deviceID: AudioDeviceID) -> Float32? {
        var virtualAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(deviceID, &virtualAddress) {
            var level: Float32 = 0
            var size = UInt32(MemoryLayout<Float32>.size)
            let status = AudioObjectGetPropertyData(deviceID, &virtualAddress, 0, nil, &size, &level)
            if status == noErr {
                return level
            }
        }

        for element: UInt32 in [kAudioObjectPropertyElementMain, 1, 2] {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            guard AudioObjectHasProperty(deviceID, &address) else { continue }
            var level: Float32 = 0
            var size = UInt32(MemoryLayout<Float32>.size)
            let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &level)
            if status == noErr {
                return level
            }
        }

        return nil
    }

    public func setVolume(_ value: Float32, for deviceID: AudioDeviceID) {
        var clamped = max(0.0, min(1.0, value))
        let size = UInt32(MemoryLayout<Float32>.size)

        var virtualAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(deviceID, &virtualAddress) {
            var isSettable: DarwinBoolean = false
            if AudioObjectIsPropertySettable(deviceID, &virtualAddress, &isSettable) == noErr,
               isSettable.boolValue {
                _ = AudioObjectSetPropertyData(deviceID, &virtualAddress, 0, nil, size, &clamped)
                return
            }
        }

        for element: UInt32 in [kAudioObjectPropertyElementMain, 1, 2] {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            guard AudioObjectHasProperty(deviceID, &address) else { continue }
            var isSettable: DarwinBoolean = false
            if AudioObjectIsPropertySettable(deviceID, &address, &isSettable) == noErr,
               isSettable.boolValue {
                _ = AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &clamped)
            }
        }
    }

    public func isMuted(for deviceID: AudioDeviceID) -> Bool? {
        for element: UInt32 in [kAudioObjectPropertyElementMain, 1] {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            guard AudioObjectHasProperty(deviceID, &address) else { continue }
            var muted: UInt32 = 0
            var size = UInt32(MemoryLayout<UInt32>.size)
            let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &muted)
            if status == noErr {
                return muted != 0
            }
        }
        return nil
    }

    public func setMuted(_ muted: Bool, for deviceID: AudioDeviceID) {
        var muteValue: UInt32 = muted ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)

        for element: UInt32 in [kAudioObjectPropertyElementMain, 1, 2] {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            guard AudioObjectHasProperty(deviceID, &address) else { continue }
            var isSettable: DarwinBoolean = false
            if AudioObjectIsPropertySettable(deviceID, &address, &isSettable) == noErr,
               isSettable.boolValue {
                _ = AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &muteValue)
            }
        }
    }

    private func allDeviceIDs() -> [AudioDeviceID] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        var dataSize: UInt32 = 0
        let sizeStatus = AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize
        )
        guard sizeStatus == noErr, dataSize > 0 else { return [] }

        let count = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var devices = [AudioDeviceID](repeating: 0, count: count)
        let dataStatus = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize,
            &devices
        )
        return dataStatus == noErr ? devices : []
    }

    private func hasOutputStreams(_ deviceID: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )

        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &dataSize) == noErr,
              dataSize > 0
        else {
            return false
        }

        let buffer = UnsafeMutableRawPointer.allocate(
            byteCount: Int(dataSize),
            alignment: MemoryLayout<AudioBufferList>.alignment
        )
        defer { buffer.deallocate() }

        guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &dataSize, buffer) == noErr else {
            return false
        }

        let audioBufferList = UnsafeMutableAudioBufferListPointer(buffer.assumingMemoryBound(to: AudioBufferList.self))
        return audioBufferList.contains { $0.mNumberChannels > 0 }
    }

    private func transportType(for deviceID: AudioDeviceID) -> UInt32? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyTransportType,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var transport: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &transport)
        return status == noErr ? transport : nil
    }

    private func deviceName(for deviceID: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &name)
        guard status == noErr, let cfName = name?.takeUnretainedValue() else {
            return nil
        }
        return cfName as String
    }
}
