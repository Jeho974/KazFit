import Testing
@testable import KazFitCore

@Test func normalisation() {
    #expect(Texte.normaliser("Développé  couché (Œuvre)") == "developpe couche oeuvre")
}
