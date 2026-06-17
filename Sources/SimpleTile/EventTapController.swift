import CoreGraphics
import Foundation
import SimpleTileCore

// ANSI keycode → digit 1-9 (from HIToolbox/Events.h kVK_ANSI_1..9)
private let kDigitKeyCodes: [UInt32: Int] = [
    18: 1, 19: 2, 20: 3, 21: 4, 23: 5, 22: 6, 26: 7, 28: 8, 25: 9,
]

// Module-level nonisolated globals for the C callback (always on main thread in practice).
nonisolated(unsafe) private var _tapCancelKeyCode: UInt32 = 53  // kVK_Escape
nonisolated(unsafe) private var _tapPort: CFMachPort?
nonisolated(unsafe) private var _tapOnKey: ((KeyInput) -> Void)?

// Non-capturing @convention(c) CGEventTap callback.
private let _tapCallback: CGEventTapCallBack = { _, type, event, _ in
    // Re-enable tap if the system disabled it.
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let p = _tapPort { CGEvent.tapEnable(tap: p, enable: true) }
        return Unmanaged.passRetained(event)
    }

    guard type == .keyDown else { return Unmanaged.passRetained(event) }

    // Pass through events with cmd or ctrl held — system shortcuts must work.
    let flags = event.flags
    guard !flags.contains(.maskCommand), !flags.contains(.maskControl) else {
        return Unmanaged.passRetained(event)
    }

    let kc = UInt32(event.getIntegerValueField(.keyboardEventKeycode))
    let input: KeyInput
    if kc == _tapCancelKeyCode {
        input = .cancel
    } else if let n = kDigitKeyCodes[kc] {
        input = .number(n)
    } else {
        input = .other
    }

    // Deliver on the main actor (tap runs on main run loop, so this is synchronous).
    MainActor.assumeIsolated { _tapOnKey?(input) }
    return nil  // Swallow the event.
}

/// Creates and manages a CGEventTap for the armed-capture phase.
/// Only one instance should be active at a time.
@MainActor
final class EventTapController {
    private var runLoopSource: CFRunLoopSource?

    /// Installs the tap and starts delivering key events to `onKey`.
    func start(cancelKeyCode: UInt32, onKey: @escaping (KeyInput) -> Void) {
        stop()
        _tapCancelKeyCode = cancelKeyCode
        _tapOnKey = onKey

        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        guard
            let tap = CGEvent.tapCreate(
                tap: .cgSessionEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: mask,
                callback: _tapCallback,
                userInfo: nil
            )
        else { return }
        _tapPort = tap

        let src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = src
        CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    /// Disables the tap and removes it from the run loop.
    func stop() {
        if let tap = _tapPort {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let src = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes)
            }
            _tapPort = nil
        }
        runLoopSource = nil
        _tapOnKey = nil
    }
}
