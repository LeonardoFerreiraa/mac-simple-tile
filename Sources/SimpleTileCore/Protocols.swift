import CoreGraphics

public protocol WindowMover {
    func apply(_ axRect: CGRect) -> Bool
}

public protocol ScreenProvider {
    var primaryHeight: CGFloat { get }
    func visibleFrame(screenIndex: Int) -> CGRect
}

@MainActor
public protocol Notifier {
    func beep()
    func notify(title: String, body: String)
}

@MainActor
public protocol HUDController {
    func showArmed(screenIndex: Int)
    func flashError()
    func hide()
}
