import Foundation

public enum MethodeProgression: String, Codable, CaseIterable, Sendable {
    case double, lineaire, rpe, aucune
    public var nom: String {
        switch self {
        case .double: "Double progression"
        case .lineaire: "Linéaire"
        case .rpe: "Selon l’effort (RPE)"
        case .aucune: "Aucune proposition"
        }
    }
    public var aide: String {
        switch self {
        case .double: "Vous montez d’abord en répétitions, puis en charge quand le haut de la fourchette est atteint partout."
        case .lineaire: "La charge monte d’un palier dès que toutes les séries sont réussies."
        case .rpe: "La charge suit l’effort ressenti par rapport à l’effort visé."
        case .aucune: "KazFit reprend simplement vos dernières valeurs."
        }
    }
}

public struct Proposition: Codable, Hashable, Sendable {
    public var charge: Double?
    public var reps: Int?
    public var duree: Int?
    public var distance: Double?
    public var raison: String
    public init(charge: Double? = nil, reps: Int? = nil, duree: Int? = nil, distance: Double? = nil, raison: String) {
        self.charge = charge; self.reps = reps; self.duree = duree; self.distance = distance; self.raison = raison
    }
}

public enum Progression {
    /// Plafond d'augmentation d'une séance à l'autre.
    public static func plafond(_ e: Exercice) -> Double {
        switch e.schema {
        case .genou, .hanche: 0.10
        case .isolationHaut, .isolationBas: 0.15
        default: 0.075
        }
    }

    /// Dernière exécution d'un exercice comportant au moins une série de travail.
    public static func derniere(_ id: String, _ seances: [Seance], avant: Date = .distantFuture) -> (seance: Seance, exercice: ExerciceSeance)? {
        var mieux: (Seance, ExerciceSeance)?
        for s in seances where s.debut < avant && s.debut > (mieux?.0.debut ?? .distantPast) {
            if let e = s.exercices.last(where: { $0.exerciceID == id && $0.series.contains(where: \.deTravail) }) { mieux = (s, e) }
        }
        return mieux.map { ($0.0, $0.1) }
    }

