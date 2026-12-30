import Foundation

public enum GenreSeance: String, Codable, CaseIterable, Sendable {
    case musculation, machine, exterieur, intervalles, mobilite
    public var nom: String {
        switch self {
        case .musculation: "Musculation"
        case .machine: "Cardio"
        case .exterieur: "Extérieur"
        case .intervalles: "Intervalles"
        case .mobilite: "Mobilité"
        }
    }
    public var icone: String {
        switch self {
        case .musculation: "dumbbell.fill"
        case .machine: "figure.indoor.cycle"
        case .exterieur: "figure.run"
        case .intervalles: "stopwatch.fill"
        case .mobilite: "figure.cooldown"
        }
    }
}

public enum TypeSerie: String, Codable, CaseIterable, Sendable {
    case echauffement, normale, degressive, echec, restPause, myoReps, tempo, isometrique, amrap
    public var nom: String {
        switch self {
        case .echauffement: "Échauffement"
        case .normale: "Normale"
        case .degressive: "Dégressive"
        case .echec: "Échec"
        case .restPause: "Rest-pause"
        case .myoReps: "Myo-reps"
        case .tempo: "Tempo"
        case .isometrique: "Isométrique"
        case .amrap: "AMRAP"
        }
    }
    public var aide: String {
        switch self {
        case .echauffement: "Prépare le mouvement, non comptée dans le volume."
        case .normale: "Série de travail classique."
        case .degressive: "Allégez et continuez sans repos."
        case .echec: "Jusqu’à ne plus pouvoir faire une répétition propre."
        case .restPause: "Pauses de 10 à 20 s dans la même série."
        case .myoReps: "Une série longue, puis de mini-séries de 3 à 5 répétitions."
        case .tempo: "Vitesse de chaque phase imposée."
        case .isometrique: "Position tenue, sans mouvement."
        case .amrap: "Autant de répétitions propres que possible."
        }
    }
    /// Lettre affichée à la place du numéro de série.
    public var sigle: String? {
        switch self {
        case .echauffement: "É"
        case .normale: nil
        case .degressive: "D"
        case .echec: "X"
        case .restPause: "RP"
        case .myoReps: "M"
        case .tempo: "T"
        case .isometrique: "I"
        case .amrap: "A"
        }
    }
}

public struct Serie: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var type: TypeSerie
    public var charge: Double?
    public var reps: Int?
    public var duree: Int?
    public var distance: Double?
    public var rpe: Double?
    public var valideeA: Date?
    public init(id: UUID = UUID(), type: TypeSerie = .normale, charge: Double? = nil, reps: Int? = nil, duree: Int? = nil,
                distance: Double? = nil, rpe: Double? = nil, valideeA: Date? = nil) {
        self.id = id; self.type = type; self.charge = charge; self.reps = reps; self.duree = duree
        self.distance = distance; self.rpe = rpe; self.valideeA = valideeA
    }
    public var faite: Bool { valideeA != nil }
    public var deTravail: Bool { faite && type != .echauffement }

    public func resume(_ mesure: Mesure) -> String {
        switch mesure {
        case .charge:
            if let c = charge, c > 0 { return "\(Texte.nombre(c)) kg × \(reps ?? 0)" }
            return "\(reps ?? 0) reps"
        case .reps:
            if let c = charge, c > 0 { return "\(reps ?? 0) reps + \(Texte.nombre(c)) kg" }
            return "\(reps ?? 0) reps"
        case .assistance: return "\(reps ?? 0) reps, aide \(Texte.nombre(charge ?? 0)) kg"
        case .duree:
            let d = Texte.duree(Double(duree ?? 0))
            if let c = charge, c > 0 { return "\(d) à \(Texte.nombre(c)) kg" }
            return d
        case .distance:
            let d = "\(Texte.nombre(distance ?? 0, 0)) m"
            if let c = charge, c > 0 { return "\(d) à \(Texte.nombre(c)) kg" }
            return d
        }
    }
}

public struct Cible: Codable, Hashable, Sendable {
    public var repsMin: Int?
    public var repsMax: Int?
    public var duree: Int?
    public var distance: Double?
    public var rpe: Double?
    public init(repsMin: Int? = nil, repsMax: Int? = nil, duree: Int? = nil, distance: Double? = nil, rpe: Double? = nil) {
        self.repsMin = repsMin; self.repsMax = repsMax; self.duree = duree; self.distance = distance; self.rpe = rpe
    }
    public var texte: String {
        var t: String
        if let d = duree { t = Texte.dureeLongue(Double(d)) }
        else if let d = distance { t = "\(Texte.nombre(d, 0)) m" }
        else if let a = repsMin, let b = repsMax { t = a == b ? "\(a) reps" : "\(a) à \(b) reps" }
        else { t = "libre" }
        if let r = rpe { t += ", RPE \(Texte.nombre(r, 1))" }
        return t
    }
}

