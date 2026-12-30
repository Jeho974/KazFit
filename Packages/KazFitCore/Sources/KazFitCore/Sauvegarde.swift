import Foundation

public struct MesureCorps: Codable, Identifiable, Hashable, Sendable {
    public enum Genre: String, Codable, CaseIterable, Sendable {
        case poids, masseGrasse, taille, poitrine, hanches, bras, cuisse, mollet
        public var nom: String {
            switch self {
            case .poids: "Poids"
            case .masseGrasse: "Masse grasse"
            case .taille: "Tour de taille"
            case .poitrine: "Tour de poitrine"
            case .hanches: "Tour de hanches"
            case .bras: "Tour de bras"
            case .cuisse: "Tour de cuisse"
            case .mollet: "Tour de mollet"
            }
        }
        public var unite: String { self == .poids ? "kg" : (self == .masseGrasse ? "%" : "cm") }
        public var plage: ClosedRange<Double> { self == .poids ? 25...350 : (self == .masseGrasse ? 2...70 : 10...250) }
    }
    public var id: UUID
    public var genre: Genre
    public var valeur: Double
    public var date: Date
    public var modifieLe: Date
    public init(id: UUID = UUID(), genre: Genre, valeur: Double, date: Date = Date(), modifieLe: Date = Date()) {
        self.id = id; self.genre = genre; self.valeur = valeur; self.date = date; self.modifieLe = modifieLe
    }
}

/// Réglages personnels d'un exercice.
public struct FicheExercice: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var favori: Bool
    public var note: String
    public var repos: Int?
    public var progression: MethodeProgression?
    public var modifieLe: Date
    public init(id: String, favori: Bool = false, note: String = "", repos: Int? = nil, progression: MethodeProgression? = nil, modifieLe: Date = Date()) {
        self.id = id; self.favori = favori; self.note = note; self.repos = repos; self.progression = progression; self.modifieLe = modifieLe
    }
}

public struct ExercicePerso: Codable, Identifiable, Hashable, Sendable {
    public var exercice: Exercice
    public var photo: Data?
    public var modifieLe: Date
    public var id: String { exercice.id }
    public init(exercice: Exercice, photo: Data? = nil, modifieLe: Date = Date()) { self.exercice = exercice; self.photo = photo; self.modifieLe = modifieLe }
}

public struct EquipementPerso: Codable, Identifiable, Hashable, Sendable {
    public var equipement: Equipement
    public var modifieLe: Date
    public var id: String { equipement.id }
    public init(equipement: Equipement, modifieLe: Date = Date()) { self.equipement = equipement; self.modifieLe = modifieLe }
}

public struct PhotoSuivi: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var date: Date
    public var image: Data
    public var modifieLe: Date
    public init(id: UUID = UUID(), date: Date = Date(), image: Data, modifieLe: Date = Date()) { self.id = id; self.date = date; self.image = image; self.modifieLe = modifieLe }
}

public struct TraceSauvee: Codable, Identifiable, Hashable, Sendable {
    /// Identifiant de la séance.
    public var id: UUID
    public var points: [PointGPS]
    public init(id: UUID, points: [PointGPS]) { self.id = id; self.points = points }
}

public struct Reglages: Codable, Hashable, Sendable {
    public enum Theme: String, Codable, CaseIterable, Sendable {
        case systeme, clair, sombre
        public var nom: String { self == .systeme ? "Automatique" : (self == .clair ? "Clair" : "Sombre") }
    }
    public var objectif = Objectif.forme
    public var niveau = Niveau.debutant
    public var jours = 3
    public var minutes = 45
    public var joursSemaine: Set<Int> = [2, 4, 6]
    public var heure = 18
    public var zones: Set<Zone> = []
    public var lieuActif: UUID?
    public var programmeActif: UUID?
    public var accueilFait = false
    public var theme = Theme.systeme
    public var reposDefaut = 90
    public var ecranAllume = true
    public var sons = true
    public var voix = true
    public var vibrations = true
    public var rappels = false
    public var rappelMinutes = 30
    public var rappelSauvegarde = true
    public var jourSauvegarde = 1
    public var derniereSauvegarde: Date?
    public var liveActivity = true
    public var sante = false
    public var meteo = false
    public var pauseAuto = true
    public var tourAuto = 1000.0
    public var masquage = 200.0
    public var annonceKm = true
    public var zonesFC = ZonesFC()
    public var suiviCorps = false
    public var verrouPhotos = true
    public var poidsDefaut = 70.0
    public var progression = MethodeProgression.double
    public var methodeEffort = MethodeEffort.rpe
    public enum MethodeEffort: String, Codable, CaseIterable, Sendable {
        case rpe, rir, aucune
        public var nom: String { self == .rpe ? "RPE" : (self == .rir ? "RIR" : "Aucun") }
    }
    public init() {}

