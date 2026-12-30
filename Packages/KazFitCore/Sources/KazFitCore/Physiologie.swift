import Foundation

public enum Calories {
    public static let methode = "Estimation par équivalents métaboliques (MET) : dépense = MET × 3,5 × poids ÷ 200, par minute d’activité. Pour la course et la marche, le MET vient de l’équation de l’ACSM, selon la vitesse et la pente. L’écart avec la réalité peut dépasser 20 %."

    static func kcal(met: Double, poids: Double, secondes: Double) -> Double { met * 3.5 * poids / 200 * secondes / 60 }

    /// MET de la marche ou de la course (ACSM). `vitesse` en m/s, `pente` en fraction (0,05 pour 5 %).
    static func metDeplacement(vitesse: Double, pente: Double) -> Double {
        let v = vitesse * 60, p = max(0, min(0.4, pente))
        let vo2 = vitesse < 2.0 ? 0.1 * v + 1.8 * v * p + 3.5 : 0.2 * v + 0.9 * v * p + 3.5
        return max(1.5, vo2 / 3.5)
    }

    public static func estimer(_ s: Seance, poids: Double) -> Double {
        let d = s.duree
        guard d > 0, poids > 0 else { return 0 }
        if let c = s.cardio, c.activite != nil || c.machineID != nil || c.watts != nil {
            if let a = c.activite {
                if a == .velo {
                    let v = (c.distance ?? 0) / d * 3.6
                    let met: Double = switch v { case ..<16: 4.5; case ..<19: 6.8; case ..<22.5: 8; case ..<26: 10; default: 12 }
                    return kcal(met: met, poids: poids, secondes: d)
                }
                let v = (c.distance ?? 0) / d
                let pente = (c.distance ?? 0) > 0 ? (c.denivelePlus ?? 0) / (c.distance ?? 1) : 0
                return kcal(met: metDeplacement(vitesse: v, pente: pente), poids: poids, secondes: d)
            }
            // Rendement mécanique d'environ 24 % : 1 W pendant une heure coûte environ 3,6 kcal, plus le métabolisme de base.
            if let w = c.watts, w > 0 { return (w * 3.6 + poids) * d / 3600 }
            return kcal(met: metMachine(c), poids: poids, secondes: d)
        }
        let met: Double = switch s.genre {
        case .musculation: (s.ressenti ?? 6) >= 8 ? 6 : 4.5
        case .intervalles: 8
        case .mobilite: 2.5
        default: 5
        }
        return kcal(met: met, poids: poids, secondes: min(d, 4 * 3600))
    }

    static func metMachine(_ c: ResumeCardio) -> Double {
        let vitesse = c.vitesse ?? c.distance.map { $0 / max(1, c.dureeActive) * 3.6 }
        switch c.machineID ?? "" {
        case "tapis", "tapis_incurve", "tapis_marche": return metDeplacement(vitesse: (vitesse ?? 5) / 3.6, pente: (c.inclinaison ?? 0) / 100)
        case "rameur", "skierg", "velo_droit", "velo_allonge", "spinning", "home_trainer", "air_bike":
            return c.machineID == "air_bike" || c.machineID == "skierg" ? 8 : 6.8
        case "escalier": return 9
        case "stepper", "escalade_verticale": return 8
        case "elliptique": return 5
        case "ergometre_bras": return 4
        default: return 6
        }
    }
}

public struct ZonesFC: Codable, Hashable, Sendable {
    public var fcMax: Int
    /// Bornes basses des zones 1 à 5, en fraction de la fréquence maximale.
    public var bornes: [Double]
    public init(fcMax: Int = 190, bornes: [Double] = [0.5, 0.6, 0.7, 0.8, 0.9]) { self.fcMax = fcMax; self.bornes = bornes }
    /// Formule de Tanaka : 208 − 0,7 × âge.
    public static func fcMax(age: Int) -> Int { Int((208 - 0.7 * Double(age)).rounded()) }
    public static let noms = ["Très facile", "Endurance", "Tempo", "Seuil", "Maximal"]
    /// 0 en dessous de la zone 1.
    public func zone(_ fc: Int) -> Int {
        let r = Double(fc) / Double(max(1, fcMax))
        return bornes.lastIndex { r >= $0 }.map { $0 + 1 } ?? 0
    }
    public func plage(_ z: Int) -> ClosedRange<Int> {
        let i = max(1, min(5, z)) - 1
        let bas = Int((bornes[i] * Double(fcMax)).rounded()), haut = i < 4 ? Int((bornes[i + 1] * Double(fcMax)).rounded()) - 1 : fcMax
        return bas...max(bas, haut)
    }
    public var valides: Bool { bornes.count == 5 && zip(bornes, bornes.dropFirst()).allSatisfy { $0 < $1 } && bornes[0] > 0.2 && bornes[4] < 1 && (100...230).contains(fcMax) }
}

