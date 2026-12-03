// Option « Police très lisible » : Atkinson Hyperlegible Next (licence OFL), police du système par défaut.
import AppKit
import CoreText
import SwiftUI

enum Fonts {
    static let family = "Atkinson Hyperlegible Next"
    static let defaultsKey = "legibleFont"
    nonisolated(unsafe) static var legible = false

    private static let registered: Bool = {
        guard let url = Bundle.main.url(forResource: "AtkinsonHyperlegibleNext", withExtension: "ttf", subdirectory: "fonts") else { return false }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        return NSFontManager.shared.availableMembers(ofFontFamily: family)?.isEmpty == false
    }()

    /// La police du système reste en place si l'autre ne peut pas être chargée.
    static func apply(_ on: Bool) { legible = on && registered }

    static func ns(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        let system = NSFont.systemFont(ofSize: size, weight: weight)
        guard legible else { return system }
        let traits: [NSFontDescriptor.TraitKey: Any] = [.weight: weight]
        let descriptor = NSFontDescriptor(fontAttributes: [.family: family, .traits: traits])
        return NSFont(descriptor: descriptor, size: size) ?? system
    }
}

extension Font {
    /// Police de l'interface ; le texte à chasse fixe reste celui du système.
    static func app(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        guard Fonts.legible, design == .default else { return .system(size: size, weight: weight, design: design) }
        return .custom(Fonts.family, fixedSize: size).weight(weight)
    }
}

extension View {
    /// Reconstruit la vue quand la police change et l'applique aux textes sans police explicite.
    func appFont(_ legible: Bool) -> some View {
        environment(\.font, legible ? Font.app(size: 13) : nil).id(legible)
    }
}
