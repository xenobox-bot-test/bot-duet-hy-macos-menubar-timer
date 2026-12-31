import Carbon.HIToolbox

@MainActor
public final class GlobalHotKey {
    static let signature = OSType(0x504F_4D4F)

    private let id: UInt32
    private let action: @MainActor () -> Void
    private var hotKey: EventHotKeyRef?
    public private(set) var isRegistered = false
    private var handler: EventHandlerRef?

    public init(keyCode: Int, modifiers: Int, action: @escaping @MainActor () -> Void) {
        id = Self.id(keyCode: keyCode, modifiers: modifiers)
        self.action = action
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, context in
                guard let context else { return OSStatus(eventNotHandledErr) }
                let hotKey = Unmanaged<GlobalHotKey>.fromOpaque(context).takeUnretainedValue()
                var pressed = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &pressed
                )
                return MainActor.assumeIsolated {
                    guard status == noErr, pressed.id == hotKey.id else { return OSStatus(eventNotHandledErr) }
                    hotKey.action()
                    return noErr
                }
            },
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &handler
        )
        isRegistered = RegisterEventHotKey(
            UInt32(keyCode),
            UInt32(modifiers),
            EventHotKeyID(signature: Self.signature, id: id),
            GetApplicationEventTarget(),
            0,
            &hotKey
        ) == noErr
    }

    static func id(keyCode: Int, modifiers: Int) -> UInt32 {
        UInt32(modifiers << 8 | keyCode)
    }

    deinit {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
    }
}