/// Décodeurs Bluetooth, en lecture seule, selon les spécifications du Bluetooth SIG.
public struct MesureFC: Equatable, Sendable {
    public var bpm: Int
    public var contact: Bool?
    /// Intervalles R-R en secondes.
    public var rr: [Double]
}

public struct MesureMachine: Equatable, Sendable {
    public var vitesse: Double?       // km/h
    public var cadence: Double?       // tours, coups ou pas par minute
    public var distance: Double?      // m
    public var inclinaison: Double?   // %
    public var resistance: Double?
    public var watts: Double?
    public var kcal: Double?
    public var fc: Int?
    public var duree: Double?         // s
    public var split: Double?         // s aux 500 m
    public var coups: Int?
    public init() {}
    /// Une trame longue peut être coupée en plusieurs notifications : on complète sans effacer.
    public mutating func fusionner(_ m: MesureMachine) {
        vitesse = m.vitesse ?? vitesse; cadence = m.cadence ?? cadence; distance = m.distance ?? distance
        inclinaison = m.inclinaison ?? inclinaison; resistance = m.resistance ?? resistance; watts = m.watts ?? watts
        kcal = m.kcal ?? kcal; fc = m.fc ?? fc; duree = m.duree ?? duree; split = m.split ?? split; coups = m.coups ?? coups
    }
}

struct Trames {
    private let o: [UInt8]
    private(set) var i = 0
    init(_ d: Data) { o = [UInt8](d) }
    mutating func u8() -> Int? { guard i < o.count else { return nil }; defer { i += 1 }; return Int(o[i]) }
    mutating func u16() -> Int? { guard i + 1 < o.count else { return nil }; defer { i += 2 }; return Int(o[i]) | Int(o[i + 1]) << 8 }
    mutating func s16() -> Int? { u16().map { $0 > 32767 ? $0 - 65536 : $0 } }
    mutating func u24() -> Int? { guard i + 2 < o.count else { return nil }; defer { i += 3 }; return Int(o[i]) | Int(o[i + 1]) << 8 | Int(o[i + 2]) << 16 }
}

public enum Bluetooth {
    public static let serviceFC = "180D", mesureFC = "2A37", serviceFTMS = "1826", serviceBatterie = "180F"
    public static let tapis = "2ACD", elliptique = "2ACE", rameur = "2AD1", velo = "2AD2"

    public static func frequence(_ d: Data) -> MesureFC? {
        var t = Trames(d)
        guard let f = t.u8(), let bpm = f & 1 == 0 ? t.u8() : t.u16() else { return nil }
        let contact: Bool? = f & 0b100 != 0 ? f & 0b10 != 0 : nil
        if f & 0b1000 != 0 { _ = t.u16() }
        var rr: [Double] = []
        if f & 0b1_0000 != 0 { while let r = t.u16() { rr.append(Double(r) / 1024) } }
        return MesureFC(bpm: bpm, contact: contact, rr: rr)
    }

    public static func machine(_ caracteristique: String, _ d: Data) -> MesureMachine? {
        switch caracteristique.uppercased() {
        case tapis: treadmill(d)
        case velo: bike(d)
        case rameur: rower(d)
        case elliptique: cross(d)
        default: nil
        }
    }

    /// 0xFFFF et 0xFF signifient « donnée absente » pour l'énergie.
    private static func energie(_ t: inout Trames, _ m: inout MesureMachine) {
        if let e = t.u16(), e != 0xFFFF { m.kcal = Double(e) }
        _ = t.u16(); _ = t.u8()
    }

