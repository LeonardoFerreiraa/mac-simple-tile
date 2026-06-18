import AppKit
import ApplicationServices
import SimpleTileCore

@MainActor
func focusedWindow() -> AXUIElement? {
    guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
    let appEl = AXUIElementCreateApplication(app.processIdentifier)
    var winRef: CFTypeRef?
    guard
        AXUIElementCopyAttributeValue(appEl, kAXFocusedWindowAttribute as CFString, &winRef)
            == .success,
        let ref = winRef
    else { return nil }
    return (ref as! AXUIElement)
}

func windowFrame(_ w: AXUIElement) -> CGRect? {
    var posRef: CFTypeRef?
    var sizeRef: CFTypeRef?
    guard
        AXUIElementCopyAttributeValue(w, kAXPositionAttribute as CFString, &posRef) == .success,
        let pRef = posRef,
        AXUIElementCopyAttributeValue(w, kAXSizeAttribute as CFString, &sizeRef) == .success,
        let sRef = sizeRef
    else { return nil }
    var pt = CGPoint.zero
    var sz = CGSize.zero
    guard
        AXValueGetValue((pRef as! AXValue), .cgPoint, &pt),
        AXValueGetValue((sRef as! AXValue), .cgSize, &sz)
    else { return nil }
    return CGRect(origin: pt, size: sz)
}

func isWindowFullscreen(_ w: AXUIElement, screenFrame: CGRect) -> Bool {
    var attrRef: CFTypeRef?
    if AXUIElementCopyAttributeValue(w, "AXFullScreen" as CFString, &attrRef) == .success,
        let ref = attrRef,
        CFGetTypeID(ref) == CFBooleanGetTypeID(),
        CFBooleanGetValue((ref as! CFBoolean))
    {
        return true
    }
    guard let frame = windowFrame(w) else { return false }
    return Geometry.isFullscreen(windowFrame: frame, screenFrame: screenFrame)
}

struct AXWindowMover: WindowMover {
    let window: AXUIElement

    func apply(_ axRect: CGRect) -> Bool {
        var pt = CGPoint(x: axRect.minX, y: axRect.minY)
        var sz = CGSize(width: axRect.width, height: axRect.height)
        guard let setPosVal = AXValueCreate(.cgPoint, &pt),
            let setSizeVal = AXValueCreate(.cgSize, &sz)
        else { return false }

        _ = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, setPosVal)
        _ = AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, setSizeVal)
        _ = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, setPosVal)

        var rPosRef: CFTypeRef?
        var rSizeRef: CFTypeRef?
        guard
            AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &rPosRef)
                == .success,
            let rp = rPosRef,
            AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &rSizeRef)
                == .success,
            let rs = rSizeRef
        else { return false }
        var readPt = CGPoint.zero
        var readSz = CGSize.zero
        guard
            AXValueGetValue((rp as! AXValue), .cgPoint, &readPt),
            AXValueGetValue((rs as! AXValue), .cgSize, &readSz)
        else { return false }
        let tol: CGFloat = 2.0
        return abs(readPt.x - pt.x) <= tol && abs(readPt.y - pt.y) <= tol
            && abs(readSz.width - sz.width) <= tol && abs(readSz.height - sz.height) <= tol
    }
}

struct RealScreenProvider: ScreenProvider {
    let primaryHeight: CGFloat

    let allFrames: [CGRect]
    private let visibleFrames: [CGRect]

    @MainActor
    init() {
        let screens = NSScreen.screens
        primaryHeight = screens.first?.frame.height ?? 0
        allFrames = screens.map { $0.frame }
        visibleFrames = screens.map { $0.visibleFrame }
    }

    func visibleFrame(screenIndex: Int) -> CGRect {
        guard screenIndex < visibleFrames.count else { return visibleFrames.first ?? .zero }
        return visibleFrames[screenIndex]
    }
}

func pickScreenIndex(forAXWindowRect axRect: CGRect, provider: RealScreenProvider) -> Int {
    let cocoaY = provider.primaryHeight - (axRect.minY + axRect.height)
    let cocoaRect = CGRect(x: axRect.minX, y: cocoaY, width: axRect.width, height: axRect.height)
    return Geometry.pickScreenIndex(windowRect: cocoaRect, screenFrames: provider.allFrames)
}
