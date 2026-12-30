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
}