    static func treadmill(_ d: Data) -> MesureMachine? {
        var t = Trames(d), m = MesureMachine()
        guard let f = t.u16() else { return nil }
        if f & 1 == 0 { m.vitesse = t.u16().map { Double($0) / 100 } }
        if f & 1 << 1 != 0 { _ = t.u16() }
        if f & 1 << 2 != 0 { m.distance = t.u24().map(Double.init) }
        if f & 1 << 3 != 0 { if let i = t.s16(), i != 0x7FFF { m.inclinaison = Double(i) / 10 }; _ = t.s16() }
        if f & 1 << 4 != 0 { _ = t.u16(); _ = t.u16() }
        if f & 1 << 5 != 0 { _ = t.u8() }
        if f & 1 << 6 != 0 { _ = t.u8() }
        if f & 1 << 7 != 0 { energie(&t, &m) }
        if f & 1 << 8 != 0 { m.fc = t.u8().flatMap { $0 > 0 ? $0 : nil } }
        if f & 1 << 9 != 0 { _ = t.u8() }
        if f & 1 << 10 != 0 { m.duree = t.u16().map(Double.init) }
        if f & 1 << 11 != 0 { _ = t.u16() }
        if f & 1 << 12 != 0 { _ = t.s16(); if let w = t.s16(), w != 0x7FFF { m.watts = Double(w) } }
        return m
    }

    static func bike(_ d: Data) -> MesureMachine? {
        var t = Trames(d), m = MesureMachine()
        guard let f = t.u16() else { return nil }
        if f & 1 == 0 { m.vitesse = t.u16().map { Double($0) / 100 } }
        if f & 1 << 1 != 0 { _ = t.u16() }
        if f & 1 << 2 != 0 { m.cadence = t.u16().map { Double($0) / 2 } }
        if f & 1 << 3 != 0 { _ = t.u16() }
        if f & 1 << 4 != 0 { m.distance = t.u24().map(Double.init) }
        if f & 1 << 5 != 0 { m.resistance = t.s16().map(Double.init) }
        if f & 1 << 6 != 0 { m.watts = t.s16().map(Double.init) }
        if f & 1 << 7 != 0 { _ = t.s16() }
        if f & 1 << 8 != 0 { energie(&t, &m) }
        if f & 1 << 9 != 0 { m.fc = t.u8().flatMap { $0 > 0 ? $0 : nil } }
        if f & 1 << 10 != 0 { _ = t.u8() }
        if f & 1 << 11 != 0 { m.duree = t.u16().map(Double.init) }
        return m
    }

    static func rower(_ d: Data) -> MesureMachine? {
        var t = Trames(d), m = MesureMachine()
        guard let f = t.u16() else { return nil }
        if f & 1 == 0 { m.cadence = t.u8().map { Double($0) / 2 }; m.coups = t.u16() }
        if f & 1 << 1 != 0 { _ = t.u8() }
        if f & 1 << 2 != 0 { m.distance = t.u24().map(Double.init) }
        if f & 1 << 3 != 0 { if let s = t.u16(), s != 0xFFFF, s > 0 { m.split = Double(s) } }
        if f & 1 << 4 != 0 { _ = t.u16() }
        if f & 1 << 5 != 0 { m.watts = t.s16().map(Double.init) }
        if f & 1 << 6 != 0 { _ = t.s16() }
        if f & 1 << 7 != 0 { m.resistance = t.s16().map(Double.init) }
        if f & 1 << 8 != 0 { energie(&t, &m) }
        if f & 1 << 9 != 0 { m.fc = t.u8().flatMap { $0 > 0 ? $0 : nil } }
        if f & 1 << 10 != 0 { _ = t.u8() }
        if f & 1 << 11 != 0 { m.duree = t.u16().map(Double.init) }
        return m
    }

