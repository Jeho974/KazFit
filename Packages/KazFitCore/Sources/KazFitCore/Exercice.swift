import Foundation

public struct Exercice: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var nom: String
    public var nomEN: String
    public var alias: [String]
    public var muscles: [Muscle]
    public var secondaires: [Muscle]
    /// Chaque sous-liste est un choix : il faut au moins un équipement de chacune.
    public var materiel: [[String]]
    public var schema: Schema
    public var niveau: Niveau
    public var unilateral: Bool
    public var mesure: Mesure
    public var etapes: [String]
    public var respiration: String
    public var erreurs: [String]
    public var securite: String
    public var plusFacile: [String]
    public var plusDifficile: [String]
    public var equivalents: [String]
    /// Zones sollicitées fortement, à éviter si l'utilisateur les ménage.
    public var zones: [Zone]
    /// Nom de l'animation, absente si aucune n'est fidèle au mouvement.
    public var animation: String?
    public var perso: Bool?

    public init(id: String, nom: String, nomEN: String = "", alias: [String] = [], muscles: [Muscle], secondaires: [Muscle] = [],
                materiel: [[String]] = [], schema: Schema, niveau: Niveau = .debutant, unilateral: Bool = false, mesure: Mesure = .charge,
                etapes: [String] = [], respiration: String = "", erreurs: [String] = [], securite: String = "", plusFacile: [String] = [],
                plusDifficile: [String] = [], equivalents: [String] = [], zones: [Zone] = [], animation: String? = nil, perso: Bool? = nil) {
        self.id = id; self.nom = nom; self.nomEN = nomEN; self.alias = alias; self.muscles = muscles; self.secondaires = secondaires
        self.materiel = materiel; self.schema = schema; self.niveau = niveau; self.unilateral = unilateral; self.mesure = mesure
        self.etapes = etapes; self.respiration = respiration; self.erreurs = erreurs; self.securite = securite; self.plusFacile = plusFacile
        self.plusDifficile = plusDifficile; self.equivalents = equivalents; self.zones = zones; self.animation = animation; self.perso = perso
    }

    public func faisable(avec dispo: Set<String>) -> Bool {
        materiel.allSatisfy { choix in choix.contains { dispo.contains($0) } }
    }
    public var estPerso: Bool { perso ?? false }
}

public enum CategorieMateriel: String, Codable, CaseIterable, Sendable {
    case sans, charges, bancs, petit, machinesHaut, machinesBas, cardio, fonctionnel, perso
    public var nom: String {
        switch self {
        case .sans: "Sans matériel"
        case .charges: "Charges libres"
        case .bancs: "Bancs et structures"
        case .petit: "Petit matériel"
        case .machinesHaut: "Machines, haut du corps"
        case .machinesBas: "Machines, bas du corps et tronc"
        case .cardio: "Cardio"
        case .fonctionnel: "Fonctionnel et combat"
        case .perso: "Équipements personnels"
        }
    }
}

/// Façon dont un équipement se charge.
public enum TypeCharge: String, Codable, Sendable {
    case aucune, haltere, haltereReglable, barre, kettlebell, pile, disques, libre
}

public struct Equipement: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var nom: String
    public var categorie: CategorieMateriel
    public var icone: String
    public var charge: TypeCharge
    /// Poids à vide (barre, chariot de machine à disques).
    public var poidsVide: Double?
    public init(id: String, nom: String, categorie: CategorieMateriel, icone: String, charge: TypeCharge = .aucune, poidsVide: Double? = nil) {
        self.id = id; self.nom = nom; self.categorie = categorie; self.icone = icone; self.charge = charge; self.poidsVide = poidsVide
    }
}

public struct Catalogue: Sendable {
    public let exercices: [Exercice]
    public let equipements: [Equipement]
    public let parID: [String: Exercice]
    public let equipementParID: [String: Equipement]
    private let index: [(id: String, nom: [String], tout: [String], titre: [String])]

    public init(exercices: [Exercice], equipements: [Equipement]) {
        self.exercices = exercices
        self.equipements = equipements
        parID = Dictionary(exercices.map { ($0.id, $0) }, uniquingKeysWith: { _, b in b })
        equipementParID = Dictionary(equipements.map { ($0.id, $0) }, uniquingKeysWith: { _, b in b })
        let eq = equipementParID
        index = exercices.map { e in
            let nom = Texte.mots(([e.nom] + e.alias).joined(separator: " "))
            let reste = Texte.mots(([e.nomEN] + e.muscles.map(\.nom) + e.materiel.joined().compactMap { eq[$0]?.nom } + [e.schema.nom]).joined(separator: " "))
            return (e.id, nom, reste, Texte.mots(e.nom))
        }
    }

