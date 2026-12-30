import Foundation

public struct Lieu: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var nom: String
    public var icone: String
    public var materiel: Set<String>
    public var inventaire: Inventaire
    public var modifieLe: Date
    public init(id: UUID = UUID(), nom: String, icone: String, materiel: Set<String>, inventaire: Inventaire, modifieLe: Date = Date()) {
        self.id = id; self.nom = nom; self.icone = icone; self.materiel = materiel; self.inventaire = inventaire; self.modifieLe = modifieLe
    }
}

public struct Prescription: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var exerciceID: String
    public var series: Int
    public var cible: Cible
    public var repos: Int
    public var type: TypeSerie
    public var note: String
    public init(id: UUID = UUID(), exerciceID: String, series: Int, cible: Cible, repos: Int, type: TypeSerie = .normale, note: String = "") {
        self.id = id; self.exerciceID = exerciceID; self.series = series; self.cible = cible; self.repos = repos; self.type = type; self.note = note
    }
}

/// Un exercice seul, ou plusieurs enchaînés (superset, triset, circuit).
public struct Bloc: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var prescriptions: [Prescription]
    public init(id: UUID = UUID(), _ p: [Prescription]) { self.id = id; prescriptions = p }
    public var nom: String {
        switch prescriptions.count {
        case ...1: "Exercice"
        case 2: "Superset"
        case 3: "Triset"
        default: "Circuit"
        }
    }
}

public struct JourProgramme: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var nom: String
    public var genre: GenreSeance
    public var blocs: [Bloc]
    /// Sortie guidée ou travail par intervalles.
    public var plan: PlanIntervalles?
    public var activite: Activite?
    /// Identifiant d'une routine de mobilité.
    public var routine: String?
    /// Minutes d'échauffement général prévues.
    public var echauffement: Int
    public init(id: UUID = UUID(), nom: String, genre: GenreSeance = .musculation, blocs: [Bloc] = [], plan: PlanIntervalles? = nil,
                activite: Activite? = nil, routine: String? = nil, echauffement: Int = 5) {
        self.id = id; self.nom = nom; self.genre = genre; self.blocs = blocs; self.plan = plan
        self.activite = activite; self.routine = routine; self.echauffement = echauffement
    }
    public var exercices: [String] { blocs.flatMap { $0.prescriptions.map(\.exerciceID) } }
}

public struct Semaine: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var decharge: Bool
    public var jours: [JourProgramme]
    public init(id: UUID = UUID(), decharge: Bool = false, jours: [JourProgramme]) { self.id = id; self.decharge = decharge; self.jours = jours }
}

public struct Programme: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    /// Identifiant du modèle fourni avec l'app, s'il y en a un.
    public var modele: String?
    public var nom: String
    public var resume: String
    public var objectif: Objectif
    public var niveau: Niveau
    public var progression: MethodeProgression
    public var semaines: [Semaine]
    public var modifieLe: Date
    public init(id: UUID = UUID(), modele: String? = nil, nom: String, resume: String, objectif: Objectif, niveau: Niveau,
                progression: MethodeProgression = .double, semaines: [Semaine], modifieLe: Date = Date()) {
        self.id = id; self.modele = modele; self.nom = nom; self.resume = resume; self.objectif = objectif; self.niveau = niveau
        self.progression = progression; self.semaines = semaines; self.modifieLe = modifieLe
    }
    public var joursParSemaine: Int { semaines.map(\.jours.count).max() ?? 0 }
    public var exercices: Set<String> { Set(semaines.flatMap { $0.jours.flatMap(\.exercices) }) }

    /// Copie indépendante, avec de nouveaux identifiants.
    public func copie(nom n: String? = nil) -> Programme {
        var p = self
        p.id = UUID()
        p.nom = n ?? nom
        p.modifieLe = Date()
        p.semaines = semaines.map(Self.copie)
        return p
    }
    public static func copie(_ s: Semaine) -> Semaine { Semaine(decharge: s.decharge, jours: s.jours.map(copie)) }
    public static func copie(_ j: JourProgramme) -> JourProgramme {
        var n = j
        n.id = UUID()
        n.blocs = j.blocs.map { b in Bloc(b.prescriptions.map { var p = $0; p.id = UUID(); return p }) }
        return n
    }
}

