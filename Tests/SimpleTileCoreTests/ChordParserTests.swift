import Testing

@testable import SimpleTileCore

@Test func cmdAltSpace() {
    let result = ChordParser.parseChord("cmd+alt+space")
    #expect(result == .success(Chord(keyCode: 49, modifiers: cmdKey | optionKey)))
}

@Test(arguments: ["CMD+OPT+Space", "command+option+space", "⌘+⌥+space"])
func cmdAltSpaceAliases(input: String) {
    let result = ChordParser.parseChord(input)
    #expect(result == .success(Chord(keyCode: 49, modifiers: cmdKey | optionKey)))
}

@Test func escapeAlone() {
    let result = ChordParser.parseChord("escape")
    #expect(result == .success(Chord(keyCode: 53, modifiers: 0)))
}

@Test func escAlias() {
    let result = ChordParser.parseChord("esc")
    #expect(result == .success(Chord(keyCode: 53, modifiers: 0)))
}

@Test func cmdShift1() {
    let result = ChordParser.parseChord("cmd+shift+1")
    #expect(result == .success(Chord(keyCode: 18, modifiers: cmdKey | shiftKey)))
}

@Test func emptyInput() {
    let result = ChordParser.parseChord("")
    #expect(result == .failure(.emptyInput))
}

@Test func modifierOnly() {
    let result = ChordParser.parseChord("cmd+alt")
    #expect(result == .failure(.noKey))
}

@Test func unknownToken() {
    let result = ChordParser.parseChord("cmd+foo")
    #expect(result == .failure(.unknownToken("foo")))
}

@Test func multipleKeys() {
    let result = ChordParser.parseChord("a+b")
    #expect(result == .failure(.multipleKeys))
}
