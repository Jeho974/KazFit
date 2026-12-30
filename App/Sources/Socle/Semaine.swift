import Foundation
import KazFitCore
import WidgetKit

/// Lecture de la semaine et préparation des séances.
extension Magasin {
    var calendrier: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "fr_FR")
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        return c
    }
    var debutSemaine: Date { calendrier.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now }
    var seancesSemaine: [Seance] { let d = debutSemaine; return Array(seances.prefix { $0.debut >= d }) }

    var joursSemaine: [Lambrequin.Jour] {
        let c = calendrier, d = debutSemaine, faites = seancesSemaine
        return (0..<7).map { i in
            let j = c.date(byAdding: .day, value: i, to: d) ?? d
            return Lambrequin.Jour(id: i, lettre: ["L", "M", "M", "J", "V", "S", "D"][i], nom: j.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "fr_FR"))),
                                   fait: faites.contains { c.isDate($0.debut, inSameDayAs: j) },
                                   prevu: planning.contains { $0.statut == .prevue && c.isDate($0.date, inSameDayAs: j) }, aujourdhui: c.isDateInToday(j))
        }
    }

    func programme(_ id: UUID?) -> Programme? { programmes.first { $0.id == id } }
    func jour(_ r: RefProgramme) -> JourProgramme? {
        guard let p = programme(r.programmeID), p.semaines.indices.contains(r.semaine), p.semaines[r.semaine].jours.indices.contains(r.jour) else { return nil }
        return p.semaines[r.semaine].jours[r.jour]
    }

    /// Prochaine séance prévue : celle d'aujourd'hui, sinon la première à venir.
    var prochaine: SeancePrevue? {
        let auj = calendrier.startOfDay(for: .now)
        return planning.first { $0.statut == .prevue && $0.date >= auj && jour($0.ref) != nil }
    }
    var manquees: [SeancePrevue] { Calendrier.manquees(planning, maintenant: .now, calendrier: calendrier).filter { jour($0.ref) != nil } }

    /// Séance prête à démarrer, avec des charges réalisables dans le lieu actif.
    func preparer(_ j: JourProgramme, ref: RefProgramme? = nil) -> Seance {
        let p = programme(ref?.programmeID)
        let decharge = ref.flatMap { r in p.flatMap { $0.semaines.indices.contains(r.semaine) ? $0.semaines[r.semaine].decharge : nil } } ?? false
        return Deroulement.preparer(j, ref: ref, methode: p?.progression ?? reglages.progression, decharge: decharge, lieuID: lieu?.id, historique: seances, catalogue: catalogue, fiches: fiches) { self.chargeur($0) }
    }
    func preparer(exercice x: Exercice, avant s: Seance? = nil) -> ExerciceSeance {
        Deroulement.exercice(x, series: 3, repos: fiche(x.id).repos ?? reglages.reposDefaut, methode: fiche(x.id).progression ?? reglages.progression, historique: seances, chargeur: chargeur(x, lieu: lieu(s?.lieuID)))
    }

    /// Coche la séance prévue correspondante, si elle existe.
    func marquerFaite(_ s: Seance) {
        guard let r = s.programme, var p = planning.first(where: { $0.ref == r && $0.statut == .prevue }) else { return }
        p.statut = .faite
        p.seanceID = s.id
        enregistrer([p])
    }

    func actualiserWidget() {
        let p = prochaine
        Partage.ecrire(ApercuWidget(titre: p?.titre ?? "Séance libre", detail: p.map { $0.date.formatted(.relative(presentation: .named)) } ?? "Quand vous voulez",
                                    date: p?.date ?? .now, seancesSemaine: seancesSemaine.count, objectifSemaine: reglages.jours))
        WidgetCenter.shared.reloadAllTimelines()
    }
}
