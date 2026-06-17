import CoreGraphics

public struct TargetContext {
    public let screenIndex: Int

    public init(screenIndex: Int) {
        self.screenIndex = screenIndex
    }
}

public enum KeyInput {
    case number(Int)
    case cancel
    case other
}

@MainActor
public final class ArmedStateMachine {
    private let config: Config
    private let mover: any WindowMover
    private let screenProvider: any ScreenProvider
    private let notifier: any Notifier
    private let hud: any HUDController

    public private(set) var isArmed: Bool = false
    private var target: TargetContext?

    public init(
        config: Config,
        mover: any WindowMover,
        screenProvider: any ScreenProvider,
        notifier: any Notifier,
        hud: any HUDController
    ) {
        self.config = config
        self.mover = mover
        self.screenProvider = screenProvider
        self.notifier = notifier
        self.hud = hud
    }

    public func arm(target: TargetContext?) {
        guard let target else {
            notifier.beep()
            return
        }
        if isArmed {
            hud.hide()
            isArmed = false
            self.target = nil
            return
        }
        self.target = target
        isArmed = true
        hud.showArmed(screenIndex: target.screenIndex)
    }

    public func handleKey(_ key: KeyInput) {
        guard isArmed, let target else { return }
        switch key {
        case .cancel:
            hud.hide()
            isArmed = false
            self.target = nil
        case .other:
            break
        case .number(let n):
            guard let position = config.positions[n] else { return }
            let vf = screenProvider.visibleFrame(screenIndex: target.screenIndex)
            let cocoaRect = Geometry.cellRect(
                position: position,
                grid: config.grid,
                visibleFrame: vf
            )
            let axRect = Geometry.axRect(
                fromCocoaRect: cocoaRect,
                primaryHeight: screenProvider.primaryHeight
            )
            if mover.apply(axRect) {
                hud.hide()
                isArmed = false
                self.target = nil
            } else {
                hud.flashError()
            }
        }
    }

    public func screenParametersChanged() {
        guard isArmed else { return }
        hud.hide()
        isArmed = false
        target = nil
    }
}