    public static func proposer(exercice e: Exercice, cible: Cible, historique: [Seance], chargeur: Chargeur, methode: MethodeProgression = .double,
                                decharge: Bool = false, maintenant: Date = Date()) -> Proposition {
        let min = cible.repsMin ?? 8, max = cible.repsMax ?? Swift.max(min, 12)
        guard let d = derniere(e.id, historique, avant: maintenant) else {
            return Proposition(charge: nil, reps: e.mesure == .duree || e.mesure == .distance ? nil : min, duree: cible.duree, distance: cible.distance,
                               raison: "Première fois : choisissez une charge qui laisse 2 à 3 répétitions en réserve.")
        }
        let faites = d.exercice.series.filter(\.deTravail)
        let jours = maintenant.timeIntervalSince(d.seance.debut) / 86_400

        if e.mesure == .duree || e.mesure == .distance {
            let dernier = faites.map { Double($0.duree ?? 0) }.min() ?? 0, dist = faites.compactMap(\.distance).min()
            let c = faites.compactMap(\.charge).max()
            if e.mesure == .distance { return Proposition(charge: c, distance: cible.distance ?? dist, raison: "Même distance que la dernière fois, avec une exécution propre.") }
            let but = Double(cible.duree ?? 30)
            let prop = decharge ? but * 0.7 : (dernier >= but ? Swift.min(dernier + 5, but * 1.5) : but)
            return Proposition(charge: c, duree: Int(prop), raison: decharge ? "Semaine de décharge : tenue raccourcie." : (dernier >= but ? "Objectif tenu partout : 5 secondes de plus." : "Même objectif : toutes les séries n’étaient pas tenues."))
        }

        // Charge de travail de référence : la plus fréquente parmi les plus lourdes.
        let charge = faites.compactMap(\.charge).filter { $0 > 0 }.max()
        let aCharge = faites.filter { ($0.charge ?? 0) == (charge ?? 0) }
        let repsFaites = aCharge.compactMap(\.reps)
        let moins = repsFaites.min() ?? 0
        let effort = aCharge.compactMap(\.rpe).max()

        if e.mesure == .assistance, let c = charge {
            if decharge { return Proposition(charge: chargeur.suivante(c), reps: min, raison: "Semaine de décharge : un peu plus d’aide.") }
            return moins >= max ? Proposition(charge: chargeur.precedente(c), reps: min, raison: "Haut de la fourchette atteint : un cran d’assistance en moins.")
                : Proposition(charge: c, reps: Swift.min(max, moins + 1), raison: "Même assistance, une répétition de plus.")
        }
        guard let c = charge else {
            if decharge { return Proposition(reps: Swift.max(1, Int(Double(moins) * 0.7)), raison: "Semaine de décharge : moins de répétitions.") }
            return Proposition(reps: Swift.min(moins + 1, Swift.max(max, moins)), raison: moins >= max ? "Fourchette atteinte : ajoutez une charge ou passez à une variante plus difficile." : "Une répétition de plus que la dernière fois.")
        }
        if decharge { return Proposition(charge: chargeur.auPlus(c * 0.85), reps: min, raison: "Semaine de décharge : environ 15 % de moins pour récupérer.") }
        if jours > 21 {
            let baisse = jours > 60 ? 0.75 : 0.9
            return Proposition(charge: chargeur.auPlus(c * baisse), reps: min, raison: "Reprise après \(Int(jours)) jours : on repart plus léger.")
        }

        let suivante = chargeur.suivante(c)
        let permise = suivante <= c * (1 + plafond(e)) + 0.001 || suivante - c <= 2.5
        func monter(_ pourquoi: String) -> Proposition {
            guard suivante > c else { return Proposition(charge: c, reps: Swift.min(max + 2, moins + 1), raison: "Charge maximale disponible ici : ajoutez des répétitions.") }
            guard permise else {
                return moins >= max + 3 ? Proposition(charge: suivante, reps: min, raison: "Le palier suivant est grand, mais vous avez la marge nécessaire.")
                    : Proposition(charge: c, reps: moins + 1, raison: "Le palier suivant (\(Texte.kg(suivante))) est trop grand : encore quelques répétitions avant.")
            }
            return Proposition(charge: suivante, reps: min, raison: pourquoi)
        }
        switch methode {
        case .aucune:
            return Proposition(charge: c, reps: repsFaites.first ?? min, raison: "Valeurs de la dernière séance.")
        case .double:
            if moins >= max, (effort ?? 8) < 10 { return monter("\(max) répétitions atteintes sur toutes les séries : un palier de plus.") }
            if moins < min { return echec(e, c, min, historique, chargeur, maintenant) }
            return Proposition(charge: c, reps: Swift.min(max, moins + 1), raison: "Même charge, visez une répétition de plus.")
        case .lineaire:
            if moins >= min { return monter("Séries réussies : un palier de plus.") }
            return echec(e, c, min, historique, chargeur, maintenant)
        case .rpe:
            let vise = cible.rpe ?? 8
            guard let r = effort else {
                return moins >= max ? monter("Haut de la fourchette atteint : un palier de plus.") : Proposition(charge: c, reps: Swift.max(min, moins), raison: "Notez votre RPE pour ajuster la charge automatiquement.")
            }
            if r <= vise - 1, moins >= min { return monter("RPE \(Texte.nombre(r, 1)) pour \(Texte.nombre(vise, 1)) visé : un palier de plus.") }
            if r >= vise + 1.5 || moins < min { return Proposition(charge: chargeur.precedente(c), reps: min, raison: "Effort au-dessus de l’objectif : un palier de moins.") }
            return Proposition(charge: c, reps: Swift.max(min, moins), raison: "Effort conforme à l’objectif : on garde la charge.")
        }
    }

    /// Deux échecs de suite à la même charge : on allège de 10 %.
    private static func echec(_ e: Exercice, _ c: Double, _ min: Int, _ h: [Seance], _ ch: Chargeur, _ m: Date) -> Proposition {
        if let d = derniere(e.id, h, avant: m), let d2 = derniere(e.id, h, avant: d.seance.debut) {
            let s = d2.exercice.series.filter { $0.deTravail && $0.charge == c }
            if !s.isEmpty, (s.compactMap(\.reps).min() ?? 0) < min {
                return Proposition(charge: ch.auPlus(c * 0.9), reps: min, raison: "Deux séances sous l’objectif : 10 % de moins pour repartir.")
            }
        }
        return Proposition(charge: c, reps: min, raison: "Objectif non atteint partout : on garde la même charge.")
    }

    /// Une décharge est proposée après 5 semaines chargées de suite, ou si l'effort grimpe alors que les séances s'enchaînent.
    public static func dechargeConseillee(_ seances: [Seance], maintenant: Date = Date(), calendrier: Calendar = .current) -> String? {
        let recentes = seances.filter { $0.genre == .musculation && $0.fin != nil }
        let semaines = (0..<6).map { k -> Int in
            let fin = maintenant.addingTimeInterval(Double(-k) * 7 * 86_400), debut = fin.addingTimeInterval(-7 * 86_400)
            return recentes.filter { $0.debut > debut && $0.debut <= fin }.count
        }
        if semaines.allSatisfy({ $0 >= 3 }) { return "Six semaines d’entraînement soutenu à la suite : une semaine plus légère aide à récupérer." }
        let r = recentes.filter { $0.debut > maintenant.addingTimeInterval(-14 * 86_400) }.sorted { $0.debut < $1.debut }.compactMap(\.ressenti)
        if r.count >= 4, r.suffix(4).allSatisfy({ $0 >= 9 }) { return "Vos quatre dernières séances étaient très dures : une semaine plus légère est conseillée." }
        return nil
    }
}
