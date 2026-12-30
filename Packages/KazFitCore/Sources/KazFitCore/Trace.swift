import Foundation

public struct PointGPS: Codable, Hashable, Sendable {
    public var t: Date
    public var lat: Double
    public var lon: Double
    public var alt: Double?
    /// Précision horizontale en mètres (négative si invalide).
    public var precision: Double
    /// Numéro de tronçon : change après une pause ou une perte de signal.
    public var troncon: Int
    public init(t: Date, lat: Double, lon: Double, alt: Double? = nil, precision: Double = 5, troncon: Int = 0) {
        self.t = t; self.lat = lat; self.lon = lon; self.alt = alt; self.precision = precision; self.troncon = troncon
    }
    public func distance(_ p: PointGPS) -> Double {
        let r = 6_371_008.8, a = lat * .pi / 180, b = p.lat * .pi / 180
        let dLat = b - a, dLon = (p.lon - lon) * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(a) * cos(b) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * asin(min(1, sqrt(h)))
    }
}

/// Dénivelé lissé : seules les variations dépassant le seuil sont comptées.
public struct Denivele: Codable, Hashable, Sendable {
    public private(set) var plus = 0.0
    public private(set) var moins = 0.0
    private var lisse: Double?
    private var repere: Double?
    public var seuil: Double
    public init(seuil: Double = 4) { self.seuil = seuil }
    public mutating func ajouter(_ alt: Double) {
        let l = lisse.map { $0 + 0.2 * (alt - $0) } ?? alt
        lisse = l
        guard let r = repere else { repere = l; return }
        if l - r >= seuil { plus += l - r; repere = l } else if r - l >= seuil { moins += r - l; repere = l }
    }
}

/// Suivi d'une sortie : filtre les points, compte la distance, gère pauses, trous et tours.
public struct Suivi: Codable, Sendable {
    public enum Decision: Equatable, Sendable { case accepte, imprecis, aberrant, doublon, immobile, enPause }

    public var activite: Activite
    public var pauseAuto: Bool
    /// Tour automatique tous les … mètres. 0 : désactivé.
    public var tourAuto: Double
    public private(set) var points: [PointGPS] = []
    public private(set) var distance = 0.0
    /// Temps en mouvement, hors pauses et hors trous.
    public private(set) var dureeActive = 0.0
    public private(set) var signalPerdu = 0.0
    public private(set) var trous = 0
    public private(set) var denivele = Denivele()
    public private(set) var tours: [Tour] = []
    public private(set) var arretAuto = false
    public private(set) var enPause = false
    private var troncon = 0
    private var reprise = true
    private var dernierSignal: Date?
    private var lentDepuis: Date?
    private struct DebutTour: Sendable { var distance = 0.0, duree = 0.0, plus = 0.0 }
    private var debutTour = DebutTour()
    private var rejets = 0

