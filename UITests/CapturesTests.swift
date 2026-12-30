import XCTest

/// Photographie tous les écrans importants. La taille de texte vient de TAILLE.
final class CapturesTests: XCTestCase {
    @MainActor private var app: XCUIApplication!
    override func setUp() async throws { continueAfterFailure = true }

    @MainActor private func lancer(_ mode: String) {
        app = XCUIApplication()
        app.launchArguments = ["-essai", mode]
        if let t = ProcessInfo.processInfo.environment["TAILLE"], !t.isEmpty { app.launchArguments += ["-UIPreferredContentSizeCategoryName", t] }
        app.launch()
    }
    @MainActor private func photo(_ nom: String, _ attente: TimeInterval = 0.8) {
        Thread.sleep(forTimeInterval: attente)
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = nom
        a.lifetime = .keepAlways
        add(a)
    }
    @MainActor private func refuser() {
        let s = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for t in ["Ne pas autoriser", "Refuser", "Don’t Allow", "Don't Allow"] where s.buttons[t].waitForExistence(timeout: 1) { s.buttons[t].tap(); return }
    }
    /// Touche un élément par identifiant ou début de titre, en défilant si besoin.
    @MainActor @discardableResult private func aller(_ t: String, haut: Bool = false) -> Bool {
        // Un seul critère pour l'identifiant et le titre : une machine lente ne fait plus chercher le mauvais.
        let exact = app.buttons[t].firstMatch
        let debut = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label BEGINSWITH %@", t, t)).firstMatch
        _ = debut.waitForExistence(timeout: 6)
        let b = exact.exists ? exact : debut
        for _ in 0..<9 where !(b.exists && b.isHittable) { if haut { app.swipeDown() } else { app.swipeUp() } }
        // Sous un bouton fixé en bas, une ligne paraît touchable sans l'être : on la remonte.
        if !haut, b.exists, b.frame.midY > app.frame.height * 0.78 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42)))
        }
        guard b.exists, b.isHittable else { XCTFail("Introuvable : \(t)"); return false }
        b.tap()
        return true
    }
    /// Attend le bouton : sur une machine lente, il peut arriver bien après la fin de l'animation.
    @MainActor private func toucher(_ t: String) {
        let b = app.buttons[t].firstMatch
        guard b.waitForExistence(timeout: 60) else { XCTFail("Introuvable : \(t)"); return }
        b.tap()
    }
    @MainActor private func retour() { app.navigationBars.buttons.element(boundBy: 0).tap(); Thread.sleep(forTimeInterval: 0.5) }
    @MainActor private func onglet(_ t: String) { app.tabBars.buttons[t].tap() }

    @MainActor func test01Accueil() {
        lancer("vierge")
        _ = app.buttons["continuer"].waitForExistence(timeout: 20)
        photo("01-bienvenue")
        for i in 2...6 { toucher("continuer"); photo("0\(i)-lancement", 3) }
        toucher("continuer")
        photo("07-aujourdhui-debut", 1.5)
        onglet("Progrès"); photo("08-progres-vide")
    }

    @MainActor func test02Programmes() {
        lancer("demo")
        _ = app.buttons["commencer"].waitForExistence(timeout: 20)
        photo("10-aujourdhui", 1.5)
        app.swipeUp(); photo("11-aujourdhui-bas")
        onglet("Programmes"); photo("12-programmes")
        aller("Calendrier"); photo("13-calendrier"); retour()
        aller("Créer avec l’assistant"); aller("Proposer un programme"); photo("14-assistant", 1.5); retour()
        aller("Premiers pas en salle"); photo("15-programme"); aller("Détail"); photo("16-jour"); retour(); retour()
        aller("creerProgramme"); photo("17-editeur"); aller("Jour 1"); _ = app.navigationBars["Jour 1"].waitForExistence(timeout: 60); photo("18-editeur-jour", 1.5); retour(); toucher("Annuler")
        onglet("Démarrer"); photo("20-demarrer")
        aller("generateur"); photo("21-generateur", 1.5); app.swipeUp(); photo("22-generateur-bas"); retour()
        aller("Course"); photo("23-sortie"); retour()
        aller("Tapis motorisé"); aller("30-30"); photo("24-machine"); retour()
        aller("Tabata"); photo("25-minuteur"); retour()
        aller("Étirements"); photo("26-routines")
    }

    @MainActor func test02bExercices() {
        lancer("demo")
        _ = app.buttons["commencer"].waitForExistence(timeout: 20)
        onglet("Exercices"); photo("30-exercices")
        app.searchFields.firstMatch.tap(); app.searchFields.firstMatch.typeText("squat"); photo("33-recherche")
        // La touche Rechercher ferme le clavier : ouvert, il couvre la barre d'onglets.
        app.typeText("\n"); aller("Squat à la barre"); photo("31-fiche", 1.2); app.swipeUp(); photo("32-fiche-bas")
        onglet("Progrès"); photo("40-progres")
        for (n, t) in ["Historique", "Calendrier d’activité", "Volume par muscle", "Records", "Progression par exercice", "Course et extérieur", "Charge d’entraînement", "Suivi du corps"].enumerated() {
            if aller(t) { photo("4\(n + 1)-progres-\(n + 1)", n == 5 ? 3 : 1); retour() }
        }
        aller("Progression par exercice", haut: true); aller("Squat"); photo("49-courbe")
    }

    @MainActor func test03Reglages() {
        lancer("demo")
        aller("Réglages"); photo("50-reglages")
        for (n, t) in ["Profil et objectif", "Lieux et matériel", "Sauvegarde et exports", "Séance et repos", "Course et extérieur", "Zones cardiaques", "Rappels", "Suivi du corps et Santé", "Sécurité et santé"].enumerated() {
            if aller(t) { photo("5\(n + 1)-reglages-\(n + 1)"); retour() }
        }
        aller("Lieux et matériel", haut: true)
        app.cells.element(boundBy: 0).tap(); photo("60-lieu"); aller("Haltères, disques"); photo("61-inventaire")
    }

    @MainActor func test04Seance() {
        lancer("demo")
        _ = app.buttons["commencer"].waitForExistence(timeout: 20)
        toucher("commencer"); refuser()
        photo("70-seance", 1.5)
        toucher("validerSerie"); photo("71-repos")
        app.swipeUp(); photo("72-seance-bas")
        aller("Remplacer"); photo("73-remplacer"); toucher("Annuler")
        toucher("menuSeance"); photo("74-menu"); aller("Terminer la séance"); photo("75-terminer")
        toucher("enregistrerSeance"); photo("76-bilan", 1.5)
    }

    @MainActor func test05Effort() {
        lancer("demo")
        onglet("Démarrer"); aller("Course"); aller("partir"); refuser()
        photo("80-course", 4)
        app.swipeUp(); photo("81-course-bas")
        toucher("pause"); toucher("terminerEffort"); photo("82-fin-course")
        toucher("enregistrerSeance"); photo("83-bilan-course", 1.5); toucher("fermerBilan"); retour()
        aller("Tabata"); aller("lancerMinuteur"); photo("84-tabata-prepa"); photo("85-tabata-effort", 10)
        toucher("pause"); photo("86-tabata-pause")
        toucher("terminerEffort"); toucher("enregistrerSeance"); toucher("fermerBilan")
        onglet("Progrès"); aller("Historique"); aller("Course", haut: false); photo("87-detail-course", 3)
    }

    @MainActor func test06Illisible() {
        lancer("illisible")
        _ = app.navigationBars["Données illisibles"].waitForExistence(timeout: 20)
        photo("90-illisible")
    }
}
