import Foundation

// Carbon modifier mask values (mirrors Carbon/Events.h — no Carbon import needed)
public let cmdKey: UInt32 = 0x0100
public let shiftKey: UInt32 = 0x0200
public let optionKey: UInt32 = 0x0800
public let controlKey: UInt32 = 0x1000

public struct Chord: Equatable, Sendable {
    public let keyCode: UInt32
    public let modifiers: UInt32

    public init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }
}

public enum ChordParseError: Error, Equatable {
    case emptyInput
    case unknownToken(String)
    case noKey
    case multipleKeys
}

public enum ChordParser {
    // kVK_ values from HIToolbox/Events.h
    public static let keyCodes: [String: UInt32] = {
        var table: [String: UInt32] = [:]

        // Letters (kVK_ANSI_A = 0, etc.)
        let ansiLetters: [(String, UInt32)] = [
            ("a", 0), ("s", 1), ("d", 2), ("f", 3), ("h", 4), ("g", 5),
            ("z", 6), ("x", 7), ("c", 8), ("v", 9), ("b", 11), ("q", 12),
            ("w", 13), ("e", 14), ("r", 15), ("y", 16), ("t", 17), ("1", 18),
            ("2", 19), ("3", 20), ("4", 21), ("6", 22), ("5", 23), ("=", 24),
            ("9", 25), ("7", 26), ("-", 27), ("8", 28), ("0", 29), ("]", 30),
            ("o", 31), ("u", 32), ("[", 33), ("i", 34), ("p", 35), ("l", 37),
            ("j", 38), ("'", 39), ("k", 40), (";", 41), ("\\", 42), (",", 43),
            ("/", 44), ("n", 45), ("m", 46), (".", 47),
        ]
        for (name, code) in ansiLetters {
            table[name] = code
        }

        // Special keys
        table["tab"] = 48
        table["space"] = 49
        table["delete"] = 51
        table["escape"] = 53
        table["esc"] = 53
        table["return"] = 36
        table["enter"] = 36

        // Arrow keys
        table["left"] = 123
        table["right"] = 124
        table["down"] = 125
        table["up"] = 126

        // Function keys
        let fKeys: [(String, UInt32)] = [
            ("f1", 122), ("f2", 120), ("f3", 99), ("f4", 118),
            ("f5", 96), ("f6", 97), ("f7", 98), ("f8", 100),
            ("f9", 101), ("f10", 109), ("f11", 103), ("f12", 111),
        ]
        for (name, code) in fKeys {
            table[name] = code
        }

        return table
    }()

    static let modifierAliases: [String: UInt32] = [
        "cmd": cmdKey, "command": cmdKey, "⌘": cmdKey,
        "alt": optionKey, "opt": optionKey, "option": optionKey, "⌥": optionKey,
        "ctrl": controlKey, "control": controlKey, "⌃": controlKey,
        "shift": shiftKey, "⇧": shiftKey,
    ]

    public static func parseChord(_ s: String) -> Result<Chord, ChordParseError> {
        let trimmed = s.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return .failure(.emptyInput) }

        let tokens = trimmed.lowercased().split(separator: "+", omittingEmptySubsequences: true)
            .map { $0.trimmingCharacters(in: .whitespaces) }

        guard !tokens.isEmpty else { return .failure(.emptyInput) }

        var modifiers: UInt32 = 0
        var keyTokens: [String] = []

        for token in tokens {
            if let mask = modifierAliases[token] {
                modifiers |= mask
            } else if keyCodes[token] != nil {
                keyTokens.append(token)
            } else {
                return .failure(.unknownToken(token))
            }
        }

        if keyTokens.count == 0 { return .failure(.noKey) }
        if keyTokens.count > 1 { return .failure(.multipleKeys) }

        let keyCode = keyCodes[keyTokens[0]]!
        return .success(Chord(keyCode: keyCode, modifiers: modifiers))
    }
}
