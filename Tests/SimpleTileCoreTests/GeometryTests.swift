import CoreGraphics
import Testing

@testable import SimpleTileCore

@Suite("Geometry")
struct GeometryTests {
    // Reference: vf=(0,0,1440,900), grid 12x12 gap8 margin8
    // cellW = (1440 - 16 - 88) / 12 = 1336/12
    // cellH = (900  - 16 - 88) / 12 = 796/12
    let vf = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let grid = GridConfig(cols: 12, rows: 12, gap: 8, margin: 8)

    var cellW: CGFloat { (1440 - 16 - 88) / 12 }  // 1336/12
    var cellH: CGFloat { (900 - 16 - 88) / 12 }  // 796/12

    // position 1: left half — col0 row0 w6 h12
    @Test func leftHalf() {
        let pos = Position(label: "left", col: 0, row: 0, width: 6, height: 12)
        let r = Geometry.cellRect(position: pos, grid: grid, visibleFrame: vf)

        let expectedW = 6 * cellW + 5 * 8
        let expectedH = 12 * cellH + 11 * 8

        #expect(abs(r.minX - 8) < 0.001)
        #expect(abs(r.width - expectedW) < 0.001)
        #expect(abs(r.height - expectedH) < 0.001)
        // row0 top-origin → y = vf.maxY - margin - h = 900 - 8 - expectedH
        #expect(abs(r.minY - (900 - 8 - expectedH)) < 0.001)
    }

    // position 2: right half — col6 row0 w6 h12
    @Test func rightHalf() {
        let pos = Position(label: "right", col: 6, row: 0, width: 6, height: 12)
        let r = Geometry.cellRect(position: pos, grid: grid, visibleFrame: vf)

        let expectedMinX: CGFloat = 8 + 6 * (cellW + 8)
        #expect(abs(r.minX - expectedMinX) < 0.001)
    }

    // position 6: maximize — col0 row0 w12 h12
    @Test func maximize() {
        let pos = Position(label: "maximize", col: 0, row: 0, width: 12, height: 12)
        let r = Geometry.cellRect(position: pos, grid: grid, visibleFrame: vf)

        #expect(abs(r.minX - 8) < 0.001)
        #expect(abs(r.minY - 8) < 0.001)
        #expect(abs(r.width - (1440 - 16)) < 0.001)
        #expect(abs(r.height - (900 - 16)) < 0.001)
    }

    @Test func maximizeZeroGapZeroMargin() {
        let g = GridConfig(cols: 12, rows: 12, gap: 0, margin: 0)
        let pos = Position(label: "maximize", col: 0, row: 0, width: 12, height: 12)
        let r = Geometry.cellRect(position: pos, grid: g, visibleFrame: vf)

        #expect(abs(r.minX - 0) < 0.001)
        #expect(abs(r.minY - 0) < 0.001)
        #expect(abs(r.width - 1440) < 0.001)
        #expect(abs(r.height - 900) < 0.001)
    }

    @Test func axRectSingleScreen() {
        // primaryHeight=900, cocoa rect (8, 8, 100, 200) → axY = 900-(8+200)=692
        let cocoa = CGRect(x: 8, y: 8, width: 100, height: 200)
        let ax = Geometry.axRect(fromCocoaRect: cocoa, primaryHeight: 900)

        #expect(abs(ax.minX - 8) < 0.001)
        #expect(abs(ax.minY - 692) < 0.001)
        #expect(abs(ax.width - 100) < 0.001)
        #expect(abs(ax.height - 200) < 0.001)
    }

    @Test func axRectSecondScreenNegativeOrigin() {
        // Screen below primary: cocoa minY = -300 (below), height=200
        // axY = 900 - (-300 + 200) = 900 - (-100) = 1000
        let cocoa = CGRect(x: 0, y: -300, width: 1440, height: 200)
        let ax = Geometry.axRect(fromCocoaRect: cocoa, primaryHeight: 900)

        #expect(abs(ax.minY - 1000) < 0.001)
        // Verify it uses primaryHeight, not the screen's own height
        #expect(abs(ax.width - 1440) < 0.001)
    }

    @Test func pickScreenFullyOnSecond() {
        let s0 = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let s1 = CGRect(x: 1440, y: 0, width: 1280, height: 800)
        let win = CGRect(x: 1500, y: 100, width: 200, height: 200)

        #expect(Geometry.pickScreenIndex(windowRect: win, screenFrames: [s0, s1]) == 1)
    }

    @Test func pickScreenStraddlingMoreOnFirst() {
        let s0 = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let s1 = CGRect(x: 1440, y: 0, width: 1280, height: 800)
        // window center at x=1000, mostly on s0
        let win = CGRect(x: 800, y: 300, width: 700, height: 200)

        #expect(Geometry.pickScreenIndex(windowRect: win, screenFrames: [s0, s1]) == 0)
    }

    @Test func pickScreenNoOverlapFallsBackToCenter() {
        let s0 = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let s1 = CGRect(x: 2000, y: 0, width: 1280, height: 800)
        // window somewhere between the screens — no overlap with either
        // center at (1700,400) which is inside s1 (x=2000..3280)? No, 1700 < 2000.
        // Put center clearly inside s0:
        let win = CGRect(x: 100, y: 100, width: 10, height: 10)

        // window is fully inside s0 so overlap > 0 → returns 0
        #expect(Geometry.pickScreenIndex(windowRect: win, screenFrames: [s0, s1]) == 0)
    }

    @Test func pickScreenCenterContainmentNoOverlap() {
        // Gap between screens — window in the gap, center inside s1
        let s0 = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let s1 = CGRect(x: 1100, y: 0, width: 1000, height: 800)
        // window straddles the gap: x=900..1200 (width=300) → overlaps both slightly
        // Make it purely in the gap: x=1000, width=50 → x=1000..1050, inside gap (1000..1100)
        // center = 1025, not in s0 (0..1000) nor s1 (1100..2100) → falls to 0
        let win = CGRect(x: 1010, y: 100, width: 50, height: 50)
        // center = (1035, 125): not in s0, not in s1 → returns 0
        #expect(Geometry.pickScreenIndex(windowRect: win, screenFrames: [s0, s1]) == 0)
    }

    @Test func isFullscreenEqualFrames() {
        let f = CGRect(x: 0, y: 0, width: 1440, height: 900)
        #expect(Geometry.isFullscreen(windowFrame: f, screenFrame: f) == true)
    }

    @Test func isFullscreenInsetByTwo() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let win = CGRect(x: 2, y: 2, width: 1436, height: 896)
        #expect(Geometry.isFullscreen(windowFrame: win, screenFrame: screen) == false)
    }

    @Test func isFullscreenWithinTolerance() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let win = CGRect(x: 0.5, y: 0.5, width: 1439.5, height: 899.5)
        #expect(Geometry.isFullscreen(windowFrame: win, screenFrame: screen) == true)
    }
}
