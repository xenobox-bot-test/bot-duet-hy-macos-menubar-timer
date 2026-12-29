import CoreAudio

enum SoundOutput {
    static var hasDevice: Bool {
        let device: AudioObjectID? = read(kAudioHardwarePropertyDefaultOutputDevice, of: system, from: kAudioObjectUnknown)
        return device != nil && device != kAudioObjectUnknown
    }

    static func isRunning(for process: pid_t) -> Bool? {
        guard #available(macOS 14.4, *) else { return nil }
        var pid = process
        let size = UInt32(MemoryLayout<pid_t>.size)
        let object: AudioObjectID? = withUnsafePointer(to: &pid) {
            read(kAudioHardwarePropertyTranslatePIDToProcessObject, of: system, from: kAudioObjectUnknown, with: $0, size)
        }
        guard let object else { return nil }
        guard object != kAudioObjectUnknown else { return false }
        let isRunning: UInt32? = read(kAudioProcessPropertyIsRunningOutput, of: object, from: 0)
        return isRunning.map { $0 != 0 }
    }

    private static let system = AudioObjectID(kAudioObjectSystemObject)

    private static func read<Value>(
        _ selector: AudioObjectPropertySelector,
        of object: AudioObjectID,
        from initial: Value,
        with qualifier: UnsafeRawPointer? = nil,
        _ qualifierSize: UInt32 = 0
    ) -> Value? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var value = initial
        var size = UInt32(MemoryLayout<Value>.size)
        let status = AudioObjectGetPropertyData(object, &address, qualifierSize, qualifier, &size, &value)
        return status == noErr ? value : nil
    }
}
