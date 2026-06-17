import Testing

@testable import SimpleTileCore

// MARK: - Color parsing

@Test func parseColorRGB() throws {
    let rgba = try Config.parseColor("#FFF").get()
    #expect(abs(rgba.r - 1.0) < 0.001)
    #expect(abs(rgba.g - 1.0) < 0.001)
    #expect(abs(rgba.b - 1.0) < 0.001)
    #expect(rgba.a == 1.0)
}

@Test func parseColorRGBNoHash() throws {
    let rgba = try Config.parseColor("FFF").get()
    #expect(rgba.r == 1.0)
    #expect(rgba.g == 1.0)
    #expect(rgba.b == 1.0)
}

@Test func parseColorRRGGBB() throws {
    let rgba = try Config.parseColor("#00BFFF").get()
    #expect(rgba.r == 0.0)
    #expect(abs(rgba.g - Double(0xBF) / 255.0) < 0.001)
    #expect(rgba.b == 1.0)
    #expect(rgba.a == 1.0)
}

@Test func parseColorRRGGBBCaseInsensitive() throws {
    let rgba = try Config.parseColor("#00bfff").get()
    #expect(abs(rgba.g - Double(0xBF) / 255.0) < 0.001)
}

@Test func parseColorRRGGBBAA() throws {
    let rgba = try Config.parseColor("#FF000080").get()
    #expect(rgba.r == 1.0)
    #expect(rgba.g == 0.0)
    #expect(rgba.b == 0.0)
    #expect(abs(rgba.a - Double(0x80) / 255.0) < 0.001)
}

@Test func parseColorBadZZZ() {
    let result = Config.parseColor("#ZZZ")
    switch result {
    case .failure(.badColor): break
    default: Issue.record("expected badColor, got \(result)")
    }
}

@Test func parseColorBadEmpty() {
    let result = Config.parseColor("")
    switch result {
    case .failure(.badColor): break
    default: Issue.record("expected badColor")
    }
}

@Test func parseColorBadWrongLength() {
    let result = Config.parseColor("#12345")
    switch result {
    case .failure(.badColor): break
    default: Issue.record("expected badColor for 5-digit hex")
    }
}

// MARK: - Default config round-trip

@Test func defaultTOMLTextParsesToDefault() throws {
    let result = Config.parse(toml: Config.defaultTOMLText)
    switch result {
    case .success(let config):
        #expect(config == Config.default)
    case .failure(let err):
        Issue.record("parse failed: \(err)")
    }
}

// MARK: - Valid minimal TOML

@Test func parseMinimalValidTOML() throws {
    let toml = """
        [grid]
        cols = 4
        rows = 3
        gap = 0
        margin = 0

        [hotkey]
        arm = "cmd+alt+space"
        cancel = "escape"
        """
    let result = Config.parse(toml: toml)
    switch result {
    case .success(let config):
        #expect(config.grid.cols == 4)
        #expect(config.grid.rows == 3)
        #expect(config.grid.gap == 0)
        #expect(config.positions.isEmpty)
    case .failure(let err):
        Issue.record("unexpected failure: \(err)")
    }
}

// MARK: - Validation errors

@Test func positionOverflowsGrid() {
    let toml = """
        [grid]
        cols = 4
        rows = 4

        [[positions]]
        key = 1
        label = "Too Wide"
        col = 3
        row = 0
        width = 3
        height = 4
        """
    let result = Config.parse(toml: toml)
    switch result {
    case .failure(.positionOutOfBounds(key: 1)): break
    default: Issue.record("expected positionOutOfBounds(key:1), got \(result)")
    }
}

@Test func positionZeroWidth() {
    let toml = """
        [grid]
        cols = 4
        rows = 4

        [[positions]]
        key = 1
        label = "Bad"
        col = 0
        row = 0
        width = 0
        height = 2
        """
    let result = Config.parse(toml: toml)
    switch result {
    case .failure(.positionInvalidDims(key: 1)): break
    default: Issue.record("expected positionInvalidDims(key:1), got \(result)")
    }
}

@Test func positionNegativeHeight() {
    let toml = """
        [grid]
        cols = 4
        rows = 4

        [[positions]]
        key = 2
        label = "Bad"
        col = 0
        row = 0
        width = 2
        height = -1
        """
    let result = Config.parse(toml: toml)
    switch result {
    case .failure(.positionInvalidDims(key: 2)): break
    default: Issue.record("expected positionInvalidDims, got \(result)")
    }
}

@Test func positionKeyZero() {
    let toml = """
        [grid]
        cols = 4
        rows = 4

        [[positions]]
        key = 0
        label = "Bad"
        col = 0
        row = 0
        width = 1
        height = 1
        """
    let result = Config.parse(toml: toml)
    switch result {
    case .failure(.positionKeyOutOfRange(0)): break
    default: Issue.record("expected positionKeyOutOfRange(0), got \(result)")
    }
}

@Test func positionKeyTen() {
    let toml = """
        [grid]
        cols = 4
        rows = 4

        [[positions]]
        key = 10
        label = "Bad"
        col = 0
        row = 0
        width = 1
        height = 1
        """
    let result = Config.parse(toml: toml)
    switch result {
    case .failure(.positionKeyOutOfRange(10)): break
    default: Issue.record("expected positionKeyOutOfRange(10), got \(result)")
    }
}

@Test func missingGridSection() {
    let toml = """
        [hotkey]
        arm = "cmd+alt+space"
        cancel = "escape"
        """
    let result = Config.parse(toml: toml)
    switch result {
    case .failure(.gridInvalid): break
    case .failure(.parse): break
    default: Issue.record("expected gridInvalid or parse, got \(result)")
    }
}

@Test func malformedTOML() {
    let toml = "grid = ["
    let result = Config.parse(toml: toml)
    switch result {
    case .failure(.parse(let msg, _)):
        #expect(!msg.isEmpty)
    default:
        Issue.record("expected parse error, got \(result)")
    }
}

@Test func badArmChord() {
    let toml = """
        [grid]
        cols = 4
        rows = 4

        [hotkey]
        arm = "cmd+alt+BADKEY"
        cancel = "escape"
        """
    let result = Config.parse(toml: toml)
    switch result {
    case .failure(.badChord(field: "arm")): break
    default: Issue.record("expected badChord(field: arm), got \(result)")
    }
}

@Test func badCancelChord() {
    let toml = """
        [grid]
        cols = 4
        rows = 4

        [hotkey]
        arm = "cmd+alt+space"
        cancel = "BADKEY"
        """
    let result = Config.parse(toml: toml)
    switch result {
    case .failure(.badChord(field: "cancel")): break
    default: Issue.record("expected badChord(field: cancel), got \(result)")
    }
}

@Test func badColorInHUD() {
    let toml = """
        [grid]
        cols = 4
        rows = 4

        [hud]
        border_color = "#ZZZZZZ"
        """
    let result = Config.parse(toml: toml)
    switch result {
    case .failure(.badColor): break
    default: Issue.record("expected badColor, got \(result)")
    }
}