    static func cross(_ d: Data) -> MesureMachine? {
        var t = Trames(d), m = MesureMachine()
        guard let f = t.u24() else { return nil }
        if f & 1 == 0 { m.vitesse = t.u16().map { Double($0) / 100 } }
        if f & 1 << 1 != 0 { _ = t.u16() }
        if f & 1 << 2 != 0 { m.distance = t.u24().map(Double.init) }
        if f & 1 << 3 != 0 { m.cadence = t.u16().map(Double.init); _ = t.u16() }
        if f & 1 << 4 != 0 { _ = t.u16() }
        if f & 1 << 5 != 0 { _ = t.u16(); _ = t.u16() }
        if f & 1 << 6 != 0 { if let i = t.s16(), i != 0x7FFF { m.inclinaison = Double(i) / 10 }; _ = t.s16() }
        if f & 1 << 7 != 0 { m.resistance = t.s16().map { Double($0) / 10 } }
        if f & 1 << 8 != 0 { m.watts = t.s16().map(Double.init) }
        if f & 1 << 9 != 0 { _ = t.s16() }
        if f & 1 << 10 != 0 { energie(&t, &m) }
        if f & 1 << 11 != 0 { m.fc = t.u8().flatMap { $0 > 0 ? $0 : nil } }
        if f & 1 << 12 != 0 { _ = t.u8() }
        if f & 1 << 13 != 0 { m.duree = t.u16().map(Double.init) }
        return m
    }
}

/// Conseils de chaleur prudents, à partir de la température ressentie.
public struct Meteo: Codable, Hashable, Sendable {
    public var temperature: Double
    public var ressenti: Double
    public var humidite: Double
    public var vent: Double
    public var pluie: Double
    public var uv: Double?
    public var date: Date
    public init(temperature: Double, ressenti: Double, humidite: Double, vent: Double, pluie: Double, uv: Double? = nil, date: Date) {
        self.temperature = temperature; self.ressenti = ressenti; self.humidite = humidite; self.vent = vent; self.pluie = pluie; self.uv = uv; self.date = date
    }

    public struct Reponse: Decodable {
        struct Courant: Decodable {
            var temperature_2m: Double, apparent_temperature: Double, relative_humidity_2m: Double, wind_speed_10m: Double, precipitation: Double
            var uv_index: Double?
        }
        var current: Courant
    }
    /// Position arrondie à un dixième de degré, soit environ 11 km.
    public static func url(lat: Double, lon: Double) -> URL? {
        URL(string: String(format: "https://api.open-meteo.com/v1/forecast?latitude=%.1f&longitude=%.1f&current=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,precipitation,uv_index&timezone=auto", lat, lon))
    }
    public static func lire(_ d: Data, date: Date) throws -> Meteo {
        let c = try JSONDecoder().decode(Reponse.self, from: d).current
        return Meteo(temperature: c.temperature_2m, ressenti: c.apparent_temperature, humidite: c.relative_humidity_2m, vent: c.wind_speed_10m,
                     pluie: c.precipitation, uv: c.uv_index, date: date)
    }

    public enum Vigilance: Int, Sendable, Comparable {
        case normale, attention, forte, extreme
        public static func < (a: Vigilance, b: Vigilance) -> Bool { a.rawValue < b.rawValue }
    }
    public var vigilance: Vigilance {
        switch ressenti { case ..<28: .normale; case ..<33: .attention; case ..<39: .forte; default: .extreme }
    }
    public var conseil: String {
        var t: String = switch vigilance {
        case .normale: "Conditions correctes. Emportez de l’eau au-delà de 45 minutes."
        case .attention: "Chaleur ressentie notable : ralentissez, buvez régulièrement et cherchez l’ombre."
        case .forte: "Forte chaleur : préférez tôt le matin ou le soir, raccourcissez la sortie et marchez si besoin."
        case .extreme: "Chaleur dangereuse pour l’effort : reportez la sortie ou entraînez-vous à l’intérieur."
        }
        if humidite >= 80, vigilance >= .attention { t += " L’air humide limite le refroidissement par la sueur." }
        if let u = uv, u >= 8 { t += " UV très forts : casquette, crème solaire et vêtement couvrant." }
        if pluie >= 2 { t += " Pluie soutenue : évitez les ravines et les sentiers glissants." }
        return t
    }
}