public enum Duree {
    /// Durée estimée d'une journée, en secondes.
    public static func estimer(_ j: JourProgramme, _ c: Catalogue) -> Double {
        if let p = j.plan {
            // Pour les portions en distance, une allure tranquille de 6:30 par kilomètre.
            return p.segments.reduce(0) { $0 + ($1.duree ?? ($1.distance ?? 0) * 0.39) } + (j.genre == .exterieur ? 0 : Double(j.echauffement) * 60)
        }
        if j.genre == .mobilite, j.blocs.isEmpty { return 900 }
        return Double(j.echauffement) * 60 + j.blocs.reduce(0) { $0 + estimer($1, c) }
    }
    public static let installation = 60.0
    public static func effort(_ p: Prescription, _ e: Exercice?) -> Double {
        let cotes = e?.unilateral == true ? 2.0 : 1
        if let d = p.cible.duree { return Double(d) * cotes + 5 }
        if let d = p.cible.distance { return d * 1.0 + 5 }
        let r = Double((p.cible.repsMin ?? 10) + (p.cible.repsMax ?? p.cible.repsMin ?? 10)) / 2
        return r * 3.5 * cotes + 5
    }
    public static func estimer(_ b: Bloc, _ c: Catalogue) -> Double {
        guard let premier = b.prescriptions.first else { return 0 }
        let tours = b.prescriptions.map(\.series).max() ?? 0
        let travail = b.prescriptions.reduce(0) { $0 + Double($1.series) * effort($1, c.parID[$1.exerciceID]) }
        let repos = Double(max(0, tours - 1)) * Double(b.prescriptions.last?.repos ?? premier.repos)
        return installation * Double(b.prescriptions.count) + travail + repos
    }
}

public enum StatutPrevu: String, Codable, Sendable { case prevue, faite, sautee }

public struct SeancePrevue: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var date: Date
    public var titre: String
    public var ref: RefProgramme
    public var statut: StatutPrevu
    public var seanceID: UUID?
    public var modifieLe: Date
    public init(id: UUID = UUID(), date: Date, titre: String, ref: RefProgramme, statut: StatutPrevu = .prevue, seanceID: UUID? = nil, modifieLe: Date = Date()) {
        self.id = id; self.date = date; self.titre = titre; self.ref = ref; self.statut = statut; self.seanceID = seanceID; self.modifieLe = modifieLe
    }
}

public enum Calendrier {
    /// Répartit un programme sur les jours choisis (1 = dimanche … 7 = samedi, comme `Calendar`).
    public static func planifier(_ p: Programme, debut: Date, jours: Set<Int>, heure: Int = 18, calendrier: Calendar) -> [SeancePrevue] {
        let actifs = jours.isEmpty ? Set(repartition(p.joursParSemaine)) : jours
        var r: [SeancePrevue] = []
        var jour = calendrier.startOfDay(for: debut)
        for (si, s) in p.semaines.enumerated() {
            var ji = 0
            var garde = 0
            while ji < s.jours.count, garde < 60 {
                garde += 1
                if actifs.contains(calendrier.component(.weekday, from: jour)) {
                    let d = calendrier.date(bySettingHour: heure, minute: 0, second: 0, of: jour) ?? jour
                    r.append(SeancePrevue(date: d, titre: s.jours[ji].nom, ref: RefProgramme(programmeID: p.id, semaine: si, jour: ji)))
                    ji += 1
                }
                jour = calendrier.date(byAdding: .day, value: 1, to: jour) ?? jour.addingTimeInterval(86_400)
            }
        }
        return r
    }
    /// Jours conseillés, avec du repos entre les séances.
    public static func repartition(_ n: Int) -> [Int] {
        switch n {
        case ...1: [4]
        case 2: [3, 6]
        case 3: [2, 4, 6]
        case 4: [2, 3, 5, 6]
        case 5: [2, 3, 4, 6, 7]
        case 6: [2, 3, 4, 5, 6, 7]
        default: [1, 2, 3, 4, 5, 6, 7]
        }
    }
    /// Séances manquées : prévues avant aujourd'hui et jamais faites.
    public static func manquees(_ l: [SeancePrevue], maintenant: Date, calendrier: Calendar) -> [SeancePrevue] {
        let auj = calendrier.startOfDay(for: maintenant)
        return l.filter { $0.statut == .prevue && $0.date < auj }.sorted { $0.date < $1.date }
    }
    /// Décale toutes les séances restantes d'un même programme pour reprendre là où l'on s'est arrêté.
    public static func reprendre(_ l: [SeancePrevue], programme: UUID, maintenant: Date, calendrier: Calendar) -> [SeancePrevue] {
        let restantes = l.filter { $0.ref.programmeID == programme && $0.statut == .prevue }.sorted { $0.date < $1.date }
        guard let p = restantes.first else { return l }
        let auj = calendrier.startOfDay(for: maintenant)
        let jours = calendrier.dateComponents([.day], from: calendrier.startOfDay(for: p.date), to: auj).day ?? 0
        guard jours > 0 else { return l }
        let ids = Set(restantes.map(\.id))
        return l.map { s in
            guard ids.contains(s.id) else { return s }
            var n = s
            n.date = calendrier.date(byAdding: .day, value: jours, to: s.date) ?? s.date
            n.modifieLe = maintenant
            return n
        }
    }
}

