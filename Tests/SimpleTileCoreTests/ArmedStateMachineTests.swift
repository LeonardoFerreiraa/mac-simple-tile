import CoreGraphics
import Testing

@testable import SimpleTileCore

// MARK: - Fakes

final class FakeMover: WindowMover {
    var result: Bool
    private(set) var applyCalls: [CGRect] = []

    init(result: Bool = true) { self.result = result }

    func apply(_ axRect: CGRect) -> Bool {
        applyCalls.append(axRect)
        return result
    }
}

final class FakeScreenProvider: ScreenProvider {
    let primaryHeight: CGFloat
    let frame: CGRect

    init(
        primaryHeight: CGFloat = 900,
        frame: CGRect = CGRect(x: 0, y: 0, width: 1200, height: 900)
    ) {
        self.primaryHeight = primaryHeight
        self.frame = frame
    }

    func visibleFrame(screenIndex: Int) -> CGRect { frame }
}

@MainActor
final class FakeNotifier: Notifier {
    private(set) var beepCount = 0
    private(set) var notifications: [(title: String, body: String)] = []

    func beep() { beepCount += 1 }
    func notify(title: String, body: String) { notifications.append((title, body)) }
}

@MainActor
final class FakeHUD: HUDController {
    private(set) var showArmedCalls: [Int] = []
    private(set) var flashErrorCount = 0
    private(set) var hideCount = 0

    nonisolated init() {}

    func showArmed(screenIndex: Int) { showArmedCalls.append(screenIndex) }
    func flashError() { flashErrorCount += 1 }
    func hide() { hideCount += 1 }
}

// MARK: - Helpers

private func makeConfig(positions: [Int: Position] = Config.default.positions) -> Config {
    Config(
        grid: Config.default.grid,
        hud: Config.default.hud,
        hotkey: Config.default.hotkey,
        positions: positions
    )
}

@MainActor
private func makeSUT(
    config: Config = Config.default,
    mover: FakeMover = FakeMover(),
    screenProvider: FakeScreenProvider = FakeScreenProvider(),
    notifier: FakeNotifier = FakeNotifier(),
    hud: FakeHUD = FakeHUD()
) -> ArmedStateMachine {
    ArmedStateMachine(
        config: config,
        mover: mover,
        screenProvider: screenProvider,
        notifier: notifier,
        hud: hud
    )
}

// MARK: - Tests

@Suite("ArmedStateMachine")
@MainActor
struct ArmedStateMachineTests {

    @Test("arm with context sets isArmed and calls showArmed")
    func armWithContextSetsArmedAndCallsShowArmed() {
        let hud = FakeHUD()
        let sut = makeSUT(hud: hud)

        sut.arm(target: TargetContext(screenIndex: 0))

        #expect(sut.isArmed == true)
        #expect(hud.showArmedCalls == [0])
    }

    @Test("number key with defined position + mover success → apply once, hide, disarmed")
    func numberKeySuccessDisarms() {
        let mover = FakeMover(result: true)
        let screenProvider = FakeScreenProvider()
        let hud = FakeHUD()
        let config = makeConfig()
        let sut = makeSUT(config: config, mover: mover, screenProvider: screenProvider, hud: hud)

        sut.arm(target: TargetContext(screenIndex: 0))

        let pos2 = config.positions[2]!
        let cocoaRect = Geometry.cellRect(
            position: pos2,
            grid: config.grid,
            visibleFrame: screenProvider.frame
        )
        let expectedAxRect = Geometry.axRect(
            fromCocoaRect: cocoaRect,
            primaryHeight: screenProvider.primaryHeight
        )

        sut.handleKey(.number(2))

        #expect(mover.applyCalls.count == 1)
        #expect(mover.applyCalls[0] == expectedAxRect)
        #expect(hud.hideCount == 1)
        #expect(sut.isArmed == false)
    }

    @Test("number key with undefined position → no apply, still armed")
    func numberKeyUndefinedPositionStaysArmed() {
        let mover = FakeMover()
        let hud = FakeHUD()
        // Config with only positions 1 and 2; 7 is absent
        let config = makeConfig(positions: [
            1: Position(label: "Left Half", col: 0, row: 0, width: 6, height: 12),
            2: Position(label: "Right Half", col: 6, row: 0, width: 6, height: 12),
        ])
        let sut = makeSUT(config: config, mover: mover, hud: hud)

        sut.arm(target: TargetContext(screenIndex: 0))
        sut.handleKey(.number(7))

        #expect(mover.applyCalls.isEmpty)
        #expect(sut.isArmed == true)
        #expect(hud.hideCount == 0)
    }

    @Test("other key → no apply, still armed")
    func otherKeyStaysArmed() {
        let mover = FakeMover()
        let hud = FakeHUD()
        let sut = makeSUT(mover: mover, hud: hud)

        sut.arm(target: TargetContext(screenIndex: 0))
        sut.handleKey(.other)

        #expect(mover.applyCalls.isEmpty)
        #expect(sut.isArmed == true)
        #expect(hud.hideCount == 0)
    }

    @Test("cancel key → hide, disarmed, no apply")
    func cancelKeyDisarms() {
        let mover = FakeMover()
        let hud = FakeHUD()
        let sut = makeSUT(mover: mover, hud: hud)

        sut.arm(target: TargetContext(screenIndex: 0))
        sut.handleKey(.cancel)

        #expect(mover.applyCalls.isEmpty)
        #expect(hud.hideCount == 1)
        #expect(sut.isArmed == false)
    }

    @Test("number key + mover failure → flashError, no hide, still armed, one apply")
    func numberKeyMoverFailureFlashesStaysArmed() {
        let mover = FakeMover(result: false)
        let hud = FakeHUD()
        let sut = makeSUT(mover: mover, hud: hud)

        sut.arm(target: TargetContext(screenIndex: 0))
        sut.handleKey(.number(2))

        #expect(mover.applyCalls.count == 1)
        #expect(hud.flashErrorCount == 1)
        #expect(hud.hideCount == 0)
        #expect(sut.isArmed == true)
    }

    @Test("re-arm while armed → disarms (toggle), calls hide")
    func reArmWhileArmedDisarms() {
        let hud = FakeHUD()
        let sut = makeSUT(hud: hud)

        sut.arm(target: TargetContext(screenIndex: 0))
        #expect(sut.isArmed == true)

        sut.arm(target: TargetContext(screenIndex: 0))

        #expect(sut.isArmed == false)
        #expect(hud.hideCount == 1)
    }

    @Test("arm with nil target → beep, stays disarmed")
    func armNilTargetBeepsStaysDisarmed() {
        let notifier = FakeNotifier()
        let sut = makeSUT(notifier: notifier)

        sut.arm(target: nil)

        #expect(notifier.beepCount == 1)
        #expect(sut.isArmed == false)
    }

    @Test("screenParametersChanged while armed → hide, disarmed")
    func screenChangeWhileArmedDisarms() {
        let hud = FakeHUD()
        let sut = makeSUT(hud: hud)

        sut.arm(target: TargetContext(screenIndex: 0))
        sut.screenParametersChanged()

        #expect(hud.hideCount == 1)
        #expect(sut.isArmed == false)
    }
}