    private enum CodingKeys: String, CodingKey { case activite, pauseAuto, tourAuto }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        activite = try c.decode(Activite.self, forKey: .activite)
        pauseAuto = try c.decode(Bool.self, forKey: .pauseAuto)
        tourAuto = try c.decode(Double.self, forKey: .tourAuto)
    }
    public init(activite: Activite, pauseAuto: Bool = true, tourAuto: Double = 1000) {
        self.activite = activite; self.pauseAuto = pauseAuto; self.tourAuto = tourAuto
    }

    public static let precisionMax = 35.0
    /// Sans point pendant ce délai, le signal est considéré comme perdu.
    public static let delaiPerte = 20.0

    public mutating func pause() { enPause = true; reprise = true; lentDepuis = nil; arretAuto = false }
    public mutating func reprendre() { if enPause { enPause = false; troncon += 1; reprise = true; dernierSignal = nil } }

    @discardableResult
    public mutating func ajouter(_ brut: PointGPS) -> Decision {
        if enPause { return .enPause }
        guard brut.precision >= 0, brut.precision <= Self.precisionMax, abs(brut.lat) <= 90, abs(brut.lon) <= 180 else { return .imprecis }
        var p = brut
        if reprise || points.isEmpty {
            p.troncon = troncon
            points.append(p)
            reprise = false
            dernierSignal = p.t
            if let a = p.alt { denivele.ajouter(a) }
            return .accepte
        }
        let avant = points[points.count - 1]
        let dt = p.t.timeIntervalSince(avant.t)
        guard dt > 0, p.t > (dernierSignal ?? .distantPast) else { return .doublon }
        let d = avant.distance(p), v = d / dt
        // Un saut impossible est rejeté ; s'il persiste, la position a vraiment changé et un nouveau tronçon commence.
        if v > activite.vitesseMax {
            rejets += 1
            if rejets < 5 { return .aberrant }
            couper(jusqua: p)
            return .accepte
        }
        rejets = 0
        let silence = p.t.timeIntervalSince(dernierSignal ?? avant.t)
        dernierSignal = p.t
        if silence > Self.delaiPerte {
            couper(jusqua: p)
            return .accepte
        }
        // Immobile : le bruit GPS ne doit pas ajouter de distance.
        let bruit = max(2.5, min(p.precision, 15) * 0.35)
        if d < bruit, v < activite.vitesseArret * 2 {
            if lentDepuis == nil { lentDepuis = avant.t }
            if pauseAuto, let l = lentDepuis, p.t.timeIntervalSince(l) >= 10 { arretAuto = true }
            return .immobile
        }
        if arretAuto {
            // Reprise du mouvement : le temps d'arrêt n'est pas compté.
            arretAuto = false
            lentDepuis = nil
            distance += d
            dureeActive += min(dt, d / max(activite.vitesseArret * 2, 0.5))
        } else {
            lentDepuis = nil
            distance += d
            dureeActive += dt
        }
        p.troncon = troncon
        points.append(p)
        if let a = p.alt { denivele.ajouter(a) }
        while tourAuto > 0, distance - debutTour.distance >= tourAuto {
            // Interpole l'instant exact du passage.
            let trop = distance - debutTour.distance - tourAuto
            fermerTour(distance: tourAuto, duree: dureeActive - debutTour.duree - (d > 0 ? dt * trop / d : 0), manuel: false)
        }
        return .accepte
    }

    private mutating func couper(jusqua p: PointGPS) {
        let avant = points[points.count - 1]
        signalPerdu += p.t.timeIntervalSince(avant.t)
        trous += 1
        troncon += 1
        rejets = 0
        lentDepuis = nil
        arretAuto = false
        var q = p
        q.troncon = troncon
        points.append(q)
    }

    private mutating func fermerTour(distance d: Double, duree: Double, manuel: Bool) {
        tours.append(Tour(distance: d, duree: max(0, duree), denivele: denivele.plus - debutTour.plus, manuel: manuel))
        debutTour = DebutTour(distance: debutTour.distance + d, duree: debutTour.duree + max(0, duree), plus: denivele.plus)
    }
    public mutating func tourManuel() {
        guard distance - debutTour.distance > 1 else { return }
        fermerTour(distance: distance - debutTour.distance, duree: dureeActive - debutTour.duree, manuel: true)
    }
    public var tourEnCours: (distance: Double, duree: Double) { (distance - debutTour.distance, dureeActive - debutTour.duree) }

    /// Allure lissée sur les 30 dernières secondes, en secondes par kilomètre.
    public func allureInstantanee(_ maintenant: Date, fenetre: Double = 30) -> Double? {
        guard !enPause, !arretAuto, let fin = points.last, maintenant.timeIntervalSince(fin.t) < 12 else { return nil }
        var d = 0.0, i = points.count - 1
        while i > 0, points[i - 1].troncon == fin.troncon, fin.t.timeIntervalSince(points[i - 1].t) <= fenetre {
            d += points[i].distance(points[i - 1]); i -= 1
        }
        let dt = fin.t.timeIntervalSince(points[i].t)
        guard dt >= 5, d >= 5 else { return nil }
        return dt / d * 1000
    }
    public var allureMoyenne: Double? { distance > 20 && dureeActive > 0 ? dureeActive / distance * 1000 : nil }
    public func signalFaible(_ maintenant: Date) -> Bool { !enPause && maintenant.timeIntervalSince(dernierSignal ?? .distantPast) > Self.delaiPerte }

    /// Reconstruit un suivi après un plantage, à partir des points déjà enregistrés.
    public static func rejouer(_ points: [PointGPS], activite: Activite, pauseAuto: Bool, tourAuto: Double) -> Suivi {
        var s = Suivi(activite: activite, pauseAuto: pauseAuto, tourAuto: tourAuto)
        for p in points {
            // Un nouveau tronçon enregistré vient d'une pause manuelle ou d'un trou déjà détecté.
            if let a = s.points.last, p.troncon > a.troncon, p.t.timeIntervalSince(a.t) <= delaiPerte { s.pause(); s.reprendre() }
            s.ajouter(p)
        }
        return s
    }

    public func resume() -> ResumeCardio {
        var r = ResumeCardio(activite: activite, distance: distance, dureeActive: dureeActive, tours: tours)
        let reste = tourEnCours
        if reste.distance > 20 { r.tours.append(Tour(distance: reste.distance, duree: reste.duree, denivele: denivele.plus - debutTour.plus)) }
        r.denivelePlus = denivele.plus
        r.deniveleMoins = denivele.moins
        r.signalPerdu = signalPerdu > 0 ? signalPerdu : nil
        return r
    }
}

