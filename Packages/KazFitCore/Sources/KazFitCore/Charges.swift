import Foundation

public struct LotDisques: Codable, Hashable, Sendable, Identifiable {
    public var poids: Double
    /// Nombre total de disques possédés (les deux côtés).
    public var nombre: Int
    public var id: Double { poids }
    public init(_ poids: Double, _ nombre: Int) { self.poids = poids; self.nombre = nombre }
}

public struct Pile: Codable, Hashable, Sendable {
    public var min: Double, pas: Double, max: Double
    public init(min: Double, pas: Double, max: Double) { self.min = min; self.pas = pas; self.max = max }
    public var valeurs: [Double] {
        guard pas > 0, max >= min else { return [min] }
        return stride(from: min, through: max + 0.0001, by: pas).map(arrondi)
    }
}

func arrondi(_ x: Double) -> Double { (x * 100).rounded() / 100 }

public struct Inventaire: Codable, Hashable, Sendable {
    /// Poids d'un haltère, possédés par paire.
    public var halteres: [Double]
    /// Haltères réglables : poids d'un haltère.
    public var reglables: Pile
    public var kettlebells: [Double]
    public var disques: [LotDisques]
    /// Poids de chaque barre, par identifiant d'équipement.
    public var barres: [String: Double]
    /// Paliers propres à une machine.
    public var machines: [String: Pile]
    public var pileDefaut: Pile

    public init(halteres: [Double], reglables: Pile, kettlebells: [Double], disques: [LotDisques], barres: [String: Double] = [:],
                machines: [String: Pile] = [:], pileDefaut: Pile = Pile(min: 5, pas: 5, max: 120)) {
        self.halteres = halteres; self.reglables = reglables; self.kettlebells = kettlebells; self.disques = disques
        self.barres = barres; self.machines = machines; self.pileDefaut = pileDefaut
    }

    public static let maison = Inventaire(
        halteres: [2, 4, 6, 8, 10], reglables: Pile(min: 2.5, pas: 2.5, max: 25), kettlebells: [8, 12, 16],
        disques: [LotDisques(10, 2), LotDisques(5, 4), LotDisques(2.5, 4), LotDisques(1.25, 4)])
    public static let salle = Inventaire(
        halteres: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10] + stride(from: 12, through: 50, by: 2), reglables: Pile(min: 2.5, pas: 2.5, max: 40),
        kettlebells: [4, 6, 8, 10, 12, 16, 20, 24, 28, 32],
        disques: [LotDisques(25, 4), LotDisques(20, 12), LotDisques(15, 4), LotDisques(10, 8), LotDisques(5, 8), LotDisques(2.5, 8), LotDisques(1.25, 8)])
}

/// Charges que l'utilisateur peut réellement monter pour un exercice donné.
public struct Chargeur: Sendable {
    public enum Mode: Equatable, Sendable {
        case liste
        /// Barre ou appareil à disques : `cotes` vaut 2 pour une barre, 1 pour un lest.
        case disques(vide: Double, cotes: Int)
        case libre
    }
    public let mode: Mode
    public let valeurs: [Double]
    /// Pour des haltères, la charge affichée est celle d'un seul haltère.
    public let parHaltere: Bool
    private let lots: [LotDisques]

    public init(exercice: Exercice, inventaire: Inventaire, disponible: Set<String>, equipements: [String: Equipement]) {
        let dispo = exercice.materiel.joined().filter { disponible.contains($0) }
        let candidats = (dispo.isEmpty ? Array(exercice.materiel.joined()) : dispo).compactMap { equipements[$0] }
        lots = inventaire.disques.filter { $0.nombre > 0 && $0.poids > 0 }
        let halteres = candidats.contains { $0.charge == .haltere }, reglables = candidats.contains { $0.charge == .haltereReglable }
        if let b = candidats.first(where: { $0.charge == .barre }) {
            let vide = inventaire.barres[b.id] ?? b.poidsVide ?? 20
            (mode, parHaltere) = (.disques(vide: vide, cotes: 2), false)
            valeurs = Self.sommes(lots, cotes: 2).map { arrondi(vide + $0) }
        } else if halteres || reglables {
            let l = (halteres ? inventaire.halteres : []) + (reglables ? inventaire.reglables.valeurs : [])
            (mode, parHaltere, valeurs) = (.liste, true, Array(Set(l.map(arrondi))).sorted())
        } else if candidats.contains(where: { $0.charge == .kettlebell }) {
            (mode, parHaltere, valeurs) = (.liste, false, Array(Set(inventaire.kettlebells.map(arrondi))).sorted())
        } else if let m = candidats.first(where: { $0.charge == .pile }) {
            (mode, parHaltere, valeurs) = (.liste, false, (inventaire.machines[m.id] ?? inventaire.pileDefaut).valeurs)
        } else if let m = candidats.first(where: { $0.charge == .disques }) {
            let vide = inventaire.barres[m.id] ?? m.poidsVide ?? 0
            (mode, parHaltere) = (.disques(vide: vide, cotes: 2), false)
            valeurs = Self.sommes(lots, cotes: 2).map { arrondi(vide + $0) }
        } else {
            (mode, parHaltere, valeurs) = (.libre, false, stride(from: 0, through: 200, by: 0.5).map { $0 })
        }
    }

    /// Toutes les charges totales possibles avec un stock limité, triées.
    static func sommes(_ lots: [LotDisques], cotes: Int) -> [Double] {
        var s: Set<Int> = [0]
        for l in lots {
            let u = Int((l.poids * 100).rounded())
            let base = s
            for k in 1...max(1, l.nombre / cotes) where l.nombre >= cotes { s.formUnion(base.map { $0 + k * u }) }
        }
        return s.sorted().filter { $0 * cotes <= 60_000 }.map { Double($0 * cotes) / 100 }
    }

    /// Charge réalisable la plus proche. En cas d'égalité, la plus légère.
    public func plusProche(_ c: Double) -> Double {
        valeurs.min { abs($0 - c) == abs($1 - c) ? $0 < $1 : abs($0 - c) < abs($1 - c) } ?? c
    }
    public func auPlus(_ c: Double) -> Double { valeurs.last { $0 <= c + 0.001 } ?? valeurs.first ?? c }
    public func suivante(_ c: Double) -> Double { valeurs.first { $0 > c + 0.001 } ?? valeurs.last ?? c }
    public func precedente(_ c: Double) -> Double { valeurs.last { $0 < c - 0.001 } ?? valeurs.first ?? 0 }

    /// Disques à mettre de chaque côté, du plus lourd au plus léger, ou `nil` si la charge n'est pas réalisable.
    public func disques(pour total: Double) -> [Double]? {
        guard case let .disques(vide, cotes) = mode else { return nil }
        let cible = Int(((total - vide) / Double(cotes) * 100).rounded())
        guard cible >= 0 else { return nil }
        let tri = lots.sorted { $0.poids > $1.poids }
        func chercher(_ i: Int, _ reste: Int) -> [Double]? {
            if reste == 0 { return [] }
            guard i < tri.count else { return nil }
            let u = Int((tri[i].poids * 100).rounded())
            for k in stride(from: min(reste / u, tri[i].nombre / cotes), through: 0, by: -1) {
                if let suite = chercher(i + 1, reste - k * u) { return Array(repeating: tri[i].poids, count: k) + suite }
            }
            return nil
        }
        return chercher(0, cible)
    }
}