    /// Décodage tolérant : une clé absente ou inconnue garde la valeur par défaut, pour relire d'anciennes sauvegardes.
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func l<T: Decodable>(_ k: CodingKeys, _ v: inout T) { if let x = try? c.decodeIfPresent(T.self, forKey: k) { v = x } }
        l(.objectif, &objectif); l(.niveau, &niveau); l(.jours, &jours); l(.minutes, &minutes); l(.joursSemaine, &joursSemaine); l(.heure, &heure)
        l(.zones, &zones); l(.accueilFait, &accueilFait); l(.theme, &theme); l(.reposDefaut, &reposDefaut); l(.ecranAllume, &ecranAllume)
        lieuActif = try? c.decodeIfPresent(UUID.self, forKey: .lieuActif)
        programmeActif = try? c.decodeIfPresent(UUID.self, forKey: .programmeActif)
        derniereSauvegarde = try? c.decodeIfPresent(Date.self, forKey: .derniereSauvegarde)
        l(.sons, &sons); l(.voix, &voix); l(.vibrations, &vibrations); l(.rappels, &rappels); l(.rappelMinutes, &rappelMinutes)
        l(.rappelSauvegarde, &rappelSauvegarde); l(.jourSauvegarde, &jourSauvegarde); l(.liveActivity, &liveActivity); l(.sante, &sante); l(.meteo, &meteo)
        l(.pauseAuto, &pauseAuto); l(.tourAuto, &tourAuto); l(.masquage, &masquage); l(.annonceKm, &annonceKm); l(.zonesFC, &zonesFC)
        l(.suiviCorps, &suiviCorps); l(.verrouPhotos, &verrouPhotos); l(.poidsDefaut, &poidsDefaut); l(.progression, &progression); l(.methodeEffort, &methodeEffort)
    }
}

public struct Contenu: Codable, Hashable, Sendable {
    public var seances: [Seance] = []
    public var traces: [TraceSauvee] = []
    public var programmes: [Programme] = []
    public var planning: [SeancePrevue] = []
    public var lieux: [Lieu] = []
    public var fiches: [FicheExercice] = []
    public var exercicesPerso: [ExercicePerso] = []
    public var equipementsPerso: [EquipementPerso] = []
    public var mesures: [MesureCorps] = []
    public var photos: [PhotoSuivi] = []
    public var reglages: Reglages?
    public init() {}
}

public struct Sauvegarde: Codable, Sendable {
    public static let formatActuel = 2
    public var format: Int
    public var application: String
    public var date: Date
    public var contenu: Contenu
    public init(contenu: Contenu, date: Date = Date()) { format = Self.formatActuel; application = "KazFit"; self.date = date; self.contenu = contenu }

    public enum Erreur: Error, LocalizedError, Equatable {
        case illisible, autreFichier, tropRecente(Int)
        public var errorDescription: String? {
            switch self {
            case .illisible: "Ce fichier est abîmé ou incomplet. Rien n’a été modifié."
            case .autreFichier: "Ce fichier n’est pas une sauvegarde KazFit."
            case .tropRecente(let n): "Cette sauvegarde vient d’une version plus récente de KazFit (format \(n)). Mettez l’app à jour."
            }
        }
    }

