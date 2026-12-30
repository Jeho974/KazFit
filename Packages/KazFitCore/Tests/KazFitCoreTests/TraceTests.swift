import Foundation
import Testing
@testable import KazFitCore

struct TraceTests {
    func suivre(_ p: [PointGPS], _ a: Activite = .course, pauseAuto: Bool = true) -> Suivi {
        var s = Suivi(activite: a, pauseAuto: pauseAuto)
        for x in p { s.ajouter(x) }
        return s
    }
    @Test func distanceEtAllure() {
        let s = suivre(trace(1001))
        #expect(abs(s.distance - 3000) < 5)
        #expect(abs(s.allureMoyenne! - 333.3) < 2)
        #expect(abs(s.allureInstantanee(t0.addingTimeInterval(1000))! - 333.3) < 4)
        #expect(s.tours.count == 2 || s.tours.count == 3)
        #expect(s.tours.allSatisfy { $0.distance == 1000 && abs($0.duree - 333.3) < 2 })
    }
    @Test func pointsAberrants() {
        var p = trace(300)
        p[100].lat += 0.02 // saut de 2 km
        p[150].precision = 200
        p[200].precision = -1
        p[250].t = p[249].t
        let s = suivre(p)
        #expect(abs(s.distance - 897) < 10)
        #expect(s.trous == 0)
        var u = suivre(trace(10))
        #expect(u.ajouter(PointGPS(t: t0.addingTimeInterval(11), lat: -31, lon: 70)) == .aberrant)
    }
    @Test func perteDeSignal() {
        let p = trace(100) + trace(100, debut: t0.addingTimeInterval(220), depart: 660)
        let s = suivre(p)
        // 121 s sans signal : le trou est signalé et sa distance n'est pas inventée.
        #expect(s.trous == 1)
        #expect(abs(s.signalPerdu - 121) < 0.1)
        #expect(abs(s.distance - 594) < 5)
        #expect(Set(s.points.map(\.troncon)).count == 2)
        #expect(s.signalFaible(t0.addingTimeInterval(400)))
        #expect(s.allureInstantanee(t0.addingTimeInterval(400)) == nil)
    }
    @Test func pauses() {
        var s = suivre(trace(100))
        s.pause()
        #expect(s.ajouter(trace(1, debut: t0.addingTimeInterval(120), depart: 400)[0]) == .enPause)
        s.reprendre()
        for x in trace(100, debut: t0.addingTimeInterval(300), depart: 900) { s.ajouter(x) }
        #expect(abs(s.distance - 594) < 5)
        #expect(abs(s.dureeActive - 198) < 1)
        #expect(s.trous == 0)
        // Pause automatique : immobile avec du bruit GPS.
        var a = suivre(trace(60))
        let fin = a.points.last!
        for i in 1...120 { a.ajouter(PointGPS(t: fin.t.addingTimeInterval(Double(i)), lat: fin.lat + Double(i % 3) * 0.000004, lon: fin.lon, precision: 6)) }
        #expect(a.arretAuto)
        #expect(a.distance < 185)
        #expect(a.dureeActive < 65)
    }
    @Test func denivele() {
        var d = Denivele()
        for i in 0..<600 { d.ajouter(100 + Double(i) * 0.5 + (i % 2 == 0 ? 1.5 : -1.5)) }
        #expect(abs(d.plus - 300) < 12)
        #expect(d.moins == 0)
        var plat = Denivele()
        for i in 0..<2000 { plat.ajouter(50 + sin(Double(i)) * 2) }
        #expect(plat.plus < 5)
    }
    @Test func repriseApresPlantage() {
        let s = suivre(trace(400))
        let r = Suivi.rejouer(s.points, activite: .course, pauseAuto: true, tourAuto: 1000)
        #expect(abs(r.distance - s.distance) < 0.5)
        #expect(r.tours.count == s.tours.count)
    }
    @Test func gpx() throws {
        let p = trace(50) + trace(50, debut: t0.addingTimeInterval(500), depart: 900).map { var q = $0; q.troncon = 1; return q }
        let x = GPX.ecrire(p, nom: "Test <&> \"é\"", activite: .trail)
        let l = try GPX.lire(Data(x.utf8))
        #expect(l.points.count == 100 && l.nom == "Test <&> \"é\"" && l.activite == .trail && l.dates)
        for (a, b) in zip(p, l.points) {
            #expect(a.distance(b) < 0.05 && abs(a.t.timeIntervalSince(b.t)) < 0.01 && a.troncon == b.troncon)
        }
        #expect(throws: GPX.Erreur.self) { try GPX.lire(Data("pas du xml".utf8)) }
        #expect(throws: GPX.Erreur.vide) { try GPX.lire(Data("<gpx></gpx>".utf8)) }
    }
    @Test func masquage() {
        let p = trace(1000)
        let m = Trace.masquer(p, metres: 200)
        #expect(m.allSatisfy { $0.distance(p[0]) > 200 && $0.distance(p[999]) > 200 })
        #expect(m.count > 800)
        #expect(Trace.masquer(p, metres: 0).count == 1000)
    }
    @Test func meilleurTempsEtAllegement() {
        let p = trace(400) + trace(500, vitesse: 4, debut: t0.addingTimeInterval(400), depart: 1200)
        #expect(abs(Trace.meilleurTemps(p, sur: 1000)! - 250) < 2)
        #expect(Trace.meilleurTemps(p, sur: 42_195) == nil)
        #expect(Trace.alleger(p, max: 100).flatMap { $0 }.count < 140)
        #expect(Trace.alleger(p, max: 100).first?.first == p.first)
    }
}
