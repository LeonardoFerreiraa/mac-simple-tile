import CoreGraphics
import Foundation
import SimpleTileCore

private let kDigitKeyCodes: [UInt32: Int] = [
    18: 1, 19: 2, 20: 3, 21: 4, 23: 5, 22: 6, 26: 7, 28: 8, 25: 9,
]

nonisolated(unsafe) private var _tapCancelKeyCode: UInt32 = 53
nonisolated(unsafe) private var _tapPort: CFMachPort?
nonisolated(unsafe) private var _tapOnKey: ((KeyInput) -> Void)?

private let _tapCallback: CGEventTapCallBack = { _, type, event, _ in

    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let p = _tapPort { CGEvent.tapEnable(tap: p, enable: true) }
        return Unmanaged.passRetained(event)
    }

    guard type == .keyDown else { return Unmanaged.passRetained(event) }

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

    MainActor.assumeIsolated { _tapOnKey?(input) }
    return nil
}

@MainActor
final class EventTapController {
    private var runLoopSource: CFRunLoopSource?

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
