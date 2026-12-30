import Foundation
import KazFitCore
import Observation

/// Conduit les séances au chronomètre : sorties, machines, minuteurs et mobilité.
/// Le temps vient toujours de dates : verrouillage, arrière-plan ou fermeture forcée ne le faussent pas.
@Observable final class Meneur {
    struct Etat: Codable {
        var seance: UUID
        var chrono: Chrono
        var plan: PlanIntervalles?
        var avancement = Avancement()
        var activite: Activite?
        var machineID: String?
        var rounds = 0
        var fcSomme = 0.0, fcNombre = 0, fcMax = 0
        var wattsSomme = 0.0, wattsNombre = 0
        var ancre: Ancre
    }

    let magasin: Magasin
    let capteurs: Capteurs
    let localisation = Localisation()
    private(set) var etat: Etat?
    private(set) var suivi: Suivi?
    @ObservationIgnored private var boucle: Task<Void, Never>?
    @ObservationIgnored private var journal: FileHandle?
    @ObservationIgnored private var bipFait = ""
    @ObservationIgnored private var derniereMesure = Date.distantPast
    @ObservationIgnored private var dernierDirect = Date.distantPast
    @ObservationIgnored private var toursDits = 0
    private static let cle = "etatEffort"

    init(_ m: Magasin, _ c: Capteurs) { magasin = m; capteurs = c }

    var seance: Seance? { etat == nil ? nil : magasin.active }
    var enPause: Bool { etat?.chrono.enPause ?? false }
    func temps(_ t: Date = .now) -> Double { etat?.chrono.ecoule(t) ?? 0 }
    var distance: Double { suivi?.distance ?? capteurs.machineActive?.distance ?? 0 }
    var segment: Segment? { etat.flatMap { e in e.plan.flatMap { e.avancement.segment($0) } } }
    var suivant: Segment? { etat.flatMap { e in e.plan.flatMap { e.avancement.suivant($0) } } }
    var planFini: Bool { etat.map { e in e.plan.map { e.avancement.fini($0) } ?? false } ?? false }
    private var fichier: URL { magasin.emplacement.dossier.appending(path: "sortie-en-cours.txt") }

    // MARK: Départ et reprise