    public static func encodeur() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .custom { d, c in var s = c.singleValueContainer(); try s.encode((d.timeIntervalSince1970 * 1000).rounded() / 1000) }
        e.outputFormatting = [.sortedKeys]
        return e
    }
    public static func decodeur() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }
    public func encoder() throws -> Data { try Self.encodeur().encode(self) }

    public static func lire(_ data: Data) throws -> Sauvegarde {
        guard let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw Erreur.illisible }
        guard j["application"] as? String == "KazFit", let f = j["format"] as? Int else { throw Erreur.autreFichier }
        guard f <= formatActuel else { throw Erreur.tropRecente(f) }
        var o = j
        if f < 2 { o = versFormat2(o) }
        do {
            var s = try decodeur().decode(Sauvegarde.self, from: f < formatActuel ? JSONSerialization.data(withJSONObject: o) : data)
            s.format = formatActuel
            return s
        } catch { throw Erreur.illisible }
    }

    /// Le format 1 ne connaissait ni les équipements personnels ni les photos.
    private static func versFormat2(_ o: [String: Any]) -> [String: Any] {
        var o = o
        var c = o["contenu"] as? [String: Any] ?? [:]
        for k in ["equipementsPerso", "photos", "traces"] where c[k] == nil { c[k] = [Any]() }
        o["contenu"] = c
        o["format"] = 2
        return o
    }

    // MARK: Fusion

    public struct Ligne: Identifiable, Hashable, Sendable {
        public var nom: String
        public var ajouts: Int
        public var misesAJour: Int
        public var identiques: Int
        /// Éléments présents seulement sur l'iPhone.
        public var locaux: Int
        public var id: String { nom }
    }

    private static func fusion<T: Identifiable & Hashable>(_ nom: String, _ local: [T], _ venu: [T], date: (T) -> Date, _ apercu: inout [Ligne]) -> [T] {
        var r = local
        var place = Dictionary(local.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
        var l = Ligne(nom: nom, ajouts: 0, misesAJour: 0, identiques: 0, locaux: 0)
        var vus = Set<T.ID>()
        for v in venu {
            vus.insert(v.id)
            if let i = place[v.id] {
                if date(v) > date(r[i]).addingTimeInterval(0.01) { r[i] = v; l.misesAJour += 1 } else { l.identiques += 1 }
            } else { place[v.id] = r.count; r.append(v); l.ajouts += 1 }
        }
        l.locaux = local.filter { !vus.contains($0.id) }.count
        if !venu.isEmpty || !local.isEmpty { apercu.append(l) }
        return r
    }

    /// Fusionne sans rien supprimer : la version modifiée le plus récemment l'emporte.
    public static func fusionner(_ a: Contenu, _ b: Contenu) -> (contenu: Contenu, apercu: [Ligne]) {
        var r = a, l: [Ligne] = []
        r.seances = fusion("Séances", a.seances, b.seances, date: \.modifieLe, &l)
        r.programmes = fusion("Programmes", a.programmes, b.programmes, date: \.modifieLe, &l)
        r.planning = fusion("Séances prévues", a.planning, b.planning, date: \.modifieLe, &l)
        r.lieux = fusion("Lieux", a.lieux, b.lieux, date: \.modifieLe, &l)
        r.fiches = fusion("Réglages d’exercices", a.fiches, b.fiches, date: \.modifieLe, &l)
        r.exercicesPerso = fusion("Exercices personnels", a.exercicesPerso, b.exercicesPerso, date: \.modifieLe, &l)
        r.equipementsPerso = fusion("Équipements personnels", a.equipementsPerso, b.equipementsPerso, date: \.modifieLe, &l)
        r.mesures = fusion("Mesures", a.mesures, b.mesures, date: \.modifieLe, &l)
        r.photos = fusion("Photos", a.photos, b.photos, date: \.modifieLe, &l)
        r.traces = fusion("Tracés GPS", a.traces, b.traces, date: { _ in .distantPast }, &l)
        if r.reglages == nil { r.reglages = b.reglages }
        return (r, l)
    }

    // MARK: CSV

    public static func csv(_ seances: [Seance], _ c: Catalogue, fuseau: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.timeZone = fuseau
        f.dateFormat = "yyyy-MM-dd HH:mm"
        func q(_ s: String) -> String { s.contains(where: { ";\"\n".contains($0) }) ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s }
        func n(_ v: Double?) -> String { v.map { Texte.nombre($0).replacingOccurrences(of: "\u{202F}", with: "") } ?? "" }
        var r = "Date;Séance;Genre;Durée (min);Exercice;Série;Type;Charge (kg);Répétitions;Durée (s);Distance (m);RPE;Note\n"
        for s in seances.sorted(by: { $0.debut < $1.debut }) {
            let tete = [f.string(from: s.debut), q(s.titre), s.genre.nom, n(s.duree / 60)]
            if s.exercices.isEmpty {
                r += (tete + ["", "", "", "", "", n(s.cardio?.dureeActive), n(s.cardio?.distance), n(s.ressenti.map(Double.init)), q(s.note)]).joined(separator: ";") + "\n"
            }
            for e in s.exercices {
                for (i, x) in e.series.enumerated() where x.faite {
                    let ligne: [String] = [q(c.nom(e.exerciceID)), "\(i + 1)", x.type.nom, n(x.charge), x.reps.map(String.init) ?? "", x.duree.map(String.init) ?? "", n(x.distance), n(x.rpe), q(e.note)]
                    r += (tete + ligne).joined(separator: ";") + "\n"
                }
            }
        }
        return "\u{FEFF}" + r
    }
}
