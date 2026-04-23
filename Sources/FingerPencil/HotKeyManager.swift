import Carbon

private var _onHotKey: (() -> Void)?

// Global C-compatible function — no captures allowed here.
private func carbonHandler(
    _ callRef: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    _onHotKey?()
    return noErr
}

final class HotKeyManager {
    var onToggle: (() -> Void)?
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?

    /// Registers ⌘⇧D as the global toggle shortcut.
    func register(keyCode: UInt32 = 0x02, modifiers: UInt32 = UInt32(cmdKey | shiftKey)) {
        _onHotKey = { [weak self] in self?.onToggle?() }

        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind:  UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(GetApplicationEventTarget(), carbonHandler, 1, &spec, nil, &handlerRef)

        let hkID = EventHotKeyID(signature: fourCC("FPCL"), id: 1)
        RegisterEventHotKey(keyCode, modifiers, hkID, GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    deinit {
        if let ref = hotKeyRef  { UnregisterEventHotKey(ref) }
        if let ref = handlerRef { RemoveEventHandler(ref) }
    }
}

private func fourCC(_ s: String) -> FourCharCode {
    s.utf8.reduce(0) { $0 << 8 + FourCharCode($1) }
}
