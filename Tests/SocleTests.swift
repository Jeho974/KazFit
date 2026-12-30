import SwiftUI
import Testing
@testable import KazFit

struct SocleTests {
    @Test func diagnosticSansEntitlement() {
        // Le simulateur de CI n'a pas de profil : rien ne doit planter.
        #expect(Signature.ecritureLocale)
        _ = Signature.appGroup
        #expect(!Signature.lite)
        #expect(Signature.extensionPresente)
    }
    /// iOS calcule des couleurs hors du fil principal, par exemple pour le chrono d'une séance : l'app ne doit pas planter.
    @Test func couleursHorsDuFilPrincipal() async {
        let couleurs = [Teinte.fond, Teinte.surface, Teinte.creux, Teinte.encre, Teinte.encreDouce, Teinte.trait, Teinte.flamboyant, Teinte.surFlamboyant, Teinte.lagon, Teinte.surLagon, Teinte.soleil, Teinte.fondSoleil, Teinte.alerte].map { UIColor($0) }
        let differentes = await Task.detached {
            couleurs.filter { $0.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)) != $0.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark)) }.count
        }.value
        #expect(differentes == couleurs.count)
    }
}
