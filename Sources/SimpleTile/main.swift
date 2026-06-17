import AppKit
import Foundation
import SimpleTileCore

let args = Array(CommandLine.arguments.dropFirst())

switch args.first {
case "version", "--version":
    print("mac-simple-tile \(SimpleTileCore.version)")

case "validate":
    let path: URL
    if let explicit = args.dropFirst().first {
        path = URL(fileURLWithPath: explicit)
    } else {
        path = resolveConfigPath().path
    }

    let toml: String
    do {
        toml = try String(contentsOf: path, encoding: .utf8)
    } catch {
        fputs("Error reading \(path.path): \(error.localizedDescription)\n", stderr)
        exit(1)
    }

    switch Config.parse(toml: toml) {
    case .success(let cfg):
        print("OK — \(cfg.positions.count) positions, grid \(cfg.grid.cols)×\(cfg.grid.rows)")
        exit(0)
    case .failure(let err):
        switch err {
        case .parse(let msg, let line):
            if let l = line {
                fputs("Parse error at line \(l): \(msg)\n", stderr)
            } else {
                fputs("Parse error: \(msg)\n", stderr)
            }
        case .gridInvalid(let msg):
            fputs("Invalid grid: \(msg)\n", stderr)
        case .positionOutOfBounds(let key):
            fputs("positionOutOfBounds: position \(key) exceeds grid bounds\n", stderr)
        case .positionInvalidDims(let key):
            fputs("Invalid dims for position \(key)\n", stderr)
        case .badColor(let s):
            fputs("Bad color: \(s)\n", stderr)
        case .badChord(let field):
            fputs("Bad chord for field '\(field)'\n", stderr)
        case .positionKeyOutOfRange(let key):
            fputs("Position key out of range: \(key)\n", stderr)
        }
        exit(1)
    }

case "apply":
    guard let nStr = args.dropFirst().first, let n = Int(nStr), n >= 1, n <= 9 else {
        fputs("Usage: mac-simple-tile apply <1-9>\n", stderr)
        exit(1)
    }
    let (cfg, _) = loadConfig()
    guard let win = focusedWindow() else {
        print("no focused window")
        exit(1)
    }
    guard let axWinFrame = windowFrame(win) else {
        fputs("could not read window frame\n", stderr)
        exit(1)
    }
    let provider = RealScreenProvider()
    let screenIdx = pickScreenIndex(forAXWindowRect: axWinFrame, provider: provider)
    let screenFrameAX = Geometry.axRect(
        fromCocoaRect: provider.allFrames[screenIdx],
        primaryHeight: provider.primaryHeight
    )
    if isWindowFullscreen(win, screenFrame: screenFrameAX) {
        print("focused window is fullscreen")
        exit(1)
    }
    guard let position = cfg.positions[n] else {
        print("no position \(n)")
        exit(1)
    }
    let cocoaRect = Geometry.cellRect(
        position: position,
        grid: cfg.grid,
        visibleFrame: provider.visibleFrame(screenIndex: screenIdx)
    )
    let axRect = Geometry.axRect(fromCocoaRect: cocoaRect, primaryHeight: provider.primaryHeight)
    let mover = AXWindowMover(window: win)
    if mover.apply(axRect) {
        print(
            "applied: x=\(Int(axRect.minX)) y=\(Int(axRect.minY)) w=\(Int(axRect.width)) h=\(Int(axRect.height))"
        )
        exit(0)
    } else {
        print("failed: read-back mismatch (window may be fixed-size or reject the move)")
        exit(1)
    }

default:
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