public struct ExerciceSeance: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var exerciceID: String
    public var series: [Serie]
    public var repos: Int
    /// Les exercices partageant ce numéro s'enchaînent (superset, triset, circuit).
    public var groupe: Int?
    public var note: String
    public var cible: Cible?
    /// Phrase expliquant la charge proposée.
    public var conseil: String?
    /// Arrêté parce que l'exercice faisait mal.
    public var douleur: Bool?
    public init(id: UUID = UUID(), exerciceID: String, series: [Serie] = [], repos: Int = 90, groupe: Int? = nil, note: String = "",
                cible: Cible? = nil, conseil: String? = nil, douleur: Bool? = nil) {
        self.id = id; self.exerciceID = exerciceID; self.series = series; self.repos = repos; self.groupe = groupe
        self.note = note; self.cible = cible; self.conseil = conseil; self.douleur = douleur
    }
    public var termine: Bool { !series.isEmpty && series.allSatisfy(\.faite) }
}

public enum Activite: String, Codable, CaseIterable, Sendable {
    case course, marche, randonnee, trail, velo
    public var nom: String {
        switch self {
        case .course: "Course"
        case .marche: "Marche"
        case .randonnee: "Randonnée"
        case .trail: "Trail"
        case .velo: "Vélo"
        }
    }
    public var icone: String {
        switch self {
        case .course: "figure.run"
        case .marche: "figure.walk"
        case .randonnee: "figure.hiking"
        case .trail: "figure.run"
        case .velo: "figure.outdoor.cycle"
        }
    }
    /// Au-delà, le point GPS est jugé aberrant (m/s).
    public var vitesseMax: Double { self == .velo ? 25 : (self == .marche || self == .randonnee ? 5 : 9.5) }
    /// En dessous, l'activité est considérée à l'arrêt (m/s).
    public var vitesseArret: Double { self == .velo ? 0.9 : 0.45 }
}

public struct Tour: Codable, Hashable, Sendable {
    public var distance: Double
    public var duree: Double
    public var denivele: Double
    public var manuel: Bool
    public init(distance: Double, duree: Double, denivele: Double = 0, manuel: Bool = false) {
        self.distance = distance; self.duree = duree; self.denivele = denivele; self.manuel = manuel
    }
    public var allure: Double? { distance > 1 ? duree / distance * 1000 : nil }
}

public struct ResumeCardio: Codable, Hashable, Sendable {
    public var activite: Activite?
    public var machineID: String?
    /// Mètres.
    public var distance: Double?
    /// Secondes en mouvement.
    public var dureeActive: Double
    public var denivelePlus: Double?
    public var deniveleMoins: Double?
    public var fcMoyenne: Int?
    public var fcMax: Int?
    public var cadence: Double?
    public var watts: Double?
    public var vitesse: Double?
    public var inclinaison: Double?
    public var resistance: Double?
    public var etages: Int?
    /// Tours complets d'un AMRAP ou d'un For Time.
    public var rounds: Int?
    public var tours: [Tour]
    /// Secondes sans signal GPS, non comptées dans la distance.
    public var signalPerdu: Double?
    public init(activite: Activite? = nil, machineID: String? = nil, distance: Double? = nil, dureeActive: Double = 0, tours: [Tour] = []) {
        self.activite = activite; self.machineID = machineID; self.distance = distance; self.dureeActive = dureeActive; self.tours = tours
    }
    public var allure: Double? { distance.flatMap { $0 > 10 && dureeActive > 0 ? dureeActive / $0 * 1000 : nil } }
}

public struct RefProgramme: Codable, Hashable, Sendable {
    public var programmeID: UUID
    public var semaine: Int
    public var jour: Int
    public init(programmeID: UUID, semaine: Int, jour: Int) { self.programmeID = programmeID; self.semaine = semaine; self.jour = jour }
}

public struct Seance: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var genre: GenreSeance
    public var titre: String
    public var debut: Date
    public var fin: Date?
    public var lieuID: UUID?
    public var programme: RefProgramme?
    public var exercices: [ExerciceSeance]
    public var note: String
    /// De 1 (très facile) à 10 (maximal).
    public var ressenti: Int?
    public var cardio: ResumeCardio?
    public var kcal: Double?
    public var modifieLe: Date
    public init(id: UUID = UUID(), genre: GenreSeance = .musculation, titre: String, debut: Date = Date(), fin: Date? = nil, lieuID: UUID? = nil,
                programme: RefProgramme? = nil, exercices: [ExerciceSeance] = [], note: String = "", ressenti: Int? = nil,
                cardio: ResumeCardio? = nil, kcal: Double? = nil, modifieLe: Date = Date()) {
        self.id = id; self.genre = genre; self.titre = titre; self.debut = debut; self.fin = fin; self.lieuID = lieuID
        self.programme = programme; self.exercices = exercices; self.note = note; self.ressenti = ressenti
        self.cardio = cardio; self.kcal = kcal; self.modifieLe = modifieLe
    }
    public var duree: Double {
        if let d = cardio?.dureeActive, d > 0 { return d }
        return (fin ?? debut).timeIntervalSince(debut)
    }
    public var seriesFaites: Int { exercices.reduce(0) { $0 + $1.series.filter(\.deTravail).count } }
}
