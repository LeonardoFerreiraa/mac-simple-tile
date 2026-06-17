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
    FileHandle.standardError.write(Data("not yet implemented\n".utf8))
    exit(1)

default:
    // No args → would launch the menubar app. Scaffold prints and exits.
    print("mac-simple-tile \(SimpleTileCore.version) (scaffold)")
}
