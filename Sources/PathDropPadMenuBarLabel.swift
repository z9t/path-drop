import AppKit

enum PathDropPadMenuBarIcon {
    static func image(for state: PathDropPadModel.MenuBarIconState) -> NSImage {
        let image = makeTemplateGlyphImage(
            glyph: state.glyph,
            size: NSSize(width: 18, height: 18),
            fontSize: 15
        )
        image.isTemplate = true
        image.accessibilityDescription = accessibilityLabel(for: state)
        return image
    }

    static func accessibilityLabel(for state: PathDropPadModel.MenuBarIconState) -> String {
        switch state {
        case .empty:
            return "Path Drop Pad"
        case .collected:
            return "Path Drop Pad with collected paths"
        case .drafting:
            return "Path Drop Pad draft mode"
        }
    }

    private static func makeTemplateGlyphImage(glyph: String, size: NSSize, fontSize: CGFloat) -> NSImage {
        let image = NSImage(size: size)
        image.lockFocus()

        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center

        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize),
            .foregroundColor: NSColor.black,
            .paragraphStyle: paragraph
        ]

        let attributed = NSAttributedString(string: glyph, attributes: attributes)
        let bounds = attributed.boundingRect(with: size)
        let rect = NSRect(
            x: (size.width - bounds.width) / 2,
            y: (size.height - bounds.height) / 2 - 1,
            width: bounds.width,
            height: bounds.height
        )
        attributed.draw(in: rect)

        image.unlockFocus()
        return image
    }
}