public enum Trace {
    /// Retire le début et la fin du parcours, pour ne pas révéler une adresse.
    public static func masquer(_ points: [PointGPS], metres: Double) -> [PointGPS] {
        guard metres > 0, let a = points.first, let z = points.last else { return points }
        // Rayon autour du départ et de l'arrivée : retire aussi les passages ultérieurs devant chez soi.
        return points.filter { $0.distance(a) > metres && $0.distance(z) > metres }
    }

    /// Réduit le nombre de points pour l'affichage, sans mélanger les tronçons.
    public static func alleger(_ points: [PointGPS], max: Int = 1500) -> [[PointGPS]] {
        let pas = Swift.max(1, points.count / max)
        var r: [[PointGPS]] = []
        for (i, p) in points.enumerated() {
            if r.last?.last?.troncon != p.troncon { r.append([p]) }
            else if i % pas == 0 || i == points.count - 1 || points[i + 1].troncon != p.troncon { r[r.count - 1].append(p) }
        }
        return r
    }

    /// Meilleur temps sur une distance, à l'intérieur d'un tronçon continu.
    public static func meilleurTemps(_ points: [PointGPS], sur metres: Double) -> Double? {
        var mieux: Double?
        for t in Dictionary(grouping: points, by: \.troncon).values where t.count > 1 {
            var cumul = [0.0]
            for i in 1..<t.count { cumul.append(cumul[i - 1] + t[i].distance(t[i - 1])) }
            var j = 0
            for i in 1..<t.count {
                while j + 1 < i, cumul[i] - cumul[j + 1] >= metres { j += 1 }
                let d = cumul[i] - cumul[j]
                if d >= metres {
                    let s = t[i].t.timeIntervalSince(t[j].t) * metres / d
                    mieux = min(mieux ?? s, s)
                }
            }
        }
        return mieux
    }
}

public enum GPX {
    private static func format() -> ISO8601DateFormatter {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }
    static func echapper(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
    public static func ecrire(_ points: [PointGPS], nom: String, activite: Activite) -> String {
        let f = format()
        var s = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<gpx version=\"1.1\" creator=\"KazFit\" xmlns=\"http://www.topografix.com/GPX/1/1\">\n<trk><name>\(echapper(nom))</name><type>\(activite.rawValue)</type>\n"
        var troncon: Int?
        for p in points {
            if p.troncon != troncon {
                s += troncon == nil ? "<trkseg>\n" : "</trkseg>\n<trkseg>\n"
                troncon = p.troncon
            }
            s += String(format: "<trkpt lat=\"%.7f\" lon=\"%.7f\">", p.lat, p.lon)
            if let a = p.alt { s += String(format: "<ele>%.1f</ele>", a) }
            s += "<time>\(f.string(from: p.t))</time></trkpt>\n"
        }
        if troncon != nil { s += "</trkseg>\n" }
        return s + "</trk>\n</gpx>\n"
    }

    public struct Lecture: Sendable { public var nom: String?; public var activite: Activite?; public var points: [PointGPS]; public var dates: Bool }
    public enum Erreur: Error, LocalizedError {
        case illisible, vide
        public var errorDescription: String? { self == .vide ? "Ce fichier GPX ne contient aucun point." : "Ce fichier n’est pas un GPX lisible." }
    }

    public static func lire(_ data: Data) throws -> Lecture {
        let l = LecteurGPX()
        guard l.lire(data) else { throw Erreur.illisible }
        guard !l.points.isEmpty else { throw Erreur.vide }
        return Lecture(nom: l.nom, activite: l.type.flatMap(Activite.init), points: l.points, dates: l.dates == l.points.count)
    }
    static func date(_ s: String) -> Date? {
        if let d = format().date(from: s) { return d }
        let f = ISO8601DateFormatter()
        return f.date(from: s)
    }
}