    func demarrer(_ s: Seance, plan: PlanIntervalles? = nil, activite: Activite? = nil, machineID: String? = nil) {
        var s = s
        s.fin = nil
        magasin.enregistrer(s)
        etat = Etat(seance: s.id, chrono: Chrono(debut: s.debut), plan: plan, activite: activite, machineID: machineID, ancre: Horloge.ancre)
        bipFait = ""
        toursDits = 0
        if let activite {
            try? FileManager.default.removeItem(at: fichier)
            FileManager.default.createFile(atPath: fichier.path, contents: nil, attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
            suivi = Suivi(activite: activite, pauseAuto: magasin.reglages.pauseAuto, tourAuto: magasin.reglages.tourAuto)
            ouvrirJournal()
            #if DEBUG
            if Essai.mode != nil { avancerEssai() }
            #endif
        } else { suivi = nil }
        garder()
        lancer(debutPas: s.debut)
        if let x = segment { annoncer(x) }
    }

    func reprendre() {
        guard let s = magasin.active, let d = magasin.emplacement.preferences.data(forKey: Self.cle), var e = try? JSONDecoder().decode(Etat.self, from: d), e.seance == s.id else {
            // Séance chronométrée sans état lisible : on repart de sa date de début, sans rien perdre d'autre.
            if let s = magasin.active, s.genre != .musculation {
                etat = Etat(seance: s.id, chrono: Chrono(debut: s.debut), activite: s.cardio?.activite, machineID: s.cardio?.machineID, ancre: Horloge.ancre)
                etat?.chrono.pause(.now)
                relire()
            }
            return
        }
        let derive = e.ancre.derive()
        if derive != 0 { e.chrono.decaler(derive) }
        etat = e
        relire()
        // Les valeurs sont lues avant : modifier `etat` tout en le lisant fait planter l'app.
        let ecoule = temps(), parcouru = distance
        if let p = e.plan { etat?.avancement.avancer(p, temps: ecoule, distance: parcouru) }
        garder()
        lancer(debutPas: s.debut)
    }
    private func relire() {
        guard let a = etat?.activite else { return }
        let depart = Suivi(activite: a, pauseAuto: magasin.reglages.pauseAuto, tourAuto: magasin.reglages.tourAuto)
        suivi = JournalTrace.relire((try? String(contentsOf: fichier, encoding: .utf8)) ?? "", dans: depart)
        toursDits = suivi?.tours.count ?? 0
        if !FileManager.default.fileExists(atPath: fichier.path) { FileManager.default.createFile(atPath: fichier.path, contents: nil) }
        ouvrirJournal()
        // Termine proprement une ligne coupée.
        noter("\n")
    }
    private func ouvrirJournal() {
        journal = try? FileHandle(forWritingTo: fichier)
        _ = try? journal?.seekToEnd()
        localisation.recevoir = { [weak self] in self?.recevoir($0) }
    }
    private func noter(_ l: String) { try? journal?.write(contentsOf: Data(l.utf8)) }

    private func recevoir(_ p: PointGPS) {
        // iOS livre parfois une vieille position en mémoire.
        guard let e = etat, !e.chrono.enPause, p.t > e.chrono.debut.addingTimeInterval(-1) else { return }
        noter(JournalTrace.ligne(p))
        suivi?.ajouter(p)
        direTours()
    }

    private func lancer(debutPas: Date) {
        capteurs.reconnecter()
        if let a = etat?.activite, !enPause { localisation.demarrer(a, pasDepuis: debutPas) }
        // Dehors, le GPS suffit à garder l'app active ; sinon un son muet le fait.
        Sons.commun.tenir(!enPause)
        boucle?.cancel()
        boucle = Task { [weak self] in
            while !Task.isCancelled {
                self?.battre()
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
        programmerFin()
        direct()
    }

    // MARK: Chaque battement

    private func battre() {
        guard var e = etat, !e.chrono.enPause else { return }
        let t = e.chrono.ecoule(.now)
        if Date.now.timeIntervalSince(derniereMesure) >= 1 {
            derniereMesure = .now
            let d = e.ancre.derive()
            if d != 0 { e.chrono.decaler(d); etat = e; garder(); programmerFin(); return }
            if let f = capteurs.fc { e.fcSomme += Double(f); e.fcNombre += 1; e.fcMax = max(e.fcMax, f) }
            if let w = capteurs.machineActive?.watts, w > 0 { e.wattsSomme += w; e.wattsNombre += 1 }
            etat = e
            if Int(t) % 10 == 0 { garder() }
            if Date.now.timeIntervalSince(dernierDirect) >= 15, e.activite != nil { direct() }
        }
        guard let p = e.plan else { return }
        let n = e.avancement.avancer(p, temps: t, distance: distance)
        if n > 0 {
            etat = e
            garder()
            if let s = e.avancement.segment(p) { annoncer(s) } else { finirPlan() }
            direct()
        } else if let r = e.avancement.reste(p, temps: t) {
            let sec = Int(r.rounded(.up))
            let marque = "\(e.avancement.index)-\(sec)"
            guard marque != bipFait else { return }
            bipFait = marque
            if (1...3).contains(sec) { Sons.commun.bip(.decompte) }
            if sec == 10, let s = e.avancement.segment(p), s.genre == .effort, (s.duree ?? 0) >= 40 { Sons.commun.dire("Plus que dix secondes") }
        }
    }

    private func annoncer(_ s: Segment) {
        Sons.commun.bip(s.genre.calme ? .repos : .depart)
        var t = s.libelle
        if let d = s.duree, d >= 15 { t += ", " + Self.parler(d) } else if let d = s.distance { t += ", \(Texte.nombre(d, 0)) mètres" }
        if !s.consigne.isEmpty { t += ". " + s.consigne }
        Sons.commun.dire(t, interrompre: true)
    }
    private func finirPlan() {
        Sons.commun.bip(.fin)
        Sons.commun.dire("Terminé, bravo", interrompre: true)
        // Dehors et sur machine, on peut continuer ; un minuteur s'arrête.
        if etat?.activite == nil, etat?.machineID == nil { pauser() }
        Rappels.centre.removePendingNotificationRequests(withIdentifiers: ["effort"])
    }
    private func direTours() {
        guard let s = suivi, s.tours.count > toursDits, let l = s.tours.last else { return }
        toursDits = s.tours.count
        direct()
        guard magasin.reglages.annonceKm, segment?.genre != .effort || etat?.plan == nil else { return }
        let km = s.distance / 1000
        Sons.commun.dire("\(Texte.nombre(km, 1)) kilomètre\(km >= 2 ? "s" : ""). \(Self.parler(s.dureeActive)). Dernier tour : \(l.allure.map { Self.parler($0) } ?? "") au kilomètre.")
    }
    static func parler(_ s: Double) -> String {
        let t = Int(s.rounded()), h = t / 3600, m = t / 60 % 60, r = t % 60
        return [h > 0 ? "\(h) heure\(h > 1 ? "s" : "")" : nil, m > 0 ? "\(m) minute\(m > 1 ? "s" : "")" : nil, r > 0 && h == 0 ? "\(r) seconde\(r > 1 ? "s" : "")" : nil].compactMap { $0 }.joined(separator: " ")
    }

    // MARK: Commandes

    func pauser() {
        guard etat?.chrono.enPause == false else { return }
        etat?.chrono.pause(.now)
        if suivi != nil { suivi?.pause(); noter(JournalTrace.pause); localisation.arreter() }
        Sons.commun.tenir(false)
        garder()
        programmerFin()
        direct()
    }
    func relancer() {
        guard etat?.chrono.enPause == true, let s = magasin.active else { return }
        etat?.ancre = Horloge.ancre
        etat?.chrono.reprendre(.now)
        if suivi != nil { suivi?.reprendre(); noter(JournalTrace.reprise) }
        garder()
        lancer(debutPas: s.debut)
    }
    func passer() {
        guard var e = etat, let p = e.plan else { return }
        e.avancement.passer(p, temps: temps(), distance: distance)
        etat = e
        if let s = segment { annoncer(s) } else { finirPlan() }
        garder(); programmerFin(); direct()
    }
    func revenir() {
        let t = temps(), d = distance
        etat?.avancement.revenir(temps: t, distance: d)
        bipFait = ""
        garder(); programmerFin(); direct()
    }
    func tour() {
        if suivi != nil { suivi?.tourManuel(); noter(JournalTrace.tour); direTours() } else { etat?.rounds += 1 }
        Sons.commun.vibrer()
        garder()
    }
    func corrigerTour(_ n: Int) {
        let r = max(0, (etat?.rounds ?? 0) + n)
        etat?.rounds = r
        garder()
    }

    private func garder() {
        let p = magasin.emplacement.preferences
        guard let e = etat else { p.removeObject(forKey: Self.cle); return }
        p.set(try? JSONEncoder().encode(e), forKey: Self.cle)
    }

    /// Filet de sécurité : si iOS ferme l'app, une notification annonce quand même la fin.
    private func programmerFin() {
        Rappels.centre.removePendingNotificationRequests(withIdentifiers: ["effort"])
        guard let e = etat, let p = e.plan, let f = e.avancement.finPrevue(p), let d = e.chrono.echeance(f), d > .now else { return }
        Rappels.poser("effort", titre: p.nom, texte: "Séance terminée.", a: d.addingTimeInterval(1), son: magasin.reglages.sons)
    }

    private func direct() {
        guard let e = etat, let s = magasin.active else { return }
        dernierDirect = .now
        let t = temps()
        let zero = Date.now.addingTimeInterval(-t)
        var detail = suivi.map { "\(Texte.km($0.distance)) km, \(Texte.allure($0.allureInstantanee(.now) ?? $0.allureMoyenne)) /km" } ?? (suivant.map { "Ensuite : \($0.libelle)" } ?? s.titre)
        if let f = capteurs.fc { detail += ", \(f) bpm" }
        let icone = e.activite?.icone ?? s.genre.icone
        if e.chrono.enPause {
            Direct.montrer(titre: s.titre, icone: icone, .init(phase: planFini ? "Terminé" : "Pause", detail: detail, fin: nil, debut: nil, valeur: Texte.duree(t), calme: true))
        } else if let p = e.plan, let x = segment, let r = e.avancement.reste(p, temps: t) {
            Direct.montrer(titre: s.titre, icone: icone, .init(phase: x.libelle, detail: detail, fin: .now.addingTimeInterval(r), debut: nil, valeur: nil, calme: x.genre.calme))
        } else {
            Direct.montrer(titre: s.titre, icone: icone, .init(phase: segment?.libelle ?? s.titre, detail: detail, fin: nil, debut: zero, valeur: nil, calme: false))
        }
    }

    // MARK: Fin

    /// Résumé proposé à l'écran de fin, encore modifiable.
    func resume() -> ResumeCardio {
        guard let e = etat else { return ResumeCardio() }
        var r = suivi?.resume() ?? ResumeCardio(machineID: e.machineID, dureeActive: temps())
        if suivi != nil {
            if r.dureeActive < 1 { r.dureeActive = temps() }
            if localisation.pas > 0, r.dureeActive > 60 { r.cadence = (Double(localisation.pas) / r.dureeActive * 60).rounded() }
        }
        if e.fcNombre > 0 { r.fcMoyenne = Int((e.fcSomme / Double(e.fcNombre)).rounded()); r.fcMax = e.fcMax }
        if e.wattsNombre > 0 { r.watts = (e.wattsSomme / Double(e.wattsNombre)).rounded() }
        if e.rounds > 0 { r.rounds = e.rounds }
        if e.machineID != nil, let m = capteurs.machine { r.distance = m.distance; r.vitesse = m.vitesse; r.inclinaison = m.inclinaison; r.resistance = m.resistance; r.cadence = m.cadence }
        return r
    }

    func terminer(_ r: ResumeCardio, ressenti: Int?, note: String) -> Seance? {
        guard var s = magasin.active, etat != nil else { return nil }
        s.fin = max(s.debut.addingTimeInterval(1), etat?.chrono.pauseDepuis ?? .now)
        s.cardio = r
        s.ressenti = ressenti
        s.note = note
        s.kcal = Calories.estimer(s, poids: magasin.poids).rounded()
        let points = suivi?.points ?? []
        magasin.enregistrer(s)
        if points.count > 1 { magasin.enregistrer(trace: points, pour: s.id, date: s.debut) }
        magasin.marquerFaite(s)
        // Le journal n'est effacé qu'une fois la trace en base.
        if magasin.erreurEcriture == nil { try? FileManager.default.removeItem(at: fichier) }
        nettoyer()
        publier(s, magasin)
        return s
    }
    func abandonner() {
        if let s = magasin.active { magasin.supprimer(s) }
        try? FileManager.default.removeItem(at: fichier)
        nettoyer()
    }
    private func nettoyer() {
        boucle?.cancel()
        localisation.arreter()
        try? journal?.close()
        journal = nil
        etat = nil
        suivi = nil
        garder()
        Sons.commun.taire()
        Sons.commun.tenir(false)
        Rappels.centre.removePendingNotificationRequests(withIdentifiers: ["effort"])
        Direct.arreter()
    }

    #if DEBUG
    private func avancerEssai() {
        etat?.chrono.avancer(900)
        let d = Date.now.addingTimeInterval(-900)
        for i in 0..<900 { let p = Localisation.pointSimule(i, d.addingTimeInterval(Double(i))); noter(JournalTrace.ligne(p)); suivi?.ajouter(p) }
        toursDits = suivi?.tours.count ?? 0
    }
    #endif
}
