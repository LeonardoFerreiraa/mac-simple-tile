import AppKit
import QuartzCore
import SimpleTileCore

// MARK: - Border content view

@MainActor
private final class BorderView: NSView {
    var strokeColor: CGColor = NSColor.systemBlue.cgColor {
        didSet { shapeLayer.strokeColor = strokeColor }
    }

    private let shapeLayer = CAShapeLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        shapeLayer.fillColor = nil
        shapeLayer.strokeColor = strokeColor
        layer?.addSublayer(shapeLayer)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        updatePath()
    }

    func configure(borderWidth: CGFloat) {
        shapeLayer.lineWidth = borderWidth
        updatePath()
    }

    private func updatePath() {
        let inset = shapeLayer.lineWidth / 2
        let path = NSBezierPath(rect: bounds.insetBy(dx: inset, dy: inset))
        shapeLayer.path = path.cgPath
    }
}

// MARK: - NSBezierPath → CGPath

extension NSBezierPath {
    fileprivate var cgPath: CGPath {
        let path = CGMutablePath()
        var pts = [CGPoint](repeating: .zero, count: 3)
        for i in 0..<elementCount {
            switch element(at: i, associatedPoints: &pts) {
            case .moveTo: path.move(to: pts[0])
            case .lineTo: path.addLine(to: pts[0])
            case .curveTo: path.addCurve(to: pts[2], control1: pts[0], control2: pts[1])
            case .closePath: path.closeSubpath()
            default: break
            }
        }
        return path
    }
}

// MARK: - BorderWindow

@MainActor
private final class BorderWindow: NSWindow {
    let borderView: BorderView

    init(screen: NSScreen, borderWidth: CGFloat, color: CGColor) {
        borderView = BorderView(frame: NSRect(origin: .zero, size: screen.frame.size))
        // Use the 4-arg designated initializer. The 5-arg `…screen:` convenience
        // initializer re-dispatches to the designated init on this subclass,
        // which traps (SIGTRAP) because the subclass doesn't implement it.
        // contentRect is already in global screen coordinates, so passing the
        // target screen's frame positions the window on that screen.
        super.init(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        setFrame(screen.frame, display: false)
        // NSWindow defaults isReleasedWhenClosed to true; combined with ARC's
        // own reference that double-frees on close() → EXC_BAD_ACCESS on the
        // next autorelease-pool drain. Let ARC be the sole owner.
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        ignoresMouseEvents = true
        level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

        borderView.strokeColor = color
        borderView.configure(borderWidth: borderWidth)
        contentView = borderView
    }
}

// MARK: - RealHUD

@MainActor
public final class RealHUD: HUDController {
    private let config: HUDConfig
    private var window: BorderWindow?

    public init(config: HUDConfig) {
        self.config = config
    }

    public func showArmed(screenIndex: Int) {
        let screens = NSScreen.screens
        guard screenIndex < screens.count else { return }
        let screen = screens[screenIndex]
        let color = cgColor(from: config.borderColor)
        let win = BorderWindow(
            screen: screen,
            borderWidth: CGFloat(config.borderWidth),
            color: color
        )
        self.window = win

        if config.fadeMs > 0 {
            win.alphaValue = 0
            win.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = Double(config.fadeMs) / 1000.0
                MainActor.assumeIsolated { win.animator().alphaValue = 1 }
            }
        } else {
            win.orderFrontRegardless()
        }
    }

    public func flashError() {
        guard let win = window else { return }
        let armedColor = cgColor(from: config.borderColor)
        win.borderView.strokeColor = NSColor.systemRed.cgColor
        let duration = 0.15
        NSAnimationContext.runAnimationGroup(
            { ctx in
                ctx.duration = duration
                MainActor.assumeIsolated { win.animator().alphaValue = 0.3 }
            },
            completionHandler: {
                MainActor.assumeIsolated {
                    NSAnimationContext.runAnimationGroup(
                        { ctx in
                            ctx.duration = duration
                            MainActor.assumeIsolated { win.animator().alphaValue = 1 }
                        },
                        completionHandler: {
                            MainActor.assumeIsolated {
                                win.borderView.strokeColor = armedColor
                            }
                        }
                    )
                }
            }
        )
    }

    public func hide() {
        guard let win = window else { return }
        window = nil

        if config.fadeMs > 0 {
            NSAnimationContext.runAnimationGroup(
                { ctx in
                    ctx.duration = Double(config.fadeMs) / 1000.0
                    MainActor.assumeIsolated { win.animator().alphaValue = 0 }
                },
                completionHandler: {
                    MainActor.assumeIsolated { win.close() }
                }
            )
        } else {
            win.close()
        }
    }

    private func cgColor(from rgba: RGBA) -> CGColor {
        CGColor(
            red: CGFloat(rgba.r),
            green: CGFloat(rgba.g),
            blue: CGFloat(rgba.b),
            alpha: CGFloat(rgba.a)
        )
    }
}
