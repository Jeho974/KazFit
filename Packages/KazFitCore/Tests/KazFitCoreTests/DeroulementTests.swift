import Foundation
import Testing
@testable import KazFitCore

struct DeroulementTests {
    typealias P = Deroulement.Position
    func s(_ groupes: [Int?], series: Int = 2) -> Seance {
        Seance(titre: "", debut: t0, exercices: groupes.map { ExerciceSeance(exerciceID: "squat", series: (0..<series).map { _ in Serie(reps: 10) }, repos: 90, groupe: $0) })
    }
    /// Valide tout dans l'ordre proposé et renvoie les positions et les repos.
    func derouler(_ s: Seance) -> [(P, Int)] {
        var s = s, r: [(P, Int)] = []
        var p = Deroulement.courante(s)
        while let q = p, r.count < 50 {
            s.exercices[q.exercice].series[q.serie].valideeA = t0
            let a = Deroulement.apres(s, q)
            r.append((q, a.repos))
            p = a.suivante
        }
        return r
    }
    @Test func exercicesSimples() {
        let r = derouler(s([nil, nil]))
        #expect(r.map(\.0) == [P(0, 0), P(0, 1), P(1, 0), P(1, 1)])
        #expect(r.map(\.1) == [90, 90, 90, 0])
    }
    @Test func superset() {
        let r = derouler(s([1, 1, nil]))
        #expect(r.map(\.0) == [P(0, 0), P(1, 0), P(0, 1), P(1, 1), P(2, 0), P(2, 1)])
        #expect(r.map(\.1) == [0, 90, 0, 90, 90, 0])
    }
    @Test func circuitInegal() {
        var x = s([1, 1, 1], series: 3)
        x.exercices[1].series.removeLast(2)
        #expect(derouler(x).map(\.0) == [P(0, 0), P(1, 0), P(2, 0), P(0, 1), P(2, 1), P(0, 2), P(2, 2)])
    }
    @Test func degressiveEtEchauffement() {
        var x = s([nil], series: 3)
        x.exercices[0].series[0].type = .echauffement
        x.exercices[0].series[2].type = .degressive
        #expect(derouler(x).map(\.1) == [60, 0, 0])
    }
    @Test func douleurIgnoree() {
        var x = s([nil, nil])
        x.exercices[0].douleur = true
        #expect(derouler(x).map(\.0) == [P(1, 0), P(1, 1)])
    }
    @Test func preparation() {
        let p = Fournis.programmes().first { $0.modele == "fullbody_debutant" }!
        let j = p.semaines[0].jours[0]
        let h = j.exercices.map { seance($0, 3, [(40, 12), (40, 12)]) }
        let x = Deroulement.preparer(j, historique: h, catalogue: catalogue, debut: t0) { chargeur($0.id) }
        #expect(x.exercices.count == j.exercices.count && x.fin == nil)
        for e in x.exercices {
            #expect(e.conseil?.isEmpty == false && !e.series.isEmpty)
            #expect(Set(e.series.map(\.id)).count == e.series.count)
            if catalogue.parID[e.exerciceID]!.mesure == .charge { #expect(chargeur(e.exerciceID).valeurs.contains(e.series[0].charge ?? -1), "\(e.exerciceID)") }
        }
    }
    @Test func conclusion() {
        var x = s([nil, nil])
        x.exercices[0].series[0].valideeA = t0
        let f = Deroulement.conclure(x, fin: t0.addingTimeInterval(100))
        #expect(f.exercices.count == 1 && f.exercices[0].series.count == 1 && f.fin == t0.addingTimeInterval(100))
        #expect(Deroulement.conclure(x, fin: t0.addingTimeInterval(-50)).fin == t0)
    }
}
