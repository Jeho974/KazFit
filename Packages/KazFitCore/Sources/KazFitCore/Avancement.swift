import Foundation

/// Position dans un plan mêlant durées, distances et étapes libres.
/// Pour les étapes minutées, seul le temps écoulé compte : le résultat est juste même après une fermeture forcée.
public struct Avancement: Codable, Hashable, Sendable {
    public private(set) var index = 0
    /// Temps écoulé et distance au début de l'étape.
    public private(set) var debutT = 0.0
    public private(set) var debutD = 0.0
    public init() {}

    public func fini(_ p: PlanIntervalles) -> Bool { index >= p.segments.count }
    public func segment(_ p: PlanIntervalles) -> Segment? { fini(p) ? nil : p.segments[index] }
    public func suivant(_ p: PlanIntervalles) -> Segment? { index + 1 < p.segments.count ? p.segments[index + 1] : nil }

    /// Franchit toutes les étapes terminées. Renvoie leur nombre.
    @discardableResult
    public mutating func avancer(_ p: PlanIntervalles, temps t: Double, distance d: Double = 0) -> Int {
        var n = 0
        while let s = segment(p) {
            if let l = s.duree {
                guard t - debutT >= l else { break }
                debutT += l
                debutD = d
            } else if let l = s.distance {
                guard d - debutD >= l else { break }
                debutD += l
                debutT = t
            } else { break }
            index += 1
            n += 1
        }
        return n
    }
    /// Étape suivante sans attendre.
    public mutating func passer(_ p: PlanIntervalles, temps t: Double, distance d: Double = 0) {
        guard !fini(p) else { return }
        index += 1; debutT = t; debutD = d
    }
    /// Recommence l'étape, ou revient à la précédente si elle vient de commencer.
    public mutating func revenir(temps t: Double, distance d: Double = 0) {
        if t - debutT < 3, index > 0 { index -= 1 }
        debutT = t; debutD = d
    }
    public func ecoule(temps t: Double) -> Double { max(0, t - debutT) }
    public func reste(_ p: PlanIntervalles, temps t: Double) -> Double? { segment(p)?.duree.map { max(0, $0 - (t - debutT)) } }
    public func resteDistance(_ p: PlanIntervalles, distance d: Double) -> Double? {
        guard let s = segment(p), s.duree == nil else { return nil }
        return s.distance.map { max(0, $0 - (d - debutD)) }
    }
    /// Temps écoulé auquel le plan finira, si toutes les étapes restantes sont minutées.
    public func finPrevue(_ p: PlanIntervalles) -> Double? {
        guard !fini(p) else { return nil }
        var t = debutT
        for s in p.segments[index...] { guard let l = s.duree else { return nil }; t += l }
        return t
    }
}

/// Séances guidées fournies, dehors ou sur machine.
public struct SeanceGuidee: Identifiable, Hashable, Sendable {
    public var id: String
    public var resume: String
    public var plan: PlanIntervalles
    public var niveau: Niveau

    private static func serie(_ n: Int, effort: Segment, recup: Segment) -> [Segment] {
        (1...n).flatMap { k -> [Segment] in
            var e = effort, r = recup
            e.id = UUID(); r.id = UUID(); e.tour = k; r.tour = k
            return k == n ? [e] : [e, r]
        }
    }
    private static func faire(_ id: String, _ nom: String, _ resume: String, _ niveau: Niveau, chaud: Double, _ l: [Segment], froid: Double, consigne: String = "Allure facile") -> SeanceGuidee {
        SeanceGuidee(id: id, resume: resume, plan: PlanIntervalles(nom: nom, segments: [Segment(.echauffement, duree: chaud, consigne: consigne)] + l + [Segment(.retour, duree: froid, consigne: "Relâchez, respirez")]), niveau: niveau)
    }

