import AppKit

/// Draws the menu bar glyph as two stacked bars:
///
///     5h ▮▯▯▯▯▯▯  2%
///     Wk ▮▮▮▮▯▯▯ 47%
///
/// The top row is the 5-hour session, the bottom row the week. Each bar fills
/// from the left with the share still LEFT. Tags can be "5h"/"Wk", "S"/"W" or off.
/// It's a template image, so macOS tints it for light, dark and tinted menu bars.
enum MenuBarIcon {
    private static let height: CGFloat = 18
    /// Each row's centre sits this far above (session) or below (week) the middle.
    private static let rowOffset: CGFloat = 4.4
    private static let barWidth: CGFloat = 26
    private static let barHeight: CGFloat = 3.5
    private static let tagToBar: CGFloat = 3
    private static let barToText: CGFloat = 3
    private static let font = NSFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .semibold)
    private static let tagFont = NSFont.systemFont(ofSize: 8, weight: .bold)

    /// - Parameters:
    ///   - sessionLeft: 0...1 left in the 5-hour window, or nil if unknown.
    ///   - weeklyLeft: 0...1 left this week, or nil if unknown.
    ///   - dimmed: true when the reading isn't fresh; draws everything lighter.
    ///   - tags: short names drawn before each bar, e.g. ["5h", "Wk"], or nil for none.
    static func image(sessionLeft: Double?, weeklyLeft: Double?, dimmed: Bool, tags: [String]? = nil) -> NSImage {
        let rows = [sessionLeft, weeklyLeft]
        let tagTexts = rows.indices.map { index -> String in
            guard let tags, index < tags.count else { return "" }
            return tags[index]
        }
        let tagAttrs: [NSAttributedString.Key: Any] = [.font: tagFont]
        let tagColumn = tagTexts
            .map { $0.isEmpty ? 0 : ceil(($0 as NSString).size(withAttributes: tagAttrs).width) }
            .max() ?? 0
        let tagSpace = tagColumn > 0 ? tagColumn + tagToBar : 0

        let labels = rows.map { value -> String in
            guard let value else { return "–" }
            return "\(Int((value * 100).rounded(.down)))%"
        }
        let textAttrs: [NSAttributedString.Key: Any] = [.font: font]
        // Room for "100%" is always reserved, so the icon keeps its width as the numbers change.
        let widest = (labels + ["100%"])
            .map { ceil(($0 as NSString).size(withAttributes: textAttrs).width) }
            .max() ?? 0
        let width = ceil(tagSpace + barWidth + barToText + widest) + 1

        let image = NSImage(size: NSSize(width: width, height: MenuBarIcon.height), flipped: false) { _ in
            let alpha: CGFloat = dimmed ? 0.55 : 1
            for (index, value) in rows.enumerated() {
                // Not flipped: larger y is higher, so the session row gets the plus offset.
                let centerY = MenuBarIcon.height / 2 + (index == 0 ? MenuBarIcon.rowOffset : -MenuBarIcon.rowOffset)
                var x: CGFloat = 0.5

                let tag = tagTexts[index]
                if !tag.isEmpty {
                    // Tag is a little lighter than the number so the number stays the focus.
                    MenuBarIcon.drawText(tag, font: MenuBarIcon.tagFont, at: x, centerY: centerY, alpha: 0.7 * alpha)
                }
                x += tagSpace

                MenuBarIcon.drawBar(x: x, centerY: centerY, fraction: value, alpha: alpha)
                x += MenuBarIcon.barWidth + MenuBarIcon.barToText

                MenuBarIcon.drawText(labels[index], font: MenuBarIcon.font, at: x, centerY: centerY, alpha: alpha)
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    /// Draws text so its capital letters and digits are centred on `centerY`.
    private static func drawText(_ text: String, font: NSFont, at x: CGFloat, centerY: CGFloat, alpha: CGFloat) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black.withAlphaComponent(alpha),
        ]
        // draw(at:) puts the bottom of the line (baseline minus descender) at y; descender is negative.
        let y = centerY - font.capHeight / 2 + font.descender
        (text as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: attrs)
    }

    private static func drawBar(x: CGFloat, centerY: CGFloat, fraction: Double?, alpha: CGFloat) {
        let radius = barHeight / 2
        let track = NSRect(x: x, y: centerY - radius, width: barWidth, height: barHeight)
        NSColor.black.withAlphaComponent(0.28 * alpha).setFill()
        NSBezierPath(roundedRect: track, xRadius: radius, yRadius: radius).fill()

        guard let fraction, fraction > 0.005 else { return }
        // At least a dot's width, so a nearly empty bar still shows something.
        let fillWidth = max(barHeight, barWidth * CGFloat(min(1, fraction)))
        let fill = NSRect(x: x, y: centerY - radius, width: fillWidth, height: barHeight)
        NSColor.black.withAlphaComponent(alpha).setFill()
        NSBezierPath(roundedRect: fill, xRadius: radius, yRadius: radius).fill()
    }
}

/// How the two bars are named in the menu bar. Chosen in the ⋯ menu.
enum MenuBarLabelStyle: String, CaseIterable, Identifiable {
    case hoursWeek = "5h and Wk"
    case sessionWeek = "S and W"
    case none = "No labels"

    static let storageKey = "menuBarLabelStyle"

    var id: String { rawValue }

    var tags: [String]? {
        switch self {
        case .hoursWeek: return ["5h", "Wk"]
        case .sessionWeek: return ["S", "W"]
        case .none: return nil
        }
    }
}
