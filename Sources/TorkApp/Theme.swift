import AppKit
import SwiftUI

/// Design tokens for Socle — Flat Mat Design.
enum FlatMatTheme {
    // MARK: - Brand
    static let brandAccentNS = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.19, green: 0.69, blue: 0.78, alpha: 1) // #30b0c7
            : NSColor(srgbRed: 0x00 / 255.0, green: 0x71 / 255.0, blue: 0xe3 / 255.0, alpha: 1) // #0071e3
    }
    static let brandAccent = Color(nsColor: brandAccentNS)

    // MARK: - Surfaces (Opaque & Matte)
    /// Window background (`--chat`): #131316 (dark) / #ece3d0 (sand light)
    static let windowBgNS = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0x13 / 255.0, green: 0x13 / 255.0, blue: 0x16 / 255.0, alpha: 1)
            : NSColor(srgbRed: 0xec / 255.0, green: 0xe3 / 255.0, blue: 0xd0 / 255.0, alpha: 1)
    }
    static let windowBg = Color(nsColor: windowBgNS)

    /// Content card (`--win`): #1c1c1f (dark) / #f7f1e3 (sand light)
    static let cardBg = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0x1c / 255.0, green: 0x1c / 255.0, blue: 0x1f / 255.0, alpha: 1)
            : NSColor(srgbRed: 0xf7 / 255.0, green: 0xf1 / 255.0, blue: 0xe3 / 255.0, alpha: 1)
    })

    /// Seated surface (`--solid` — sidebar, tool capsules): #232327 (dark) / #f7f1e3 (sand light)
    static let solidBgNS = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0x23 / 255.0, green: 0x23 / 255.0, blue: 0x27 / 255.0, alpha: 1)
            : NSColor(srgbRed: 0xf7 / 255.0, green: 0xf1 / 255.0, blue: 0xe3 / 255.0, alpha: 1)
    }
    static let solidBg = Color(nsColor: solidBgNS)

    /// Floating surface (`--solid2` — sheets, popovers, toasts): #2c2c31 (dark) / #fbf7ec (sand light)
    static let floatingBg = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0x2c / 255.0, green: 0x2c / 255.0, blue: 0x31 / 255.0, alpha: 1)
            : NSColor(srgbRed: 0xfb / 255.0, green: 0xf7 / 255.0, blue: 0xec / 255.0, alpha: 1)
    })

    // MARK: - Hairline & Fills
    static let separatorNS = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.09)
            : NSColor(srgbRed: 43 / 255.0, green: 38 / 255.0, blue: 25 / 255.0, alpha: 0.13)
    }
    static let separator = Color(nsColor: separatorNS)

    static let fillHover = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.08)
            : NSColor(srgbRed: 43 / 255.0, green: 38 / 255.0, blue: 25 / 255.0, alpha: 0.06)
    })
    static let fillSelected = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1.0, alpha: 0.15)
            : NSColor(srgbRed: 43 / 255.0, green: 38 / 255.0, blue: 25 / 255.0, alpha: 0.11)
    })

    // MARK: - Text (system labels in dark, Socle ink on sand)
    static let textNS = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.labelColor
            : NSColor(srgbRed: 0x2b / 255.0, green: 0x26 / 255.0, blue: 0x19 / 255.0, alpha: 1)
    }
    static let text = Color(nsColor: textNS)
    static let textSecondaryNS = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.secondaryLabelColor
            : NSColor(srgbRed: 0x5c / 255.0, green: 0x53 / 255.0, blue: 0x3d / 255.0, alpha: 1)
    }
    static let textSecondary = Color(nsColor: textSecondaryNS)
    static let textTertiary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.tertiaryLabelColor
            : NSColor(srgbRed: 0x2b / 255.0, green: 0x26 / 255.0, blue: 0x19 / 255.0, alpha: 0.4)
    })

    // MARK: - Semantic Status Colors
    static let accent = Color(nsColor: NSColor(name: nil) { a in
        a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .controlAccentColor : NSColor(srgbRed: 0x03 / 255, green: 0x69 / 255, blue: 0xa1 / 255, alpha: 1) })
    static let success = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0x30 / 255.0, green: 0xd1 / 255.0, blue: 0x58 / 255.0, alpha: 1)
            : NSColor(srgbRed: 0x27 / 255.0, green: 0x60 / 255.0, blue: 0x38 / 255.0, alpha: 1)
    })
    static let warning = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0xff / 255.0, green: 0x9f / 255.0, blue: 0x0a / 255.0, alpha: 1)
            : NSColor(srgbRed: 0x76 / 255.0, green: 0x4b / 255.0, blue: 0x06 / 255.0, alpha: 1)
    })
    static let danger = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1.0, green: 0x45 / 255.0, blue: 0x3a / 255.0, alpha: 1)
            : NSColor(srgbRed: 0x9e / 255.0, green: 0x2c / 255.0, blue: 0x1b / 255.0, alpha: 1)
    })
}

// MARK: - Flat Mat Surface Modifier (.glass replacement per Socle)
extension View {
    /// Binds `.primary` / `.secondary` / `.tertiary` styles to the Socle text colors.
    func socleText() -> some View {
        foregroundStyle(FlatMatTheme.text, FlatMatTheme.textSecondary, FlatMatTheme.textTertiary)
    }

    /// Applies a Flat Mat Design surface: opaque fill, 0.5 px hairline border, shadow only when `strong == true`.
    func flatMatSurface(radius: CGFloat, strong: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .background(strong ? FlatMatTheme.floatingBg : FlatMatTheme.solidBg, in: shape)
            .overlay(shape.strokeBorder(FlatMatTheme.separator, lineWidth: 0.5))
            .shadow(color: strong ? Color.black.opacity(0.22) : .clear, radius: strong ? 16 : 0, x: 0, y: strong ? 12 : 0)
    }

    func flatMatCard(radius: CGFloat = 12) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .background(FlatMatTheme.cardBg, in: shape)
            .overlay(shape.strokeBorder(FlatMatTheme.separator, lineWidth: 0.5))
    }
}

/// Renders the app name `mTORRENT` with its lowercase letter `m` colored per Socle's "Nom de l'appli" rule.
struct BrandTitleText: View {
    var font: Font = .system(size: 15, weight: .bold)

    var body: some View {
        (
            Text("m").foregroundColor(FlatMatTheme.brandAccent)
            + Text("TORRENT").foregroundColor(FlatMatTheme.text)
        )
        .font(font)
    }
}
