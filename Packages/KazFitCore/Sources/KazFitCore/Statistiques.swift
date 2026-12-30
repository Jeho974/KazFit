import Foundation

public enum Statistiques {
    /// Séries de travail par muscle. Un muscle secondaire compte pour une demi-série.
    public static func series(_ seances: [Seance], _ c: Catalogue) -> [Muscle: Double] {
        var r: [Muscle: Double] = [:]
        for s in seances {
            for e in s.exercices {
                guard let x = c.parID[e.exerciceID] else { continue }
                let n = Double(e.series.filter(\.deTravail).count)
                guard n > 0 else { continue }
                for m in x.muscles { r[m, default: 0] += n }
                for m in x.secondaires { r[m, default: 0] += n * 0.5 }
            }
        }
        return r
    }

    /// Récupération estimée de chaque muscle, de 0 à 1. La fatigue diminue de moitié toutes les 30 heures.
    public static func recuperation(_ seances: [Seance], _ c: Catalogue, maintenant: Date = Date()) -> [Muscle: Double] {
        var f: [Muscle: Double] = [:]
        for s in seances {
            let h = maintenant.timeIntervalSince(s.fin ?? s.debut) / 3600
            guard h >= 0, h < 168 else { continue }
            let reste = pow(0.5, h / 30), dur = 0.7 + Double(s.ressenti ?? 6) / 20
            for (m, n) in series([s], c) { f[m, default: 0] += n * reste * dur }
            if let a = s.cardio?.activite, a != .velo {
                let k = min(1.5, s.duree / 3600) * reste * dur * 6
                for m in [Muscle.quadriceps, .ischios, .mollets, .fessiers] { f[m, default: 0] += k }
            }
        }
        return Dictionary(uniqueKeysWithValues: Muscle.allCases.map { ($0, max(0, 1 - (f[$0] ?? 0) / 12)) })
    }

    /// Charge d'entraînement d'une séance : durée en minutes × ressenti (méthode de Foster).
    public static func charge(_ s: Seance) -> Double { s.duree / 60 * Double(s.ressenti ?? 5) }

    public struct SemaineStat: Identifiable, Hashable, Sendable {
        public var debut: Date
        public var seances: Int
        public var volume: Double
        public var duree: Double
        public var distance: Double
        public var charge: Double
        public var id: Date { debut }
    }
    public static func semaines(_ seances: [Seance], _ c: Catalogue, nombre: Int, maintenant: Date = Date(), calendrier: Calendar) -> [SemaineStat] {
        guard let cette = calendrier.dateInterval(of: .weekOfYear, for: maintenant)?.start else { return [] }
        var par: [Date: [Seance]] = [:]
        for s in seances { if let d = calendrier.dateInterval(of: .weekOfYear, for: s.debut)?.start { par[d, default: []].append(s) } }
        return (0..<nombre).reversed().compactMap { k in
            guard let d = calendrier.date(byAdding: .weekOfYear, value: -k, to: cette) else { return nil }
            let l = par[d] ?? []
            return SemaineStat(debut: d, seances: l.count, volume: l.reduce(0) { $0 + Force.volume($1, c) }, duree: l.reduce(0) { $0 + $1.duree },
                               distance: l.reduce(0) { $0 + ($1.cardio?.distance ?? 0) }, charge: l.reduce(0) { $0 + charge($1) })
        }
    }

    /// Semaines consécutives où l'objectif de séances est atteint. Les jours de repos sont normaux et la semaine en cours ne casse jamais la série.
    public static func serieHebdo(_ seances: [Seance], objectif: Int, maintenant: Date = Date(), calendrier: Calendar) -> Int {
        guard let cette = calendrier.dateInterval(of: .weekOfYear, for: maintenant)?.start else { return 0 }
        var par: [Date: Int] = [:]
        for s in seances { if let d = calendrier.dateInterval(of: .weekOfYear, for: s.debut)?.start { par[d, default: 0] += 1 } }
        let but = max(1, objectif)
        var n = (par[cette] ?? 0) >= but ? 1 : 0
        var k = 1
        while let d = calendrier.date(byAdding: .weekOfYear, value: -k, to: cette), (par[d] ?? 0) >= but { n += 1; k += 1 }
        return n
    }

    public struct PointExercice: Identifiable, Hashable, Sendable {
        public var date: Date
        public var charge: Double?
        public var unRM: Double?
        public var volume: Double
        public var reps: Int
        public var duree: Int
        public var id: Date { date }
    }
    public static func progression(_ id: String, _ seances: [Seance], _ c: Catalogue) -> [PointExercice] {
        seances.sorted { $0.debut < $1.debut }.compactMap { s in
            let l = s.exercices.filter { $0.exerciceID == id }.flatMap(\.series).filter(\.deTravail)
            guard !l.isEmpty else { return nil }
            return PointExercice(date: s.debut, charge: l.compactMap(\.charge).max(), unRM: l.compactMap { Force.unRM(charge: $0.charge ?? 0, reps: $0.reps ?? 0) }.max(),
                                 volume: l.reduce(0) { $0 + ($1.charge ?? 0) * Double($1.reps ?? 0) }, reps: l.compactMap(\.reps).max() ?? 0, duree: l.compactMap(\.duree).max() ?? 0)
        }
    }

    public static let distancesRecord: [(nom: String, metres: Double)] = [("1 km", 1000), ("5 km", 5000), ("10 km", 10_000), ("Semi-marathon", 21_097.5), ("Marathon", 42_195)]
}
