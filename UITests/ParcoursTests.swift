import XCTest

/// Parcours essentiels, sur des données inventées et un dossier séparé.
final class ParcoursTests: XCTestCase {
    @MainActor private var app: XCUIApplication!

    override func setUp() async throws { continueAfterFailure = false }
    @MainActor private func photo(_ nom: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = nom
        a.lifetime = .keepAlways
        add(a)
    }

    @MainActor private func lancer(_ mode: String, garder: Bool = false) {
        if app == nil { addTeardownBlock { @MainActor in if (self.testRun?.failureCount ?? 0) > 0 { self.photo("99-echec-\(self.name.filter(\.isLetter))") } } }
        app = XCUIApplication()
        app.launchArguments = ["-essai", mode] + (garder ? ["-garder"] : [])
        app.launch()
    }
    /// Referme une demande d'autorisation du système, si elle est à l'écran.
    @MainActor private func refuser() {
        let s = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for t in ["Ne pas autoriser", "Refuser", "Don’t Allow", "Don't Allow"] where s.buttons[t].waitForExistence(timeout: 1) { s.buttons[t].tap(); return }
    }
    @MainActor @discardableResult private func toucher(_ id: String, _ d: TimeInterval = 15, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let b = app.buttons[id].firstMatch
        if !b.waitForExistence(timeout: d) { XCTFail("Bouton absent : \(id)\n\(app.debugDescription.prefix(6000))", file: file, line: line) }
        // Une liste ne crée ses lignes qu'en défilant.
        for _ in 0..<6 where !b.isHittable { app.swipeUp() }
        b.tap()
        return b
    }

    @MainActor func testPremierLancement() {
        lancer("vierge")
        for _ in 0..<5 { toucher("continuer") }
        XCTAssertTrue(app.staticTexts["Votre programme est prêt"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["plusTard"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["plusTard"].frame.intersects(app.buttons["continuer"].frame), "Les deux boutons ne doivent pas se superposer")
        toucher("continuer")
        XCTAssertTrue(app.buttons["commencer"].waitForExistence(timeout: 10))
        // Tout est gardé après une relance.
        app.terminate()
        lancer("vierge", garder: true)
        XCTAssertTrue(app.buttons["commencer"].waitForExistence(timeout: 20))
    }

    @MainActor func testPremierLancementPasse() {
        lancer("vierge")
        toucher("continuer")
        for _ in 0..<4 { toucher("passer") }
        toucher(app.buttons["plusTard"].waitForExistence(timeout: 5) ? "plusTard" : "continuer")
        XCTAssertTrue(app.buttons["versDemarrer"].waitForExistence(timeout: 10))
    }

    @MainActor func testSeanceComplete() {
        lancer("demo")
        app.tabBars.buttons["Démarrer"].tap()
        toucher("generateur")
        toucher("commencerGeneree")
        refuser()
        let valider = app.buttons["validerSerie"]
        XCTAssertTrue(valider.waitForExistence(timeout: 15))
        for _ in 0..<80 where valider.label != "Terminer la séance" {
            valider.tap()
            let p = app.buttons["passerRepos"]
            if p.exists { p.tap() }
        }
        XCTAssertEqual(valider.label, "Terminer la séance")
        valider.tap()
        toucher("enregistrerSeance")
        XCTAssertTrue(app.staticTexts["Séance enregistrée"].waitForExistence(timeout: 10))
        toucher("fermerBilan")
        app.tabBars.buttons["Progrès"].tap()
        XCTAssertTrue(app.staticTexts["Séances au total"].waitForExistence(timeout: 10) || app.otherElements["Séances au total"].exists)
    }

    @MainActor func testInterruptionEtReprise() {
        lancer("demo")
        toucher("commencer")
        refuser()
        if !app.buttons["validerSerie"].waitForExistence(timeout: 20) { photo("98-seance-absente") }
        toucher("validerSerie")
        XCTAssertTrue(app.buttons["passerRepos"].waitForExistence(timeout: 5))
        // Repos allongé : relancer l'app prend plus d'une minute sur les Mac de la CI.
        for _ in 0..<12 { app.buttons["ajouter15"].tap() }
        // Fermeture forcée en plein repos.
        app.terminate()
        lancer("demo", garder: true)
        toucher("reprendre", 20)
        XCTAssertTrue(app.buttons["passerRepos"].waitForExistence(timeout: 10), "Le repos doit continuer après une fermeture forcée")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "value == 'Validée'")).firstMatch.exists)
    }

    @MainActor func testCreationProgramme() {
        lancer("demo")
        app.tabBars.buttons["Programmes"].tap()
        toucher("creerProgramme")
        let nom = app.textFields["nomProgramme"]
        XCTAssertTrue(nom.waitForExistence(timeout: 10))
        nom.tap()
        nom.typeText("Mon essai")
        let jour = app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'Jour 1'")).firstMatch
        for _ in 0..<4 where !jour.isHittable { app.swipeUp() }
        jour.tap()
        toucher("ajouterExercice")
        let champ = app.searchFields.firstMatch
        XCTAssertTrue(champ.waitForExistence(timeout: 10))
        champ.tap()
        champ.typeText("rowing")
        app.buttons.containing(NSPredicate(format: "label BEGINSWITH[c] 'Rowing'")).firstMatch.tap()
        // La feuille de choix doit être refermée avant de revenir en arrière.
        XCTAssertTrue(champ.waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH[c] 'Rowing'")).firstMatch.waitForExistence(timeout: 10))
        app.navigationBars["Jour 1"].buttons.element(boundBy: 0).tap()
        // Par son titre visible : iOS n'expose pas toujours l'identifiant d'un bouton de barre après un retour.
        let enregistrer = app.navigationBars["Nouveau"].buttons["Enregistrer"]
        XCTAssertTrue(enregistrer.waitForExistence(timeout: 30))
        XCTAssertTrue(enregistrer.isEnabled)
        enregistrer.tap()
        XCTAssertTrue(app.staticTexts["Mon essai"].waitForExistence(timeout: 10))
    }

    @MainActor func testRestaurationBaseIllisible() {
        lancer("illisible")
        XCTAssertTrue(app.navigationBars["Données illisibles"].waitForExistence(timeout: 20))
        toucher("fichierSauvegarde")
        XCTAssertTrue(app.tabBars.buttons["Progrès"].waitForExistence(timeout: 20))
    }

    @MainActor func testRestaurationDepuisReglages() {
        lancer("demo")
        toucher("Réglages")
        toucher("Sauvegarde et exports")
        toucher("fichierSauvegarde")
        XCTAssertTrue(app.staticTexts["Aperçu"].waitForExistence(timeout: 10))
        app.segmentedControls.buttons["Remplacer"].tap()
        toucher("appliquerRestauration")
        toucher("confirmerRemplacement")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Données remplacées'")).firstMatch.waitForExistence(timeout: 15))
    }

    @MainActor func testMinuteurEtSortie() {
        lancer("demo")
        app.tabBars.buttons["Démarrer"].tap()
        let t = app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'Tabata'")).firstMatch
        for _ in 0..<8 where !(t.exists && t.isHittable) { app.swipeUp() }
        t.tap()
        toucher("lancerMinuteur")
        toucher("pause")
        toucher("terminerEffort")
        toucher("enregistrerSeance")
        toucher("fermerBilan")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let c = app.buttons["Course"].firstMatch
        for _ in 0..<8 where !(c.exists && c.isHittable) { app.swipeDown() }
        c.tap()
        toucher("partir")
        refuser()
        toucher("pause")
        toucher("terminerEffort")
        toucher("enregistrerSeance")
        toucher("fermerBilan")
    }
}
