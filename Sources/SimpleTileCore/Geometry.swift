import CoreGraphics

public enum Geometry {
    public static func cellRect(
        position: Position,
        grid: GridConfig,
        visibleFrame vf: CGRect
    ) -> CGRect {
        let cols = CGFloat(grid.cols)
        let rows = CGFloat(grid.rows)
        let gap = CGFloat(grid.gap)
        let margin = CGFloat(grid.margin)
        let col = CGFloat(position.col)
        let row = CGFloat(position.row)
        let w = CGFloat(position.width)
        let h = CGFloat(position.height)

        let cellW = (vf.width - 2 * margin - (cols - 1) * gap) / cols
        let cellH = (vf.height - 2 * margin - (rows - 1) * gap) / rows

        let rw = w * cellW + (w - 1) * gap
        let rh = h * cellH + (h - 1) * gap
        let rx = vf.minX + margin + col * (cellW + gap)
        let yTopOffset = margin + row * (cellH + gap)
        let ry = vf.maxY - yTopOffset - rh

        return CGRect(x: rx, y: ry, width: rw, height: rh)
    }

    public static func axRect(fromCocoaRect r: CGRect, primaryHeight: CGFloat) -> CGRect {
        let axY = primaryHeight - (r.minY + r.height)
        return CGRect(x: r.minX, y: axY, width: r.width, height: r.height)
    }

    public static func pickScreenIndex(windowRect: CGRect, screenFrames: [CGRect]) -> Int {
        guard !screenFrames.isEmpty else { return 0 }

        var bestIndex = -1
        var bestArea: CGFloat = 0

        for (i, frame) in screenFrames.enumerated() {
            let intersection = windowRect.intersection(frame)
            let area = intersection.isNull ? 0 : intersection.width * intersection.height
            if area > bestArea {
                bestArea = area
                bestIndex = i
            }
        }

        if bestIndex >= 0 { return bestIndex }

        let center = CGPoint(x: windowRect.midX, y: windowRect.midY)
        for (i, frame) in screenFrames.enumerated() {
            if frame.contains(center) { return i }
        }

        return 0
    }

    public static func isFullscreen(windowFrame: CGRect, screenFrame: CGRect) -> Bool {
        let tolerance: CGFloat = 1.0
        return abs(windowFrame.minX - screenFrame.minX) <= tolerance
            && abs(windowFrame.minY - screenFrame.minY) <= tolerance
            && abs(windowFrame.width - screenFrame.width) <= tolerance
            && abs(windowFrame.height - screenFrame.height) <= tolerance
    }
}
