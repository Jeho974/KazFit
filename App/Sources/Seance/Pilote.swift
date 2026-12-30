import Foundation
import KazFitCore
import Observation

/// Conduit la séance de musculation en cours. Tout ce qui compte est écrit sur le disque à chaque geste.
@Observable final class Pilote {
    /// État annexe, gardé hors de la base : il ne sert qu'à reprendre exactement au même endroit.
    private struct Etat: Codable {
        var seance: UUID
        var repos: Repos?
        var position: Deroulement.Position?
        var chronoSerie: Date?
        var ancre: Ancre
    }

    let magasin: Magasin
    private(set) var repos: Repos?
    private(set) var position: Deroulement.Position?
    /// Départ du chronomètre d'une série mesurée en temps.
    private(set) var chronoSerie: Date?
    @ObservationIgnored private var ancre = Horloge.ancre
    @ObservationIgnored private var attente: Task<Void, Never>?
    private static let cle = "etatSeance"

    init(_ m: Magasin) { magasin = m }

    var seance: Seance? { magasin.active }
    var exercice: ExerciceSeance? { position.flatMap { p in seance.flatMap { $0.exercices.indices.contains(p.exercice) ? $0.exercices[p.exercice] : nil } } }
    var serie: Serie? { position.flatMap { p in exercice.flatMap { $0.series.indices.contains(p.serie) ? $0.series[p.serie] : nil } } }

    // MARK: Départ et reprise

    func demarrer(_ s: Seance) {
        magasin.enregistrer(s)
        ancre = Horloge.ancre
        position = Deroulement.courante(s)
        repos = nil
        chronoSerie = nil
        garder()
        direct()
        if !magasin.reglages.rappels { Task { _ = await Rappels.autoriser() } }
    }

    /// Retrouve le repos et la série en cours après une fermeture de l'app.
    func reprendre() {
        guard let s = seance else { return }
        if let d = magasin.emplacement.preferences.data(forKey: Self.cle), let e = try? JSONDecoder().decode(Etat.self, from: d), e.seance == s.id {
            repos = e.repos
            chronoSerie = e.chronoSerie
            ancre = e.ancre
            corrigerHorloge()
            if let p = e.position, s.exercices.indices.contains(p.exercice), s.exercices[p.exercice].series.indices.contains(p.serie) { position = p } else { position = Deroulement.courante(s) }
        } else { position = Deroulement.courante(s) }
        if let r = repos, r.fini(.now) { repos = nil }
        programmerRepos()
        direct()
    }

    private func garder() {
        guard let s = seance else { magasin.emplacement.preferences.removeObject(forKey: Self.cle); return }
        magasin.emplacement.preferences.set(try? JSONEncoder().encode(Etat(seance: s.id, repos: repos, position: position, chronoSerie: chronoSerie, ancre: ancre)), forKey: Self.cle)
    }

    /// L'heure de l'iPhone a pu être changée à la main : on décale les repères.
    func corrigerHorloge() {
        let d = ancre.derive()
        guard d != 0 else { return }
        repos?.debut.addTimeInterval(d)
        chronoSerie?.addTimeInterval(d)
        programmerRepos()
        garder()
    }

    // MARK: Modifications

    func modifier(_ f: (inout Seance) -> Void) {
        guard var s = seance else { return }
        f(&s)
        magasin.enregistrer(s)
        if let p = position, !(s.exercices.indices.contains(p.exercice) && s.exercices[p.exercice].series.indices.contains(p.serie)) {
            position = Deroulement.courante(s, depuis: min(p.exercice, max(0, s.exercices.count - 1)))
        } else if position == nil { position = Deroulement.courante(s) }
        garder()
    }
    func modifierSerie(_ f: (inout Serie) -> Void) {
        guard let p = position else { return }
        modifier { s in f(&s.exercices[p.exercice].series[p.serie]) }
    }
    func choisir(_ p: Deroulement.Position) { position = p; chronoSerie = nil; garder() }
    func choisir(exercice i: Int) {
        guard let e = seance?.exercices[i] else { return }
        choisir(.init(i, e.series.firstIndex { !$0.faite } ?? max(0, e.series.count - 1)))
    }

    /// Valide la série choisie, prépare la suivante et lance le repos.
    func valider() {
        guard let p = position, let s = seance, s.exercices.indices.contains(p.exercice), s.exercices[p.exercice].series.indices.contains(p.serie) else { return }
        let deja = s.exercices[p.exercice].series[p.serie].faite
        modifier { x in
            var y = x.exercices[p.exercice].series[p.serie]
            if let d = chronoSerie { y.duree = max(1, Int(Date.now.timeIntervalSince(d))) }
            y.valideeA = deja ? y.valideeA : .now
            x.exercices[p.exercice].series[p.serie] = y
            // La charge ou les répétitions corrigées servent de point de départ aux séries suivantes du même type.
            if !deja {
                for k in x.exercices[p.exercice].series.indices where k > p.serie && !x.exercices[p.exercice].series[k].faite && x.exercices[p.exercice].series[k].type == y.type {
                    x.exercices[p.exercice].series[k].charge = y.charge
                }
            }
        }
        chronoSerie = nil
        guard !deja, let n = seance else { position = seance.flatMap { Deroulement.courante($0, depuis: p.exercice) } ?? p; garder(); return }
        let (suivante, r) = Deroulement.apres(n, p)
        position = suivante ?? p
        if r > 0, suivante != nil { lancerRepos(Double(r)) } else { arreterRepos() }
        Sons.commun.vibrer()
        garder()
        direct()
    }
    func annulerValidation(_ p: Deroulement.Position) {
        modifier { $0.exercices[p.exercice].series[p.serie].valideeA = nil }
        choisir(p)
        arreterRepos()
    }

