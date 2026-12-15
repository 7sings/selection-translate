import Foundation

enum SelectionPolicy {
    static let foloID = "is.follow"

    static func accepts(bundleID: String?, foloOnly: Bool) -> Bool {
        guard let bundleID, !bundleID.isEmpty else { return false }
        return !foloOnly || bundleID == foloID
    }

    static func isSelection(start: CGPoint, end: CGPoint, clicks: Int) -> Bool {
        clicks >= 2 || hypot(end.x - start.x, end.y - start.y) >= 4
    }

    static func usable(_ value: String?) -> String? {
        guard let value else { return nil }
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.rangeOfCharacter(from: .letters) == nil ? nil : text
    }

    static func buttonFrame(at point: CGPoint, inside screen: CGRect) -> CGRect {
        let size = CGSize(width: 82, height: 34)
        let space = screen.insetBy(dx: 6, dy: 6)
        let x = min(max(point.x + 10, space.minX), space.maxX - size.width)
        let below = point.y - 10 - size.height
        let y = below >= space.minY ? below : min(space.maxY - size.height, point.y + 10)
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }
}