    public static func charger() throws -> Catalogue {
        func lire<T: Decodable>(_ nom: String) throws -> T {
            guard let u = Bundle.module.url(forResource: nom, withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: u))
        }
        return try Catalogue(exercices: lire("exercices"), equipements: lire("materiel"))
    }

    public func avec(exercices plus: [Exercice], equipements eq: [Equipement]) -> Catalogue {
        plus.isEmpty && eq.isEmpty ? self : Catalogue(exercices: exercices + plus, equipements: equipements + eq)
    }

    public func nom(_ id: String) -> String { parID[id]?.nom ?? "Exercice supprimé" }
    /// Nom adapté au lieu : « Hip thrust avec bidon d’eau » là où il n'y a pas d'haltère.
    public func nom(_ id: String, avec dispo: Set<String>) -> String {
        guard let e = parID[id], dispo.isDisjoint(with: ["halteres", "halteres_reglables"]),
              let fin = [" à l’haltère", " aux haltères"].first(where: { e.nom.hasSuffix($0) }),
              let m = e.materiel.first(where: { $0.contains("halteres") })?.first(where: { dispo.contains($0) }), let q = equipementParID[m]?.nom else { return nom(id) }
        return e.nom.dropLast(fin.count) + " avec " + q.lowercased()
    }

    /// Recherche tolérante aux accents et aux fautes, triée par pertinence.
    public func rechercher(_ texte: String) -> [Exercice] {
        let mots = Texte.mots(texte)
        guard !mots.isEmpty else { return exercices }
        var notes: [(rang: Int, note: Double)] = []
        for (i, entree) in index.enumerated() {
            var total = 0.0
            var ok = true
            for m in mots {
                let n = max(Texte.pertinence(m, dans: entree.nom), Texte.pertinence(m, dans: entree.tout) * 0.5)
                if n == 0 { ok = false; break }
                total += n
                // Un exercice dont le nom commence par le mot cherché passe devant.
                if let t = entree.titre.first, Texte.pertinence(m, dans: [t]) > 0 { total += 0.1 }
            }
            if ok { notes.append((i, total / Double(mots.count) - Double(entree.titre.count) * 0.01 + (exercices[i].schema.principal ? 0.02 : 0))) }
        }
        // À égalité, l'ordre du catalogue : les mouvements de base y précèdent leurs variantes.
        return notes.sorted { $0.note == $1.note ? $0.rang < $1.rang : $0.note > $1.note }.map { exercices[$0.rang] }
    }

    public func filtrer(_ f: Filtre, disponible: Set<String>? = nil, favoris: Set<String> = []) -> [Exercice] {
        rechercher(f.texte).filter { e in
            (f.groupes.isEmpty || e.muscles.contains { f.groupes.contains($0.groupe) })
                && (f.materiels.isEmpty || e.materiel.joined().contains { f.materiels.contains($0) })
                && (!f.sansMateriel || e.materiel.isEmpty)
                && (f.schemas.isEmpty || f.schemas.contains(e.schema))
                && (f.niveaux.isEmpty || f.niveaux.contains(e.niveau))
                && (!f.favoris || favoris.contains(e.id))
                && (!f.persos || e.estPerso)
                && (!f.lieuActif || disponible.map(e.faisable) ?? true)
        }
    }

    /// Remplaçants réalisables, du plus proche au plus éloigné.
    public func remplacants(de id: String, disponible: Set<String>, zones: Set<Zone> = [], exclus: Set<String> = [], limite: Int = 12) -> [Exercice] {
        guard let e = parID[id] else { return [] }
        let principaux = Set(e.muscles)
        let tous = principaux.union(e.secondaires)
        return exercices.compactMap { x -> (Exercice, Double)? in
            guard x.id != id, !exclus.contains(x.id), x.faisable(avec: disponible), zones.isDisjoint(with: x.zones) else { return nil }
            let commun = principaux.intersection(x.muscles).count
            guard commun > 0 else { return nil }
            var n = 3 * Double(commun) / Double(max(principaux.count, x.muscles.count))
            n += Double(tous.intersection(Set(x.muscles).union(x.secondaires)).count) * 0.15
            if x.schema == e.schema { n += 3 }
            if e.equivalents.contains(x.id) { n += 2 }
            if x.mesure == e.mesure { n += 0.6 }
            if x.unilateral == e.unilateral { n += 0.2 }
            n -= abs(Double(x.niveau.rawValue - e.niveau.rawValue)) * 0.4
            return (x, n)
        }
        .sorted { $0.1 == $1.1 ? $0.0.id < $1.0.id : $0.1 > $1.1 }
        .prefix(limite).map(\.0)
    }
}

public struct Filtre: Equatable, Sendable {
    public var texte = ""
    public var groupes: Set<GroupeMusculaire> = []
    public var materiels: Set<String> = []
    public var schemas: Set<Schema> = []
    public var niveaux: Set<Niveau> = []
    public var sansMateriel = false
    public var favoris = false
    public var persos = false
    public var lieuActif = false
    public init() {}
    public var nombre: Int {
        groupes.count + materiels.count + schemas.count + niveaux.count + [sansMateriel, favoris, persos, lieuActif].filter { $0 }.count
    }
}