    func chronometrer() { chronoSerie = chronoSerie == nil ? .now : nil; garder() }

    // MARK: Repos

    func lancerRepos(_ d: Double) {
        repos = Repos(debut: .now, duree: d)
        programmerRepos()
        garder()
        direct()
    }
    func ajusterRepos(_ d: Double) {
        guard var r = repos else { return }
        r.ajuster(d, .now)
        if r.fini(.now) { arreterRepos() } else { repos = r; programmerRepos(); garder(); direct() }
    }
    func arreterRepos() {
        repos = nil
        attente?.cancel()
        Rappels.centre.removePendingNotificationRequests(withIdentifiers: ["repos"])
        garder()
        direct()
    }

    private func programmerRepos() {
        attente?.cancel()
        Rappels.centre.removePendingNotificationRequests(withIdentifiers: ["repos"])
        guard let r = repos, !r.fini(.now) else { return }
        Rappels.poser("repos", titre: "Repos terminé", texte: suite ?? "C’est reparti.", a: r.fin, son: magasin.reglages.sons)
        attente = Task { [weak self] in
            for avant in [3.0, 2, 1] {
                let d = r.reste(.now) - avant
                if d > 0 {
                    try? await Task.sleep(for: .seconds(d))
                    guard !Task.isCancelled else { return }
                    Sons.commun.bip(.decompte)
                }
            }
            try? await Task.sleep(for: .seconds(r.reste(.now)))
            guard !Task.isCancelled, let self, self.repos == r else { return }
            // Au réveil de l'app, un repos fini depuis longtemps ne sonne plus : la notification l'a déjà fait.
            if Date.now.timeIntervalSince(r.fin) < 1.5 {
                Rappels.centre.removePendingNotificationRequests(withIdentifiers: ["repos"])
                Sons.commun.bip(.fin)
                if let t = self.suite { Sons.commun.dire(t) }
            }
            self.repos = nil
            self.garder()
            self.direct()
        }
    }

    /// Ce qui vient, en une phrase : « Squat à la barre, 80 kg, 8 répétitions ».
    var suite: String? {
        guard let e = exercice, let s = serie, let x = magasin.catalogue.parID[e.exerciceID], !s.faite else { return nil }
        var t = magasin.nom(x.id)
        if let c = s.charge, c > 0, x.mesure == .charge { t += ", \(Texte.nombre(c)) kilos" }
        if x.mesure == .duree, let d = s.duree { t += ", \(d) secondes" } else if let r = s.reps { t += ", \(r) répétitions" }
        return t
    }

    private func direct() {
        guard let s = seance else { return }
        let detail = suite ?? "Dernière série faite"
        if let r = repos {
            Direct.montrer(titre: s.titre, icone: s.genre.icone, .init(phase: "Repos", detail: detail, fin: r.fin, debut: nil, valeur: nil, calme: true))
        } else {
            Direct.montrer(titre: s.titre, icone: s.genre.icone, .init(phase: "Séance", detail: detail, fin: nil, debut: s.debut, valeur: nil, calme: false))
        }
    }

    // MARK: Fin

    /// Clôt la séance et renvoie son bilan, ou `nil` si rien n'a été fait.
    func terminer(ressenti: Int?, note: String) -> Seance? {
        guard let s = seance else { return nil }
        // Une séance oubliée s'arrête à la dernière série validée, pas au moment où l'on rouvre l'app.
        let derniere = s.exercices.flatMap { $0.series.compactMap(\.valideeA) }.max()
        let fin = derniere.map { Date.now.timeIntervalSince($0) > 1800 ? $0 : Date.now } ?? .now
        var x = Deroulement.conclure(s, fin: fin)
        guard x.seriesFaites > 0 || x.exercices.contains(where: { !$0.series.isEmpty }) else { abandonner(); return nil }
        x.ressenti = ressenti
        x.note = note
        x.kcal = Calories.estimer(x, poids: magasin.poids).rounded()
        nettoyer()
        magasin.enregistrer(x)
        magasin.marquerFaite(x)
        publier(x, magasin)
        return x
    }
    func abandonner() {
        guard let s = seance else { return }
        nettoyer()
        magasin.supprimer(s)
    }
    private func nettoyer() {
        arreterRepos()
        position = nil
        chronoSerie = nil
        magasin.emplacement.preferences.removeObject(forKey: Self.cle)
        Direct.arreter()
    }
}

/// Après l'enregistrement d'une séance : Santé si l'option est active, widget, sauvegarde automatique.
func publier(_ s: Seance, _ m: Magasin) {
    #if !LITE
    if m.reglages.sante { Task { await Sante.enregistrer(s) } }
    #endif
    m.actualiserWidget()
    Task { await m.sauvegardeAutomatique() }
}