public struct Routine: Codable, Identifiable, Hashable, Sendable {
    public enum Genre: String, Codable, CaseIterable, Sendable {
        case echauffement, etirement, yoga, pilates, ciblee, retour, respiration
        public var nom: String {
            switch self {
            case .echauffement: "Échauffement"
            case .etirement: "Étirements"
            case .yoga: "Yoga"
            case .pilates: "Pilates"
            case .ciblee: "Routines ciblées"
            case .retour: "Retour au calme"
            case .respiration: "Respiration"
            }
        }
        public var icone: String {
            switch self {
            case .echauffement: "flame.fill"
            case .etirement: "figure.flexibility"
            case .yoga: "figure.yoga"
            case .pilates: "figure.pilates"
            case .ciblee: "figure.cooldown"
            case .retour: "leaf.fill"
            case .respiration: "wind"
            }
        }
    }
    public struct Etape: Codable, Hashable, Sendable {
        public var exerciceID: String
        public var duree: Int
        public var deuxCotes: Bool
    }
    public var id: String
    public var nom: String
    public var genre: Genre
    public var resume: String
    public var etapes: [Etape]
    public var groupes: [GroupeMusculaire]

    public var duree: Double { plan({ $0 }).duree }

    /// Enchaînement minuté, avec 5 secondes pour changer de position.
    public func plan(_ nom: (String) -> String) -> PlanIntervalles {
        var s: [Segment] = []
        for (i, e) in etapes.enumerated() {
            s.append(Segment(.preparation, duree: i == 0 ? 8 : 5, libelle: "En place", consigne: nom(e.exerciceID)))
            if e.deuxCotes {
                s.append(Segment(.effort, duree: Double(e.duree), libelle: nom(e.exerciceID), consigne: "Côté droit", tour: i + 1))
                s.append(Segment(.preparation, duree: 4, libelle: "Changez de côté", consigne: nom(e.exerciceID)))
                s.append(Segment(.effort, duree: Double(e.duree), libelle: nom(e.exerciceID), consigne: "Côté gauche", tour: i + 1))
            } else { s.append(Segment(.effort, duree: Double(e.duree), libelle: nom(e.exerciceID), tour: i + 1)) }
        }
        return PlanIntervalles(nom: self.nom, segments: s)
    }

    /// Échauffement le plus adapté aux muscles d'une séance.
    public static func echauffement(pour groupes: [GroupeMusculaire], parmi l: [Routine]) -> Routine? {
        let e = l.filter { $0.genre == .echauffement }
        guard !groupes.isEmpty else { return e.first }
        let haut: Set<GroupeMusculaire> = [.pectoraux, .dos, .epaules, .bras, .cou]
        let nHaut = groupes.filter(haut.contains).count, nBas = groupes.filter { [.cuisses, .fessiers, .mollets].contains($0) }.count
        let id = nHaut > nBas * 2 ? "ech_haut" : (nBas > nHaut * 2 ? "ech_bas" : "ech_general")
        return e.first { $0.id == id } ?? e.first
    }
}

/// Programmes et routines fournis avec l'app.
public enum Fournis {
    static func lire<T: Decodable>(_ nom: String) -> [T] {
        guard let u = Bundle.module.url(forResource: nom, withExtension: "json"), let d = try? Data(contentsOf: u) else { return [] }
        return (try? JSONDecoder().decode([T].self, from: d)) ?? []
    }
    public static func programmes() -> [Programme] { lire("programmes") }
    public static func routines() -> [Routine] { lire("routines") }
}
