// Fenêtre « À propos », d'après le modèle Socle `swift/AboutWindow.swift` (structure, mesures et ordre conservés),
// avec les couleurs Flat Mat de l'appli.
import AppKit
import SwiftUI

/// Aplat de couleur dynamique (suit le thème clair/sombre).
private final class FillView: NSView {
    let fill: NSColor
    init(_ fill: NSColor) { self.fill = fill; super.init(frame: .zero); wantsLayer = true }
    required init?(coder: NSCoder) { fatalError() }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() { effectiveAppearance.performAsCurrentDrawingAppearance { layer?.backgroundColor = fill.cgColor } }
    override func viewDidChangeEffectiveAppearance() { needsDisplay = true }
}

@MainActor
enum AboutWindow {
    private static var window: NSWindow?
    private static var windowLanguage: AppLanguage?
    private static var windowLegible = false
    private static var windowScale = 1.0
    private static let sideMargin: CGFloat = 28
    private static let textWidth: CGFloat = 300

    static func show(_ lang: AppLanguage, appearance: AppAppearance) {
        if window == nil || windowLanguage != lang || windowLegible != Fonts.legible || windowScale != Fonts.scale {
            window?.close()
            window = makeWindow(lang)
            windowLanguage = lang
            windowLegible = Fonts.legible
            windowScale = Fonts.scale
        }
        guard let window else { return }
        window.appearance = appearance.nsAppearance
        SecondaryWindow.center(window)
        window.makeKeyAndOrderFront(nil)
    }

    private static func label(_ text: String, size: CGFloat = 12, bold: Bool = false, secondary: Bool = false) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        let font = Fonts.ns(size, bold ? .bold : .regular)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let styled = NSMutableAttributedString(string: text, attributes: [
            .font: font, .paragraphStyle: paragraph,
            .foregroundColor: secondary ? FlatMatTheme.textSecondaryNS : FlatMatTheme.textNS])
        // Lettre minuscule du nom en couleur (règle Socle « Nom de l'appli »)
        var search = text.startIndex..<text.endIndex
        while let found = text.range(of: "mTORRENT", range: search) {
            let first = NSRange(found, in: text)
            styled.addAttribute(.foregroundColor, value: FlatMatTheme.brandAccentNS, range: NSRange(location: first.location, length: 1))
            search = found.upperBound..<text.endIndex
        }
        field.attributedStringValue = styled
        field.alignment = .center
        field.preferredMaxLayoutWidth = textWidth
        field.isSelectable = false
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(lessThanOrEqualToConstant: textWidth).isActive = true
        return field
    }

    private final class SupportOpener: NSObject {
        @objc func go() { NSWorkspace.shared.open(URL(string: "https://github.com/sponsors/starbudweiser")!) }
    }
    private static let supportOpener = SupportOpener()

    private static func supportLink(_ lang: AppLanguage) -> NSButton {
        let title = NSAttributedString(string: "♥ " + L10n.t("about.support", lang), attributes: [
            .font: Fonts.ns(12, .medium), .foregroundColor: FlatMatTheme.textNS,
            .underlineStyle: NSUnderlineStyle.single.rawValue])
        let button = NSButton(title: "", target: supportOpener, action: #selector(SupportOpener.go))
        button.isBordered = false
        button.attributedTitle = title
        return button
    }

    private static func makeWindow(_ lang: AppLanguage) -> NSWindow {
        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 84).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 84).isActive = true

        let views: [NSView] = [
            icon,
            label("mTORRENT", size: 17, bold: true),
            label(String(format: L10n.t("about.version", lang), AppEnvironment.version, AppEnvironment.build), secondary: true),
            label(L10n.t("about.tagline", lang)),
            label("Starbudweiser & Claude Code (Anthropic)", bold: true),
            label(L10n.t("about.license", lang)),
            label(L10n.t("about.disclaimer", lang), secondary: true),
            label(L10n.t("about.credit", lang), secondary: true),
            supportLink(lang),
        ]
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.setCustomSpacing(6, after: views[1])
        stack.setCustomSpacing(18, after: views[2])
        stack.edgeInsets = NSEdgeInsets(top: 28, left: sideMargin, bottom: 28, right: sideMargin)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: textWidth + 2 * sideMargin).isActive = true

        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = L10n.t("about.menu", lang)
        window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.backgroundColor = FlatMatTheme.windowBgNS
        let content = FillView(FlatMatTheme.windowBgNS)
        // Barre de titre Socle : 30 px en surface posée, filet dessous
        let bar = FillView(FlatMatTheme.solidBgNS); bar.translatesAutoresizingMaskIntoConstraints = false
        let rule = FillView(FlatMatTheme.separatorNS); rule.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack); content.addSubview(bar); bar.addSubview(rule)
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: content.topAnchor), bar.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: content.trailingAnchor), bar.heightAnchor.constraint(equalToConstant: 30),
            rule.leadingAnchor.constraint(equalTo: bar.leadingAnchor), rule.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            rule.bottomAnchor.constraint(equalTo: bar.bottomAnchor), rule.heightAnchor.constraint(equalToConstant: 0.5),
            stack.topAnchor.constraint(equalTo: bar.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
        window.contentView = content
        content.layoutSubtreeIfNeeded()
        content.layoutSubtreeIfNeeded() // les textes à la ligne ne connaissent leur hauteur qu'après une première passe
        window.setContentSize(content.fittingSize)
        return window
    }
}

/// Centrage des fenêtres secondaires sur la fenêtre principale (règle Socle).
@MainActor
enum SecondaryWindow {
    static func center(_ window: NSWindow) {
        guard let host = NSApp.windows.first(where: { $0 !== window && $0.isVisible && $0.canBecomeMain && $0.frame.width >= 900 }) else {
            window.center()
            return
        }
        let frame = host.frame
        window.setFrameOrigin(NSPoint(x: frame.midX - window.frame.width / 2, y: frame.midY - window.frame.height / 2))
    }
}
