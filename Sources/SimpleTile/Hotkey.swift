import Carbon
import Foundation
import SimpleTileCore

// Module-level nonisolated globals — accessed only on the main thread in practice.
// nonisolated(unsafe) suppresses Swift 6 actor-isolation checking.
nonisolated(unsafe) private var _hotKeyRef: EventHotKeyRef?
nonisolated(unsafe) private var _hotKeyEventRef: EventHandlerRef?
nonisolated(unsafe) private var _hotKeyFire: (() -> Void)?

// Non-capturing @convention(c) callback for Carbon InstallEventHandler.
private let _hotKeyCallback: EventHandlerUPP = { _, _, _ -> OSStatus in
    // Carbon delivers this on the main thread (GetApplicationEventTarget target).
    MainActor.assumeIsolated { _hotKeyFire?() }
    return noErr
}

/// Registers the arm hotkey via Carbon RegisterEventHotKey.
/// On failure, falls back to the default cmd+alt+space chord.
@MainActor
func registerArmHotKey(chord: Chord, notifier: any Notifier, handler: @escaping () -> Void) {
    unregisterArmHotKey()
    _hotKeyFire = handler

    var spec = EventTypeSpec(
        eventClass: OSType(kEventClassKeyboard),
        eventKind: OSType(kEventHotKeyPressed)
    )
    let hkID = EventHotKeyID(signature: 0x4D53_4954, id: 1)  // 'MSIT'

    var evtRef: EventHandlerRef?
    let instErr = InstallEventHandler(
        GetApplicationEventTarget(),
        _hotKeyCallback,
        1,
        &spec,
        nil,
        &evtRef
    )
    guard instErr == noErr else {
        notifier.notify(
            title: "Hotkey",
            body: "Failed to install event handler (err \(instErr))"
        )
        return
    }
    _hotKeyEventRef = evtRef

    if !_doRegisterHotKey(chord: chord, id: hkID) {
        notifier.notify(
            title: "Hotkey",
            body: "Could not register arm chord — falling back to cmd+alt+space"
        )
        // Force-unwrap safe: validated constants.
        // swiftlint:disable:next force_try
        let fallback = try! ChordParser.parseChord("cmd+alt+space").get()
        _ = _doRegisterHotKey(chord: fallback, id: hkID)
    }
}

private func _doRegisterHotKey(chord: Chord, id: EventHotKeyID) -> Bool {
    var ref: EventHotKeyRef?
    let err = RegisterEventHotKey(
        chord.keyCode,
        chord.modifiers,
        id,
        GetApplicationEventTarget(),
        0,
        &ref
    )
    guard err == noErr else { return false }
    _hotKeyRef = ref
    return true
}

@MainActor
func unregisterArmHotKey() {
    if let r = _hotKeyRef {
        UnregisterEventHotKey(r)
        _hotKeyRef = nil
    }
    if let r = _hotKeyEventRef {
        RemoveEventHandler(r)
        _hotKeyEventRef = nil
    }
    _hotKeyFire = nil
}
