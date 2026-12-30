import Foundation
import Testing
@testable import KazFitCore

struct AvancementTests {
    let plan = PlanIntervalles(nom: "", segments: [Segment(.echauffement, duree: 60), Segment(.effort, distance: 400), Segment(.repos, duree: 30), Segment(.effort), Segment(.retour, duree: 10)])
    @Test func mixte() {
        var a = Avancement()
        #expect(a.avancer(plan, temps: 59.9, distance: 100) == 0 && a.index == 0)
        a.avancer(plan, temps: 60, distance: 150)
        #expect(a.index == 1 && a.resteDistance(plan, distance: 250) == 300 && a.reste(plan, temps: 70) == nil)
        a.avancer(plan, temps: 160, distance: 551)
        #expect(a.index == 2 && a.reste(plan, temps: 170) == 20)
        #expect(a.finPrevue(plan) == nil)
        a.avancer(plan, temps: 500, distance: 900)
        #expect(a.index == 3, "Une étape libre attend une validation")
        a.passer(plan, temps: 510, distance: 900)
        #expect(a.finPrevue(plan) == 520)
        a.avancer(plan, temps: 520, distance: 900)
        #expect(a.fini(plan) && a.segment(plan) == nil && a.reste(plan, temps: 600) == nil)
    }
    /// Après une fermeture forcée, le même calcul donne la même position qu'un suivi continu.
    @Test func rattrapage() {
        let p = PlanIntervalles.minuteur(.tabata, .defaut(.tabata))
        for t in stride(from: 0.0, through: 260, by: 3.7) {
            var continu = Avancement(), un = Avancement()
            for k in stride(from: 0.0, through: t, by: 0.5) { continu.avancer(p, temps: k) }
            continu.avancer(p, temps: t)
            un.avancer(p, temps: t)
            #expect(un == continu)
            let e = EtatIntervalles.calculer(p, ecoule: t)
            #expect(un.fini(p) == e.fini)
            if !e.fini { #expect(un.index == e.index && abs((un.reste(p, temps: t) ?? 0) - (e.reste ?? 0)) < 1e-6) }
        }
    }
    @Test func retour() {
        let p = PlanIntervalles.minuteur(.intervalles, .defaut(.intervalles))
        var a = Avancement()
        a.avancer(p, temps: 25)
        #expect(a.index == 1)
        a.revenir(temps: 25)
        #expect(a.index == 1 && a.reste(p, temps: 25) == 40)
        a.revenir(temps: 26)
        #expect(a.index == 0)
    }
    @Test func guidees() {
        for s in SeanceGuidee.exterieur + SeanceGuidee.tapis + SeanceGuidee.machine {
            #expect(s.plan.segments.first?.genre == .echauffement && s.plan.segments.last?.genre == .retour)
            #expect(s.plan.duree >= 1200 && s.plan.duree <= 3600, "\(s.id)")
            #expect(Set(s.plan.segments.map(\.id)).count == s.plan.segments.count)
        }
    }
    @Test func recordsDeCourse() {
        func sortie(_ v: Double) -> [PointGPS] { (0..<600).map { PointGPS(t: t0.addingTimeInterval(Double($0)), lat: -30 + v * Double($0) / 111_195, lon: 70) } }
        let l = Trace.records([(UUID(), t0, sortie(3)), (UUID(), t0, sortie(4))])
        #expect(l.map(\.nom) == ["1 km"])
        #expect(abs(l[0].temps - 250) < 2)
    }
}

struct JournalTests {
    /// Marche, arrêt de 40 s, pause, trou de signal, points aberrants : la relecture donne le même suivi.
    @Test func relectureIdentique() {
        var s = Suivi(activite: .course, tourAuto: 300), j = ""
        var lat = -30.0, g = Hasard(4)
        for i in 0..<900 {
            if i == 300 { s.pause(); j += JournalTrace.pause }
            if i == 330 { s.reprendre(); j += JournalTrace.reprise }
            if i == 500 { s.tourManuel(); j += JournalTrace.tour }
            if (600..<650).contains(i) { continue }
            if !(100..<140).contains(i) { lat += 3 / 111_195 }
            let saut = i == 700 ? 0.05 : 0
            let p = PointGPS(t: t0.addingTimeInterval(Double(i) + 0.137), lat: lat + saut, lon: 70 + Double.random(in: -1e-5...1e-5, using: &g), alt: i % 7 == 0 ? nil : 20 + Double(i) / 30, precision: i % 50 == 0 ? 60 : 5)
            s.ajouter(p)
            j += JournalTrace.ligne(p)
        }
        let r = JournalTrace.relire(j + "8123.5;-30.0", dans: Suivi(activite: .course, tourAuto: 300))
        #expect(r.points == s.points && r.distance == s.distance && r.dureeActive == s.dureeActive && r.tours == s.tours)
        #expect(r.trous == s.trous && s.trous >= 1 && r.signalPerdu == s.signalPerdu && r.denivele == s.denivele)
        #expect(JournalTrace.relire("", dans: Suivi(activite: .velo)).points.isEmpty)
    }
    @Test func caloriesSansCardio() {
        var s = seance("squat", 3, [])
        s.genre = .mobilite
        s.cardio = ResumeCardio(dureeActive: 600)
        #expect(abs(Calories.estimer(s, poids: 70) - 2.5 * 3.5 * 70 / 200 * 10) < 0.01)
    }
}