    public static let exterieur: [SeanceGuidee] = [
        faire("marche_course", "Marche et course", "Une minute de course, une minute et demie de marche, huit fois.", .debutant, chaud: 300,
              serie(8, effort: Segment(.effort, duree: 60, libelle: "Courez", consigne: "Vous devez pouvoir parler"), recup: Segment(.recuperation, duree: 90, libelle: "Marchez")), froid: 300, consigne: "Marche rapide"),
        faire("endurance", "Endurance fondamentale", "Quarante minutes à une allure où l’on peut parler.", .debutant, chaud: 300,
              [Segment(.effort, duree: 1800, libelle: "Endurance", consigne: "Aisance respiratoire, vous pouvez parler")], froid: 300),
        faire("fractionne_court", "Fractionné 30-30", "Trente secondes vite, trente secondes lentes, douze fois.", .intermediaire, chaud: 900,
              serie(12, effort: Segment(.effort, duree: 30, libelle: "Vite", consigne: "Rapide mais relâché"), recup: Segment(.recuperation, duree: 30, libelle: "Trottinez")), froid: 480),
        faire("fractionne_long", "Six fois 800 mètres", "Des répétitions en distance, deux minutes de récupération.", .confirme, chaud: 900,
              serie(6, effort: Segment(.effort, distance: 800, libelle: "800 mètres", consigne: "Allure de votre 5 kilomètres"), recup: Segment(.recuperation, duree: 120, libelle: "Trottinez")), froid: 600),
        faire("tempo", "Tempo", "Deux fois dix minutes à une allure soutenue mais régulière.", .intermediaire, chaud: 900,
              serie(2, effort: Segment(.effort, duree: 600, libelle: "Tempo", consigne: "Soutenu, quelques mots seulement"), recup: Segment(.recuperation, duree: 180, libelle: "Trottinez")), froid: 600),
        faire("cotes", "Côtes", "Huit montées de quarante-cinq secondes, descente en marchant.", .intermediaire, chaud: 900,
              serie(8, effort: Segment(.effort, duree: 45, libelle: "Montez", consigne: "Buste droit, petits pas"), recup: Segment(.recuperation, duree: 90, libelle: "Redescendez", consigne: "En marchant")), froid: 600),
    ]

    public static let tapis: [SeanceGuidee] = [
        faire("tapis_marche_pente", "Marche en côte", "La pente monte par paliers, la vitesse reste celle d’une marche.", .debutant, chaud: 300,
              [2, 4, 6, 8, 6, 4].enumerated().map { Segment(.effort, duree: 240, libelle: "Pente \($1) %", consigne: "Marchez sans vous tenir", tour: $0 + 1) }, froid: 300, consigne: "Marche, pente 1 %"),
        faire("tapis_pyramide", "Pyramide de vitesse", "Des efforts de une à trois minutes, puis de nouveau courts.", .intermediaire, chaud: 480,
              [60, 120, 180, 120, 60].enumerated().flatMap { [Segment(.effort, duree: $1, libelle: "Accélérez", consigne: "2 à 3 km/h de plus que l’échauffement", tour: $0 + 1), Segment(.recuperation, duree: 90, libelle: "Ralentissez", tour: $0 + 1)] }, froid: 300, consigne: "Allure facile, pente 1 %"),
        faire("tapis_30_30", "30-30 sur tapis", "Trente secondes vite, trente secondes lentes. Laissez au tapis le temps de changer de vitesse.", .intermediaire, chaud: 600,
              serie(10, effort: Segment(.effort, duree: 30, libelle: "Vite"), recup: Segment(.recuperation, duree: 30, libelle: "Lent")), froid: 300, consigne: "Allure facile, pente 1 %"),
    ]

    public static let machine: [SeanceGuidee] = [
        faire("machine_continu", "Effort continu", "Vingt minutes régulières, respiration maîtrisée.", .debutant, chaud: 300, [Segment(.effort, duree: 1200, libelle: "Régulier", consigne: "Vous pouvez parler")], froid: 180),
        faire("machine_intervalles", "Intervalles une minute", "Une minute forte, une minute facile, dix fois.", .intermediaire, chaud: 300,
              serie(10, effort: Segment(.effort, duree: 60, libelle: "Fort", consigne: "Augmentez la résistance ou la cadence"), recup: Segment(.recuperation, duree: 60, libelle: "Facile")), froid: 300),
        faire("machine_sprints", "Sprints courts", "Vingt secondes à fond, une minute quarante facile, huit fois.", .confirme, chaud: 480,
              serie(8, effort: Segment(.effort, duree: 20, libelle: "Sprint", consigne: "À fond, en gardant une bonne posture"), recup: Segment(.recuperation, duree: 100, libelle: "Très facile")), froid: 300),
    ]
}

public extension Trace {
    /// Meilleur temps par distance de référence, sur l'ensemble des sorties à pied.
    static func records(_ sorties: [(id: UUID, date: Date, points: [PointGPS])]) -> [(nom: String, metres: Double, temps: Double, date: Date, id: UUID)] {
        Statistiques.distancesRecord.compactMap { d in
            sorties.compactMap { s in meilleurTemps(s.points, sur: d.metres).map { (d.nom, d.metres, $0, s.date, s.id) } }.min { $0.2 < $1.2 }
        }
    }
}
