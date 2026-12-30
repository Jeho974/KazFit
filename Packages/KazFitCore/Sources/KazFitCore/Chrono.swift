import Foundation

/// Chronomètre calculé uniquement à partir de dates : juste après un verrouillage, un passage en arrière-plan ou une fermeture forcée.
public struct Chrono: Codable, Hashable, Sendable {
    public var debut: Date
    /// Durée totale des pauses terminées.
    public var cumulPause: Double
    public var pauseDepuis: Date?
    public init(debut: Date) { self.debut = debut; cumulPause = 0 }

    public var enPause: Bool { pauseDepuis != nil }
    public func ecoule(_ t: Date) -> Double { max(0, (pauseDepuis ?? t).timeIntervalSince(debut) - cumulPause) }
    public mutating func pause(_ t: Date) { if pauseDepuis == nil { pauseDepuis = t } }
    public mutating func reprendre(_ t: Date) {
        guard let p = pauseDepuis else { return }
        cumulPause += max(0, t.timeIntervalSince(p))
        pauseDepuis = nil
    }
    /// Avance (positif) ou recule le temps écoulé.
    public mutating func avancer(_ s: Double) { debut.addTimeInterval(-s) }
    /// Date à laquelle `duree` secondes seront écoulées, si rien ne change.
    public func echeance(_ duree: Double) -> Date? { enPause ? nil : debut.addingTimeInterval(cumulPause + duree) }
    /// L'horloge de l'iPhone a été déplacée de `s` secondes : on décale tout pour garder la même durée écoulée.
    public mutating func decaler(_ s: Double) {
        debut.addTimeInterval(s)
        pauseDepuis?.addTimeInterval(s)
    }
}

/// Repère liant l'heure affichée à une horloge qui ne peut pas être modifiée (temps depuis le démarrage, veille comprise).
/// Un changement de fuseau ou d'heure d'été ne déplace pas les dates absolues ; un réglage manuel de l'heure, si.
public struct Ancre: Codable, Hashable, Sendable {
    public var date: Date
    public var monotone: Double
    public init(date: Date, monotone: Double) { self.date = date; self.monotone = monotone }
    /// Décalage de l'horloge depuis la prise du repère, ou 0 s'il est négligeable ou si l'appareil a redémarré.
    public func derive(date d: Date, monotone m: Double) -> Double {
        guard m >= monotone else { return 0 }
        let e = d.timeIntervalSince(date) - (m - monotone)
        return abs(e) > 2 ? e : 0
    }
}

public struct Repos: Codable, Hashable, Sendable {
    public var debut: Date
    public var duree: Double
    public init(debut: Date, duree: Double) { self.debut = debut; self.duree = duree }
    public var fin: Date { debut.addingTimeInterval(duree) }
    public func reste(_ t: Date) -> Double { max(0, fin.timeIntervalSince(t)) }
    public func fini(_ t: Date) -> Bool { t >= fin }
    public func avancement(_ t: Date) -> Double { duree <= 0 ? 1 : min(1, max(0, t.timeIntervalSince(debut) / duree)) }
    /// Ajoute ou retire du temps sans jamais finir dans le passé.
    public mutating func ajuster(_ s: Double, _ t: Date) { duree = max(t.timeIntervalSince(debut), duree + s) }
}

public enum GenreSegment: String, Codable, Sendable, CaseIterable {
    case preparation, effort, recuperation, repos, echauffement, retour
    public var nom: String {
        switch self {
        case .preparation: "Préparation"
        case .effort: "Effort"
        case .recuperation: "Récupération"
        case .repos: "Repos"
        case .echauffement: "Échauffement"
        case .retour: "Retour au calme"
        }
    }
    public var calme: Bool { self != .effort }
}

public struct Segment: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var genre: GenreSegment
    /// Secondes. `nil` : jusqu'à la distance donnée, ou jusqu'à validation manuelle.
    public var duree: Double?
    /// Mètres, pour les sorties guidées.
    public var distance: Double?
    public var libelle: String
    public var consigne: String
    public var tour: Int?
    public init(_ genre: GenreSegment, duree: Double? = nil, distance: Double? = nil, libelle: String? = nil, consigne: String = "", tour: Int? = nil) {
        id = UUID(); self.genre = genre; self.duree = duree; self.distance = distance; self.libelle = libelle ?? genre.nom; self.consigne = consigne; self.tour = tour
    }
    public var texteBut: String {
        if let d = duree { return Texte.dureeLongue(d) }
        if let d = distance { return d >= 1000 ? Texte.nombre(d / 1000) + " km" : Texte.nombre(d, 0) + " m" }
        return "Libre"
    }
}

