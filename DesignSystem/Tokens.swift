import SwiftUI

/// Couleurs de KazFit. Inspirées des kaz créoles : flamboyant, lagon, soleil, basalte.
/// Partagé avec le widget : aucune dépendance à l'app.
enum Teinte {
    static let fond = dyn(0xF4F6F3, 0x0B1413)
    static let surface = dyn(0xFFFFFF, 0x15211F)
    static let creux = dyn(0xE6EBE6, 0x21302D)
    static let encre = dyn(0x11201D, 0xF2F6F3)
    static let encreDouce = dyn(0x4B5C57, 0xA9BAB4)
    static let trait = dyn(0xC9D3CD, 0x34463F)
    /// Action principale.
    static let flamboyant = dyn(0xC92A16, 0xFF6B4A)
    static let surFlamboyant = dyn(0xFFFFFF, 0x1B0F0C)
    /// Repos, cardio, information.
    static let lagon = dyn(0x0B6E6A, 0x4FD0C4)
    static let surLagon = dyn(0xFFFFFF, 0x06201E)
    /// Records et mises en avant.
    static let soleil = dyn(0x8A5A00, 0xFFC93C)
    static let fondSoleil = dyn(0xFFE9A8, 0x3B2F0A)
    static let alerte = dyn(0xA3121F, 0xFF8A8A)

    private static func dyn(_ clair: UInt32, _ sombre: UInt32) -> Color {
        let c = UIColor(hex: clair), s = UIColor(hex: sombre)
        // `@Sendable` : iOS calcule aussi les couleurs hors du fil principal. Liée à ce fil, la fermeture ferait planter l'app.
        return Color(uiColor: UIColor { @Sendable t in t.userInterfaceStyle == .dark ? s : c })
    }
}

extension UIColor {
    nonisolated convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Font {
    /// Grands chiffres : condensés, très gras, à chasse fixe, comme un dossard.
    static func chiffre(_ taille: CGFloat) -> Font {
        .system(size: taille, weight: .heavy).width(.condensed).monospacedDigit()
    }
    static let titreEcran = Font.system(.title, weight: .heavy).width(.condensed)
    static let titreBloc = Font.system(.title3, weight: .bold).width(.condensed)
}
