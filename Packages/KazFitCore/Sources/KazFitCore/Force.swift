import Foundation

public enum Force {
    public static let formule = "Moyenne des formules d’Epley et de Brzycki, de 1 à 12 répétitions"

    /// 1RM estimé. `nil` au-delà de 12 répétitions, où l'estimation n'est plus fiable.
    public static func unRM(charge: Double, reps: Int) -> Double? {
        guard charge > 0, (1...12).contains(reps) else { return nil }
        if reps == 1 { return charge }
        let r = Double(reps)
        return (charge * (1 + r / 30) + charge * 36 / (37 - r)) / 2
    }

    /// Charge à utiliser pour un nombre de répétitions, en gardant `reserve` répétitions en réserve.
    public static func charge(unRM: Double, reps: Int, reserve: Double = 0) -> Double {
        let r = min(12, max(1, Double(reps) + reserve))
        if r == 1 { return unRM }
        return unRM / (((1 + r / 30) + 36 / (37 - r)) / 2)
    }

    /// Kilos déplacés. Un haltère dans chaque main compte double ; une assistance ne compte pas.
    public static func volume(_ e: ExerciceSeance, exercice: Exercice?, parHaltere: Bool = false) -> Double {
        guard let x = exercice, x.mesure == .charge || x.mesure == .reps else { return 0 }
        let f = parHaltere && !x.unilateral ? 2.0 : 1
        return e.series.filter(\.deTravail).reduce(0) { $0 + ($1.charge ?? 0) * Double($1.reps ?? 0) * f }
    }

    public static func volume(_ s: Seance, _ c: Catalogue) -> Double {
        s.exercices.reduce(0) { t, e in
            let x = c.parID[e.exerciceID]
            return t + volume(e, exercice: x, parHaltere: x.map { estHaltere($0, c) } ?? false)
        }
    }

    public static func estHaltere(_ e: Exercice, _ c: Catalogue) -> Bool {
        e.materiel.joined().contains { [.haltere, .haltereReglable].contains(c.equipementParID[$0]?.charge) }
            && !e.materiel.joined().contains { c.equipementParID[$0]?.charge == .barre }
    }

    /// Montée en charge avant la première série de travail.
    public static func echauffement(charge: Double, reps: Int, chargeur: Chargeur) -> [Serie] {
        let vide: Double
        if case let .disques(v, _) = chargeur.mode { vide = v } else { vide = 0 }
        guard charge > max(vide, 10) else { return [] }
        let paliers: [(Double, Int)]
        switch charge {
        case ..<30: paliers = [(0.5, 10)]
        case ..<60: paliers = [(0.45, 10), (0.7, 5)]
        case ..<100: paliers = [(0.4, 8), (0.6, 5), (0.8, 3)]
        default: paliers = [(0.35, 8), (0.55, 5), (0.7, 3), (0.85, 2)]
        }
        var vues = Set<Double>()
        return paliers.compactMap { p, r in
            let c = chargeur.auPlus(max(vide, charge * p))
            guard c < charge * 0.93, c > 0, vues.insert(c).inserted else { return nil }
            return Serie(type: .echauffement, charge: c, reps: r)
        }
    }

    /// Consigne pour une charge lourde soulevée seul.
    public static func alerteSolo(charge: Double, unRM: Double?, exercice: Exercice) -> String? {
        guard let m = unRM, m > 0, charge / m >= 0.85, exercice.schema == .pousseeH || exercice.schema == .genou || exercice.schema == .pousseeV,
              exercice.materiel.joined().contains(where: { $0.hasPrefix("barre_") || $0 == "safety_bar" }) else { return nil }
        return "Charge lourde : réglez les sécurités du rack à la bonne hauteur, ou faites-vous assister. Sans sécurité, gardez au moins 2 répétitions en réserve."
    }
}

public enum GenreRecord: String, Codable, Sendable {
    case charge, unRM, volumeSerie, reps, duree, distance
    public var nom: String {
        switch self {
        case .charge: "Charge maximale"
        case .unRM: "1RM estimé"
        case .volumeSerie: "Volume sur une série"
        case .reps: "Répétitions"
        case .duree: "Durée"
        case .distance: "Distance"
        }
    }
}

public struct Record: Identifiable, Hashable, Sendable {
    public var exerciceID: String
    public var genre: GenreRecord
    public var valeur: Double
    public var ancien: Double?
    public var date: Date
    public var id: String { exerciceID + genre.rawValue }
    public var texte: String {
        switch genre {
        case .charge, .unRM: Texte.nombre(valeur, 1) + " kg"
        case .volumeSerie: Texte.nombre(valeur, 0) + " kg"
        case .reps: "\(Int(valeur)) reps"
        case .duree: Texte.duree(valeur)
        case .distance: Texte.nombre(valeur, 0) + " m"
        }
    }
}

public enum Records {
    static func valeurs(_ s: Serie, _ mesure: Mesure) -> [GenreRecord: Double] {
        guard s.deTravail else { return [:] }
        var r: [GenreRecord: Double] = [:]
        switch mesure {
        case .charge, .reps:
            if let c = s.charge, c > 0, let n = s.reps, n > 0 {
                r[.charge] = c
                r[.volumeSerie] = c * Double(n)
                if let m = Force.unRM(charge: c, reps: n) { r[.unRM] = m }
            } else if let n = s.reps, n > 0 { r[.reps] = Double(n) }
        case .assistance: break // moins d'aide vaut mieux : comparée à part
        case .duree: if let d = s.duree, d > 0 { r[.duree] = Double(d) }
        case .distance: if let d = s.distance, d > 0 { r[.distance] = d }
        }
        return r
    }

    /// Meilleures marques de chaque exercice.
    public static func tous(_ seances: [Seance], _ c: Catalogue) -> [String: [GenreRecord: Record]] {
        var t: [String: [GenreRecord: Record]] = [:]
        for s in seances.sorted(by: { $0.debut < $1.debut }) {
            for e in s.exercices {
                guard let x = c.parID[e.exerciceID] else { continue }
                for serie in e.series {
                    for (g, v) in valeurs(serie, x.mesure) where v > (t[x.id]?[g]?.valeur ?? 0) + 0.001 {
                        t[x.id, default: [:]][g] = Record(exerciceID: x.id, genre: g, valeur: v, ancien: t[x.id]?[g]?.valeur, date: s.debut)
                    }
                }
            }
        }
        return t
    }

    /// Meilleur 1RM estimé des quatre derniers mois.
    public static func unRM(_ id: String, _ seances: [Seance], maintenant: Date = Date()) -> Double? {
        let limite = maintenant.addingTimeInterval(-120 * 86_400)
        var m: Double?
        for s in seances where s.debut > limite {
            for e in s.exercices where e.exerciceID == id {
                for x in e.series where x.deTravail { if let v = Force.unRM(charge: x.charge ?? 0, reps: x.reps ?? 0), v > (m ?? 0) { m = v } }
            }
        }
        return m
    }

    /// Records battus pendant une séance. La première fois sert de référence et n'est pas un record.
    public static func battus(par s: Seance, avant: [Seance], _ c: Catalogue) -> [Record] {
        let reference = tous(avant.filter { $0.id != s.id && $0.debut < s.debut }, c)
        let elle = tous([s], c)
        return elle.flatMap { id, l in
            l.values.compactMap { r in
                guard let a = reference[id]?[r.genre], r.valeur > a.valeur + 0.001 else { return nil }
                var n = r
                n.ancien = a.valeur
                return n
            }
        }.sorted { ($0.exerciceID, $0.genre.rawValue) < ($1.exerciceID, $1.genre.rawValue) }
    }
}
