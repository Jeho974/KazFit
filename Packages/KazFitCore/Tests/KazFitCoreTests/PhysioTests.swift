import Foundation
import Testing
@testable import KazFitCore

struct PhysioTests {
    @Test func calories() {
        // 10 km/h pendant 1 h à 70 kg : environ 720 à 750 kcal selon l'ACSM.
        var c = ResumeCardio(activite: .course, distance: 10_000, dureeActive: 3600)
        let plat = Calories.estimer(Seance(genre: .exterieur, titre: "", debut: t0, cardio: c), poids: 70)
        #expect((700...780).contains(plat))
        c.denivelePlus = 300
        #expect(Calories.estimer(Seance(genre: .exterieur, titre: "", debut: t0, cardio: c), poids: 70) > plat)
        var v = ResumeCardio(machineID: "velo_droit", dureeActive: 3600)
        v.watts = 150
        #expect((580...640).contains(Calories.estimer(Seance(genre: .machine, titre: "", debut: t0, cardio: v), poids: 70)))
        #expect(Calories.estimer(Seance(titre: "", debut: t0, fin: t0), poids: 70) == 0)
    }
    @Test func zones() {
        #expect(ZonesFC.fcMax(age: 40) == 180)
        let z = ZonesFC(fcMax: 200)
        #expect(z.zone(90) == 0 && z.zone(100) == 1 && z.zone(145) == 3 && z.zone(199) == 5)
        #expect(z.plage(2) == 120...139)
        #expect(z.valides && !ZonesFC(fcMax: 200, bornes: [0.6, 0.5, 0.7, 0.8, 0.9]).valides)
    }
    @Test func ceintureCardio() {
        #expect(Bluetooth.frequence(Data([0x00, 72])) == MesureFC(bpm: 72, contact: nil, rr: []))
        #expect(Bluetooth.frequence(Data([0x01, 0x2C, 0x01]))?.bpm == 300)
        // Contact détecté, énergie, deux intervalles R-R (1024 = 1 s).
        let m = Bluetooth.frequence(Data([0b11110, 60, 0x10, 0x00, 0x00, 0x04, 0x00, 0x02]))
        #expect(m == MesureFC(bpm: 60, contact: true, rr: [1, 0.5]))
        #expect(Bluetooth.frequence(Data([0b00100, 60]))?.contact == false)
        #expect(Bluetooth.frequence(Data()) == nil)
        #expect(Bluetooth.frequence(Data([0x01, 60])) == nil)
    }
    @Test func tapis() {
        // Vitesse 10,50 km/h, distance 1234 m, pente 1,5 %, énergie 100 kcal, FC 150, durée 600 s.
        let f: UInt16 = 1 << 2 | 1 << 3 | 1 << 7 | 1 << 8 | 1 << 10
        let d = Data([UInt8(f & 0xFF), UInt8(f >> 8), 0x1A, 0x04, 0xD2, 0x04, 0x00, 15, 0, 0, 0, 100, 0, 0xFF, 0xFF, 0xFF, 150, 0x58, 0x02])
        let m = Bluetooth.machine("2ACD", d)
        #expect(m?.vitesse == 10.5 && m?.distance == 1234 && m?.inclinaison == 1.5 && m?.kcal == 100 && m?.fc == 150 && m?.duree == 600)
        // Bit 0 à 1 : la vitesse est absente de cette trame.
        #expect(Bluetooth.machine("2ACD", Data([0x01, 0x00]))?.vitesse == nil)
    }
    @Test func veloEtRameur() {
        // Vélo : 30,00 km/h, 90 tr/min, 200 W.
        let v = Bluetooth.machine("2AD2", Data([0x44, 0x00, 0xB8, 0x0B, 0xB4, 0x00, 0xC8, 0x00]))
        #expect(v?.vitesse == 30 && v?.cadence == 90 && v?.watts == 200)
        // Rameur : 24 coups/min, 120 coups, 500 m, split 2:00, 180 W.
        let f: UInt16 = 1 << 2 | 1 << 3 | 1 << 5
        let r = Bluetooth.machine("2AD1", Data([UInt8(f), 0, 48, 120, 0, 0xF4, 0x01, 0x00, 120, 0, 180, 0]))
        #expect(r?.cadence == 24 && r?.coups == 120 && r?.distance == 500 && r?.split == 120 && r?.watts == 180)
        #expect(Bluetooth.machine("2AD2", Data([0x44])) == nil)
        #expect(Bluetooth.machine("FFFF", Data([0, 0])) == nil)
        var a = v!
        a.fusionner(MesureMachine())
        #expect(a == v)
    }
    @Test func elliptique() {
        let f = 1 << 3 | 1 << 8
        let m = Bluetooth.machine("2ACE", Data([UInt8(f & 0xFF), UInt8(f >> 8), 0, 0x20, 0x03, 120, 0, 0, 0, 0x64, 0x00]))
        #expect(m?.vitesse == 8 && m?.cadence == 120 && m?.watts == 100)
    }
    @Test func trameTronquee() {
        // Aucun plantage sur une trame coupée n'importe où.
        for c in [Bluetooth.tapis, Bluetooth.velo, Bluetooth.rameur, Bluetooth.elliptique] {
            for n in 0..<30 { _ = Bluetooth.machine(c, Data(repeating: 0xFF, count: n)) }
        }
        for n in 0..<30 { _ = Bluetooth.frequence(Data(repeating: 0xFF, count: n)) }
    }
    @Test func meteo() throws {
        let u = Meteo.url(lat: -30.12345, lon: 70.98765)!.absoluteString
        #expect(u.contains("latitude=-30.1&longitude=71.0"))
        #expect(!u.contains("12345"))
        let j = #"{"current":{"temperature_2m":31,"apparent_temperature":38,"relative_humidity_2m":85,"wind_speed_10m":10,"precipitation":0,"uv_index":11}}"#
        let m = try Meteo.lire(Data(j.utf8), date: t0)
        #expect(m.vigilance == .forte && m.conseil.contains("humide") && m.conseil.contains("UV"))
    }
}
