import Carbon
import Foundation
import SimpleTileCore

nonisolated(unsafe) private var _hotKeyRef: EventHotKeyRef?
nonisolated(unsafe) private var _hotKeyEventRef: EventHandlerRef?
nonisolated(unsafe) private var _hotKeyFire: (() -> Void)?

private let _hotKeyCallback: EventHandlerUPP = { _, _, _ -> OSStatus in

    MainActor.assumeIsolated { _hotKeyFire?() }
    return noErr
}

@MainActor
func registerArmHotKey(chord: Chord, notifier: any Notifier, handler: @escaping () -> Void) {
    unregisterArmHotKey()
    _hotKeyFire = handler

    var spec = EventTypeSpec(
        eventClass: OSType(kEventClassKeyboard),
        eventKind: OSType(kEventHotKeyPressed)
    )
    let hkID = EventHotKeyID(signature: 0x4D53_4954, id: 1)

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
    log.error(
        "RegisterEventHotKey keyCode=\(chord.keyCode) modifiers=\(chord.modifiers, format: .hex) err=\(err)"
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
