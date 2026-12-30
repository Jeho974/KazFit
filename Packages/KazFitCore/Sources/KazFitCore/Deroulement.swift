import Foundation

/// Enchaînement d'une séance de musculation : quelle série vient ensuite, et avec quel repos.
public enum Deroulement {
    public struct Position: Hashable, Codable, Sendable {
        public var exercice: Int
        public var serie: Int
        public init(_ e: Int, _ s: Int) { exercice = e; serie = s }
    }

    /// Exercices enchaînés avec celui-ci, lui compris. Seuls les voisins de même groupe comptent.
    public static func groupe(_ s: Seance, _ i: Int) -> Range<Int> {
        guard s.exercices.indices.contains(i), let g = s.exercices[i].groupe else { return i..<(i + 1) }
        var a = i, b = i + 1
        while a > 0, s.exercices[a - 1].groupe == g { a -= 1 }
        while b < s.exercices.count, s.exercices[b].groupe == g { b += 1 }
        return a..<b
    }

    /// Prochaine série à faire dans le bloc d'un exercice, tour par tour.
    static func dansBloc(_ s: Seance, _ r: Range<Int>) -> Position? {
        let m = r.map { s.exercices[$0].series.count }.max() ?? 0
        for k in 0..<m { for i in r where k < s.exercices[i].series.count && !s.exercices[i].series[k].faite && s.exercices[i].douleur != true { return Position(i, k) } }
        return nil
    }

    /// Première série à faire, en commençant par le bloc `depuis`.
    public static func courante(_ s: Seance, depuis i: Int = 0) -> Position? {
        guard !s.exercices.isEmpty else { return nil }
        let n = s.exercices.count, d = max(0, min(n - 1, i))
        var vus = Set<Int>()
        for k in (0..<n).map({ ($0 + d) % n }) where !vus.contains(k) {
            let r = groupe(s, k)
            vus.formUnion(r)
            if let p = dansBloc(s, r) { return p }
        }
        return nil
    }

    /// Après avoir validé la série `p` : la suivante, et le repos conseillé en secondes.
    public static func apres(_ s: Seance, _ p: Position) -> (suivante: Position?, repos: Int) {
        guard let n = courante(s, depuis: p.exercice) else { return (nil, 0) }
        let e = s.exercices[p.exercice], bloc = groupe(s, p.exercice)
        let faite = e.series.indices.contains(p.serie) ? e.series[p.serie] : nil
        // Dans un superset, on enchaîne jusqu'à la fin du tour.
        if bloc.count > 1, bloc.contains(n.exercice), n.serie == p.serie { return (n, 0) }
        if n.exercice == p.exercice, s.exercices[n.exercice].series[n.serie].type == .degressive { return (n, 0) }
        if faite?.type == .echauffement { return (n, min(60, e.repos)) }
        return (n, s.exercices[bloc.upperBound - 1].repos)
    }

    /// Transforme une journée de programme en séance prête, charges comprises.
    public static func preparer(_ j: JourProgramme, ref: RefProgramme? = nil, methode: MethodeProgression = .double, decharge: Bool = false, lieuID: UUID? = nil,
                                historique: [Seance], catalogue c: Catalogue, fiches: [String: FicheExercice] = [:], debut: Date = Date(),
                                chargeur: (Exercice) -> Chargeur) -> Seance {
        var l: [ExerciceSeance] = []
        for (g, b) in j.blocs.enumerated() {
            for p in b.prescriptions {
                guard let x = c.parID[p.exerciceID] else { continue }
                l.append(exercice(x, series: p.series, cible: p.cible, repos: b.prescriptions.count > 1 ? p.repos : (fiches[x.id]?.repos ?? p.repos), type: p.type, groupe: b.prescriptions.count > 1 ? g : nil, note: p.note,
                                  methode: fiches[x.id]?.progression ?? methode, decharge: decharge, historique: historique, chargeur: chargeur(x), maintenant: debut))
            }
        }
        return Seance(titre: j.nom, debut: debut, lieuID: lieuID, programme: ref, exercices: l)
    }

    public static func exercice(_ x: Exercice, series: Int = 3, cible: Cible? = nil, repos: Int = 90, type: TypeSerie = .normale, groupe: Int? = nil, note: String = "",
                                methode: MethodeProgression = .double, decharge: Bool = false, historique: [Seance], chargeur: Chargeur, maintenant: Date = Date()) -> ExerciceSeance {
        let cible = cible ?? cibleParDefaut(x)
        let p = Progression.proposer(exercice: x, cible: cible, historique: historique, chargeur: chargeur, methode: methode, decharge: decharge, maintenant: maintenant)
        let s = Serie(type: type, charge: p.charge, reps: p.reps, duree: p.duree, distance: p.distance)
        let l = (0..<max(1, series)).map { _ in var n = s; n.id = UUID(); return n }
        return ExerciceSeance(exerciceID: x.id, series: l, repos: repos, groupe: groupe, note: note, cible: cible, conseil: p.raison)
    }

    public static func cibleParDefaut(_ x: Exercice) -> Cible {
        switch x.mesure {
        case .duree: Cible(duree: 30)
        case .distance: Cible(distance: 30)
        default: x.schema.principal ? Cible(repsMin: 8, repsMax: 12) : Cible(repsMin: 10, repsMax: 15)
        }
    }

    /// Séance terminée : ne garde que ce qui a été fait.
    public static func conclure(_ s: Seance, fin: Date) -> Seance {
        var n = s
        n.fin = max(fin, s.debut)
        n.exercices = s.exercices.compactMap { e in
            var e = e
            e.series.removeAll { !$0.faite }
            return e.series.isEmpty && e.douleur != true ? nil : e
        }
        return n
    }
}