public enum GenreMinuteur: String, Codable, CaseIterable, Sendable {
    case tabata, emom, amrap, forTime, intervalles, boxe
    public var nom: String {
        switch self {
        case .tabata: "Tabata"
        case .emom: "EMOM"
        case .amrap: "AMRAP"
        case .forTime: "For Time"
        case .intervalles: "Intervalles"
        case .boxe: "Rounds de boxe"
        }
    }
    public var aide: String {
        switch self {
        case .tabata: "20 secondes à fond, 10 secondes de repos, 8 fois."
        case .emom: "Un travail à faire au début de chaque minute, le reste en repos."
        case .amrap: "Autant de tours que possible dans le temps donné."
        case .forTime: "Un travail à terminer le plus vite possible, avec une limite."
        case .intervalles: "Vos propres durées d’effort et de repos."
        case .boxe: "Rounds de 3 minutes, 1 minute de repos."
        }
    }
    public var icone: String {
        switch self {
        case .tabata: "bolt.fill"
        case .emom: "clock.arrow.circlepath"
        case .amrap: "repeat"
        case .forTime: "flag.checkered"
        case .intervalles: "slider.horizontal.3"
        case .boxe: "figure.boxing"
        }
    }
}

public struct PlanIntervalles: Codable, Hashable, Sendable {
    public var nom: String
    public var genre: GenreMinuteur?
    public var segments: [Segment]
    public init(nom: String, genre: GenreMinuteur? = nil, segments: [Segment]) { self.nom = nom; self.genre = genre; self.segments = segments }
    /// Durée connue. Les segments en distance ne sont pas comptés.
    public var duree: Double { segments.reduce(0) { $0 + ($1.duree ?? 0) } }

    public struct Reglage: Codable, Hashable, Sendable {
        public var effort: Double, repos: Double, tours: Int, series: Int, reposSeries: Double, preparation: Double
        public init(effort: Double, repos: Double, tours: Int, series: Int = 1, reposSeries: Double = 60, preparation: Double = 10) {
            self.effort = effort; self.repos = repos; self.tours = tours; self.series = series; self.reposSeries = reposSeries; self.preparation = preparation
        }
        public static func defaut(_ g: GenreMinuteur) -> Reglage {
            switch g {
            case .tabata: Reglage(effort: 20, repos: 10, tours: 8)
            case .emom: Reglage(effort: 60, repos: 0, tours: 10)
            case .amrap: Reglage(effort: 720, repos: 0, tours: 1)
            case .forTime: Reglage(effort: 1200, repos: 0, tours: 1)
            case .intervalles: Reglage(effort: 40, repos: 20, tours: 10)
            case .boxe: Reglage(effort: 180, repos: 60, tours: 6)
            }
        }
    }

    public static func minuteur(_ g: GenreMinuteur, _ r: Reglage) -> PlanIntervalles {
        var s: [Segment] = []
        if r.preparation > 0 { s.append(Segment(.preparation, duree: r.preparation, consigne: "Mettez-vous en place")) }
        for serie in 0..<max(1, r.series) {
            for t in 0..<max(1, r.tours) {
                let nom: String = switch g {
                case .emom: "Minute \(t + 1)"
                case .amrap: "AMRAP"
                case .forTime: "For Time"
                case .boxe: "Round \(t + 1)"
                default: "Effort"
                }
                s.append(Segment(.effort, duree: r.effort, libelle: nom, tour: t + 1))
                if r.repos > 0, t < r.tours - 1 { s.append(Segment(.repos, duree: r.repos, tour: t + 1)) }
            }
            if serie < r.series - 1 { s.append(Segment(.recuperation, duree: r.reposSeries, libelle: "Entre les séries")) }
        }
        return PlanIntervalles(nom: g.nom, genre: g, segments: s)
    }
}

/// Où en est un plan à un instant donné. Les segments en distance sont franchis par `depart`.
public struct EtatIntervalles: Equatable, Sendable {
    public var index: Int
    /// Temps passé dans le segment.
    public var ecoule: Double
    public var reste: Double?
    public var fini: Bool

    /// Plan entièrement minuté : l'état ne dépend que du temps écoulé.
    public static func calculer(_ plan: PlanIntervalles, ecoule t: Double) -> EtatIntervalles {
        var d = 0.0
        for (i, s) in plan.segments.enumerated() {
            guard let l = s.duree else { return EtatIntervalles(index: i, ecoule: max(0, t - d), reste: nil, fini: false) }
            if t < d + l { return EtatIntervalles(index: i, ecoule: t - d, reste: d + l - t, fini: false) }
            d += l
        }
        return EtatIntervalles(index: max(0, plan.segments.count - 1), ecoule: 0, reste: 0, fini: true)
    }
    /// Instants (secondes depuis le départ) des changements de segment à partir de `t`.
    public static func changements(_ plan: PlanIntervalles, apres t: Double) -> [(temps: Double, index: Int?)] {
        var d = 0.0, r: [(Double, Int?)] = []
        for (i, s) in plan.segments.enumerated() {
            guard let l = s.duree else { return r }
            d += l
            if d > t { r.append((d, i + 1 < plan.segments.count ? i + 1 : nil)) }
        }
        return r
    }
}
