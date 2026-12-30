#if DEBUG
import Foundation
import KazFitCore

/// Données synthétiques des tests d'interface et des captures. Absent des versions publiées.
/// Arguments : -essai vierge | demo | illisible, et -garder pour rouvrir la base précédente.
enum Essai {
    static var mode: String? {
        let a = ProcessInfo.processInfo.arguments
        return a.firstIndex(of: "-essai").flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil }
    }
    static var garder: Bool { ProcessInfo.processInfo.arguments.contains("-garder") }

    static func emplacement() -> Emplacement? {
        guard let mode else { return nil }
        let racine = URL.temporaryDirectory.appending(path: "essai", directoryHint: .isDirectory)
        let prefs = UserDefaults(suiteName: "essai") ?? .standard
        if !garder {
            try? FileManager.default.removeItem(at: racine)
            prefs.removePersistentDomain(forName: "essai")
        }
        let e = Emplacement(dossier: racine.appending(path: "base", directoryHint: .isDirectory), documents: racine.appending(path: "documents", directoryHint: .isDirectory), preferences: prefs)
        try? FileManager.default.createDirectory(at: e.dossier, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: e.documents, withIntermediateDirectories: true)
        if mode == "illisible", !garder {
            try? Data(repeating: 0x5A, count: 40_000).write(to: e.fichier)
            var c = Contenu()
            c.lieux = [Lieu(nom: "Maison", icone: "house.fill", materiel: ["chaise"], inventaire: .maison)]
            c.reglages = { var r = Reglages(); r.accueilFait = true; return r }()
            let d = Sauvegardes(documents: e.documents).dossier
            try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
            try? Sauvegarde(contenu: c).encoder().write(to: d.appending(path: Sauvegardes.nom("KazFit-auto")))
        }
        return e
    }

    static func preparer(_ m: Magasin) {
        guard mode == "demo", !garder, m.seances.isEmpty else { return }
        m.remplacer(par: contenu(m))
        let d = m.sauvegardes.dossier
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        try? Sauvegarde(contenu: m.contenu(photos: false)).encoder().write(to: d.appending(path: Sauvegardes.nom("KazFit-auto")))
    }

    /// Dix semaines d'entraînement inventées, avec des sorties au milieu de l'océan Indien.
    static func contenu(_ m: Magasin, semaines: Int = 10) -> Contenu {
        var c = Contenu()
        let cal = Calendar.current, maintenant = Date.now
        let salle = Lieu.modeles(m.catalogue)[1], maison = Lieu.modeles(m.catalogue)[0]
        c.lieux = [salle, maison]
        let base = m.fournis.first { $0.modele == "fullbody_debutant" } ?? m.fournis[0]
        let p = base.copie()
        c.programmes = [p]
        let lundi = cal.dateInterval(of: .weekOfYear, for: maintenant)?.start ?? maintenant
        let mouvements: [(String, Double, Double)] = [("squat_barre", 60, 2.5), ("dev_couche_barre", 50, 1.25), ("rowing_barre", 45, 1.25), ("souleve_roumain_barre", 60, 2.5), ("dev_epaules_halteres", 14, 0.4)]
        for s in 0..<semaines {
            for (k, jour) in [0, 2, 4].enumerated() {
                let d = lundi.addingTimeInterval(Double(-(s * 7) + jour) * 86_400 + 18 * 3600)
                guard d.addingTimeInterval(4200) < maintenant else { continue }
                let rang = Double(semaines - s)
                var x = Seance(titre: "Corps entier \(["A", "B", "C"][k])", debut: d, fin: d.addingTimeInterval(3300 + Double(k) * 300), lieuID: salle.id, ressenti: 6 + k % 3)
                x.exercices = mouvements.enumerated().filter { ($0.offset + k) % 5 != 0 }.map { _, v in
                    let ch = m.catalogue.parID[v.0].map { m.chargeur($0, lieu: salle).plusProche(v.1 + v.2 * rang) } ?? v.1
                    return ExerciceSeance(exerciceID: v.0, series: (0..<3).map { Serie(charge: ch, reps: 10 - $0, valideeA: d.addingTimeInterval(Double($0) * 180)) }, repos: 90, cible: Cible(repsMin: 8, repsMax: 12))
                }
                x.kcal = Calories.estimer(x, poids: 70)
                c.seances.append(x)
            }
            let d = lundi.addingTimeInterval(Double(-(s * 7) + 5) * 86_400 + 7 * 3600)
            guard d.addingTimeInterval(3000) < maintenant else { continue }
            var suivi = Suivi(activite: .course)
            let vitesse = 2.7 + Double(semaines - s) * 0.03, n = 1700 + (semaines - s) * 40
            for i in 0..<n where i % 2 == 0 {
                let a = Double(i) / Double(n) * 2 * .pi, r = vitesse * Double(n) / (2 * .pi) / 111_195
                suivi.ajouter(PointGPS(t: d.addingTimeInterval(Double(i)), lat: -30 + r * sin(a) * (1 + 0.15 * sin(3 * a)), lon: 70 + r * 1.15 * (1 - cos(a)) , alt: 20 + 12 * sin(2 * a), precision: 5))
            }
            var x = Seance(genre: .exterieur, titre: "Course", debut: d, fin: d.addingTimeInterval(Double(n)), ressenti: 6)
            x.cardio = suivi.resume()
            x.kcal = Calories.estimer(x, poids: 70)
            c.seances.append(x)
            c.traces.append(TraceSauvee(id: x.id, points: suivi.points))
        }
        c.planning = Calendrier.planifier(p, debut: maintenant, jours: [2, 4, 6], heure: 18, calendrier: cal)
        c.fiches = [FicheExercice(id: "squat_barre", favori: true, note: "Barres de sécurité au 5e trou"), FicheExercice(id: "tractions", favori: true)]
        for k in 0..<10 { c.mesures.append(MesureCorps(genre: .poids, valeur: 74 - Double(k) * 0.2, date: maintenant.addingTimeInterval(Double(k - 10) * 7 * 86_400))) }
        var r = Reglages()
        r.accueilFait = true; r.objectif = .muscle; r.niveau = .intermediaire; r.lieuActif = salle.id; r.programmeActif = p.id; r.suiviCorps = true; r.rappelSauvegarde = false
        c.reglages = r
        return c
    }
}
#endif
