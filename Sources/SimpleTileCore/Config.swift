import Foundation
import TOMLKit

public struct RGBA: Equatable, Sendable {
    public let r: Double
    public let g: Double
    public let b: Double
    public let a: Double

    public init(r: Double, g: Double, b: Double, a: Double) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }
}

public struct GridConfig: Equatable, Sendable {
    public let cols: Int
    public let rows: Int
    public let gap: Double
    public let margin: Double

    public init(cols: Int, rows: Int, gap: Double, margin: Double) {
        self.cols = cols
        self.rows = rows
        self.gap = gap
        self.margin = margin
    }
}

public struct HUDConfig: Equatable, Sendable {
    public let borderColor: RGBA
    public let borderWidth: Double
    public let fadeMs: Int

    public init(borderColor: RGBA, borderWidth: Double, fadeMs: Int) {
        self.borderColor = borderColor
        self.borderWidth = borderWidth
        self.fadeMs = fadeMs
    }
}

public struct HotkeyConfig: Equatable, Sendable {
    public let arm: Chord
    public let cancel: Chord

    public init(arm: Chord, cancel: Chord) {
        self.arm = arm
        self.cancel = cancel
    }
}

public struct Position: Equatable, Sendable {
    public let label: String
    public let col: Int
    public let row: Int
    public let width: Int
    public let height: Int

    public init(label: String, col: Int, row: Int, width: Int, height: Int) {
        self.label = label
        self.col = col
        self.row = row
        self.width = width
        self.height = height
    }
}

public struct Config: Equatable, Sendable {
    public let grid: GridConfig
    public let hud: HUDConfig
    public let hotkey: HotkeyConfig
    public let positions: [Int: Position]

    public init(grid: GridConfig, hud: HUDConfig, hotkey: HotkeyConfig, positions: [Int: Position])
    {
        self.grid = grid
        self.hud = hud
        self.hotkey = hotkey
        self.positions = positions
    }
}

public enum ConfigError: Error, Equatable, Sendable {
    case parse(message: String, line: Int?)
    case gridInvalid(String)
    case positionOutOfBounds(key: Int)
    case positionInvalidDims(key: Int)
    case badColor(String)
    case badChord(field: String)
    case positionKeyOutOfRange(Int)
}

extension Config {
    public static func parseColor(_ s: String) -> Result<RGBA, ConfigError> {
        var hex = s.trimmingCharacters(in: .whitespaces)
        if hex.hasPrefix("#") { hex = String(hex.dropFirst()) }
        hex = hex.lowercased()

        guard !hex.isEmpty, hex.allSatisfy({ $0.isHexDigit }) else {
            return .failure(.badColor(s))
        }

        func byte(_ start: Int) -> UInt8? {
            let i = hex.index(hex.startIndex, offsetBy: start)
            let j = hex.index(i, offsetBy: 2)
            return UInt8(hex[i..<j], radix: 16)
        }

        switch hex.count {
        case 3:
            let chars = Array(hex)
            guard
                let r = UInt8(String([chars[0], chars[0]]), radix: 16),
                let g = UInt8(String([chars[1], chars[1]]), radix: 16),
                let b = UInt8(String([chars[2], chars[2]]), radix: 16)
            else { return .failure(.badColor(s)) }
            return .success(
                RGBA(r: Double(r) / 255, g: Double(g) / 255, b: Double(b) / 255, a: 1.0)
            )
        case 6:
            guard let r = byte(0), let g = byte(2), let b = byte(4)
            else { return .failure(.badColor(s)) }
            return .success(
                RGBA(r: Double(r) / 255, g: Double(g) / 255, b: Double(b) / 255, a: 1.0)
            )
        case 8:
            guard let r = byte(0), let g = byte(2), let b = byte(4), let a = byte(6)
            else { return .failure(.badColor(s)) }
            return .success(
                RGBA(r: Double(r) / 255, g: Double(g) / 255, b: Double(b) / 255, a: Double(a) / 255)
            )
        default:
            return .failure(.badColor(s))
        }
    }

    public static let `default`: Config = {
        // Force-unwrap is safe: these are validated constants.
        let armChord = try! ChordParser.parseChord("cmd+alt+space").get()
        let cancelChord = try! ChordParser.parseChord("escape").get()
        return Config(
            grid: GridConfig(cols: 12, rows: 12, gap: 8, margin: 8),
            hud: HUDConfig(
                borderColor: RGBA(r: 0, g: Double(0xBF) / 255.0, b: 1.0, a: 1.0),
                borderWidth: 6,
                fadeMs: 0
            ),
            hotkey: HotkeyConfig(arm: armChord, cancel: cancelChord),
            positions: [
                1: Position(label: "Left Half", col: 0, row: 0, width: 6, height: 12),
                2: Position(label: "Right Half", col: 6, row: 0, width: 6, height: 12),
                3: Position(label: "Top Half", col: 0, row: 0, width: 12, height: 6),
                4: Position(label: "Bottom Half", col: 0, row: 6, width: 12, height: 6),
                5: Position(label: "Center", col: 2, row: 2, width: 8, height: 8),
                6: Position(label: "Maximize", col: 0, row: 0, width: 12, height: 12),
                7: Position(label: "Top-Left Quarter", col: 0, row: 0, width: 6, height: 6),
                8: Position(label: "Top-Right Quarter", col: 6, row: 0, width: 6, height: 6),
                9: Position(label: "Bottom-Left Quarter", col: 0, row: 6, width: 6, height: 6),
            ]
        )
    }()

