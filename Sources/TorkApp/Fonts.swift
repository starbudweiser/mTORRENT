// Option « Police très lisible » : Atkinson Hyperlegible Next (licence OFL), police du système par défaut.
import AppKit
import CoreText
import SwiftUI

enum Fonts {
    static let family = "Atkinson Hyperlegible Next"
    static let defaultsKey = "legibleFont"
    nonisolated(unsafe) static var legible = false

    static let scaleKey = "look.textSize"
    static let scales: [Double] = [1, 1.15, 1.3, 1.5]
    nonisolated(unsafe) static var scale: Double = 1
    static var savedScale: Double {
        let value = UserDefaults.standard.double(forKey: scaleKey)
        return scales.contains(value) ? value : 1
    }
    /// Mesure d'un élément qui porte du texte, agrandie avec lui.
    static func h(_ value: CGFloat) -> CGFloat { value * scale }

    private static let registered: Bool = {
        guard let url = Bundle.main.url(forResource: "AtkinsonHyperlegibleNext", withExtension: "ttf", subdirectory: "fonts") else { return false }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        return NSFontManager.shared.availableMembers(ofFontFamily: family)?.isEmpty == false
    }()

    /// La police du système reste en place si l'autre ne peut pas être chargée.
    static func apply(_ on: Bool) { legible = on && registered }

    static func ns(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        let size = h(size)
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
        let size = Fonts.h(size)
        guard Fonts.legible, design == .default else { return .system(size: size, weight: weight, design: design) }
        return .custom(Fonts.family, fixedSize: size).weight(weight)
    }
}

extension View {
    /// Reconstruit la vue quand la police change et l'applique aux textes sans police explicite.
    func appFont(_ legible: Bool, _ scale: Double) -> some View {
        environment(\.font, legible || scale != 1 ? Font.app(size: 13) : nil).id("\(legible)-\(scale)")
    }
}
