import Foundation
import Testing
@testable import KazFitCore

struct ChronoTests {
    @Test func arrierePlanEtFermeture() throws {
        var c = Chrono(debut: t0)
        // Aucune mise à jour pendant 2 heures (verrouillage), puis relecture depuis le disque (fermeture forcée).
        let relu = try JSONDecoder().decode(Chrono.self, from: JSONEncoder().encode(c))
        #expect(relu.ecoule(t0.addingTimeInterval(7200)) == 7200)
        c.pause(t0.addingTimeInterval(60))
        #expect(c.ecoule(t0.addingTimeInterval(500)) == 60)
        #expect(c.echeance(100) == nil)
        c.reprendre(t0.addingTimeInterval(500))
        #expect(c.ecoule(t0.addingTimeInterval(530)) == 90)
        #expect(c.echeance(100) == t0.addingTimeInterval(540))
    }
    @Test func changementHeure() {
        // Fuseau et heure d'été : une Date est absolue, rien ne bouge.
        let paris = TimeZone(identifier: "Europe/Paris")!
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = paris
        let avant = cal.date(from: DateComponents(year: 2027, month: 3, day: 28, hour: 1, minute: 59))!
        #expect(Repos(debut: avant, duree: 120).reste(avant.addingTimeInterval(60)) == 60)
        // Horloge avancée à la main d'une heure pendant un effort de 30 s.
        let a = Ancre(date: t0, monotone: 1000)
        let faux = t0.addingTimeInterval(3630)
        let d = a.derive(date: faux, monotone: 1030)
        #expect(d == 3600)
        var c = Chrono(debut: t0)
        c.decaler(d)
        #expect(c.ecoule(faux) == 30)
        #expect(a.derive(date: t0.addingTimeInterval(30.5), monotone: 1030) == 0)
        #expect(a.derive(date: t0.addingTimeInterval(9000), monotone: 5) == 0) // redémarrage
    }
    @Test func repos() {
        var r = Repos(debut: t0, duree: 90)
        #expect(r.reste(t0.addingTimeInterval(30)) == 60)
        r.ajuster(30, t0.addingTimeInterval(30))
        #expect(r.reste(t0.addingTimeInterval(30)) == 90)
        r.ajuster(-500, t0.addingTimeInterval(30))
        #expect(r.reste(t0.addingTimeInterval(30)) == 0)
        #expect(r.fini(t0.addingTimeInterval(9999)))
    }
    @Test func intervalles() {
        let p = PlanIntervalles.minuteur(.tabata, .defaut(.tabata))
        #expect(p.duree == 240) // 10 + 8 × 20 + 7 × 10
        #expect(EtatIntervalles.calculer(p, ecoule: 0).index == 0)
        let e = EtatIntervalles.calculer(p, ecoule: 35)
        #expect(p.segments[e.index].genre == .repos && e.reste == 5)
        #expect(EtatIntervalles.calculer(p, ecoule: 10_000).fini)
        #expect(EtatIntervalles.changements(p, apres: 0).count == p.segments.count)
        #expect(EtatIntervalles.changements(p, apres: 0).last?.index == nil)
        #expect(PlanIntervalles.minuteur(.boxe, .defaut(.boxe)).segments.filter { $0.genre == .effort }.count == 6)
        let r = PlanIntervalles.Reglage(effort: 30, repos: 15, tours: 4, series: 3, reposSeries: 60, preparation: 0)
        #expect(PlanIntervalles.minuteur(.intervalles, r).duree == 615) // 3 × (4 × 30 + 3 × 15) + 2 × 60
    }
}