    public static let defaultTOMLText: String = """
        [grid]
        cols = 12
        rows = 12
        gap = 8
        margin = 8

        [hud]
        border_color = "#00BFFF"
        border_width = 6
        fade_ms = 0

        [hotkey]
        arm = "cmd+alt+space"
        cancel = "escape"

        [[positions]]
        key = 1
        label = "Left Half"
        col = 0
        row = 0
        width = 6
        height = 12

        [[positions]]
        key = 2
        label = "Right Half"
        col = 6
        row = 0
        width = 6
        height = 12

        [[positions]]
        key = 3
        label = "Top Half"
        col = 0
        row = 0
        width = 12
        height = 6

        [[positions]]
        key = 4
        label = "Bottom Half"
        col = 0
        row = 6
        width = 12
        height = 6

        [[positions]]
        key = 5
        label = "Center"
        col = 2
        row = 2
        width = 8
        height = 8

        [[positions]]
        key = 6
        label = "Maximize"
        col = 0
        row = 0
        width = 12
        height = 12

        [[positions]]
        key = 7
        label = "Top-Left Quarter"
        col = 0
        row = 0
        width = 6
        height = 6

        [[positions]]
        key = 8
        label = "Top-Right Quarter"
        col = 6
        row = 0
        width = 6
        height = 6

        [[positions]]
        key = 9
        label = "Bottom-Left Quarter"
        col = 0
        row = 6
        width = 6
        height = 6
        """

    public static func parse(toml: String) -> Result<Config, ConfigError> {
        let table: TOMLTable
        do {
            table = try TOMLTable(string: toml)
        } catch let error as TOMLParseError {
            return .failure(.parse(message: error.description, line: error.source.begin.line))
        } catch {
            return .failure(.parse(message: error.localizedDescription, line: nil))
        }

        // Grid (required)
        guard let gridTable = table["grid"]?.table else {
            return .failure(.gridInvalid("missing [grid] section"))
        }
        guard let cols = gridTable["cols"]?.int, cols > 0 else {
            return .failure(.gridInvalid("cols must be > 0"))
        }
        guard let rows = gridTable["rows"]?.int, rows > 0 else {
            return .failure(.gridInvalid("rows must be > 0"))
        }
        let gap: Double
        if let d = gridTable["gap"]?.double {
            gap = d
        } else if let i = gridTable["gap"]?.int {
            gap = Double(i)
        } else {
            gap = 0
        }
        let margin: Double
        if let d = gridTable["margin"]?.double {
            margin = d
        } else if let i = gridTable["margin"]?.int {
            margin = Double(i)
        } else {
            margin = 0
        }
        guard gap >= 0 else { return .failure(.gridInvalid("gap must be >= 0")) }
        guard margin >= 0 else { return .failure(.gridInvalid("margin must be >= 0")) }
        let grid = GridConfig(cols: cols, rows: rows, gap: gap, margin: margin)

        // HUD (optional section, use defaults for missing fields)
        let hudTable = table["hud"]?.table
        let colorStr = hudTable?["border_color"]?.string ?? "#00BFFF"
        let borderColor: RGBA
        switch parseColor(colorStr) {
        case .success(let c): borderColor = c
        case .failure: return .failure(.badColor(colorStr))
        }
        let borderWidth: Double
        if let d = hudTable?["border_width"]?.double {
            borderWidth = d
        } else if let i = hudTable?["border_width"]?.int {
            borderWidth = Double(i)
        } else {
            borderWidth = 6
        }
        let fadeMs = hudTable?["fade_ms"]?.int ?? 0
        let hud = HUDConfig(borderColor: borderColor, borderWidth: borderWidth, fadeMs: fadeMs)

        // Hotkey (optional, use defaults for missing fields)
        let hotkeyTable = table["hotkey"]?.table
        let armStr = hotkeyTable?["arm"]?.string ?? "cmd+alt+space"
        let cancelStr = hotkeyTable?["cancel"]?.string ?? "escape"
        let armChord: Chord
        switch ChordParser.parseChord(armStr) {
        case .success(let c): armChord = c
        case .failure: return .failure(.badChord(field: "arm"))
        }
        let cancelChord: Chord
        switch ChordParser.parseChord(cancelStr) {
        case .success(let c): cancelChord = c
        case .failure: return .failure(.badChord(field: "cancel"))
        }
        let hotkey = HotkeyConfig(arm: armChord, cancel: cancelChord)

        // Positions (optional array)
        var positions: [Int: Position] = [:]
        if let posArray = table["positions"]?.array {
            for item in posArray {
                guard let posTable = item.table else { continue }
                guard let key = posTable["key"]?.int else { continue }
                guard key >= 1 && key <= 9 else {
                    return .failure(.positionKeyOutOfRange(key))
                }
                let label = posTable["label"]?.string ?? ""
                guard
                    let col = posTable["col"]?.int,
                    let row = posTable["row"]?.int,
                    let width = posTable["width"]?.int,
                    let height = posTable["height"]?.int
                else { continue }
                guard width > 0 && height > 0 else {
                    return .failure(.positionInvalidDims(key: key))
                }
                guard col >= 0 && row >= 0 else {
                    return .failure(.positionInvalidDims(key: key))
                }
                guard col + width <= cols && row + height <= rows else {
                    return .failure(.positionOutOfBounds(key: key))
                }
                positions[key] = Position(
                    label: label,
                    col: col,
                    row: row,
                    width: width,
                    height: height
                )
            }
        }

        return .success(Config(grid: grid, hud: hud, hotkey: hotkey, positions: positions))
    }
}
