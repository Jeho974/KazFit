import Foundation
import Testing
@testable import KazFitCore

struct ForceTests {
    @Test func normalisation() {
        #expect(Texte.normaliser("Développé  couché (Œuvre)") == "developpe couche oeuvre")
        #expect(Texte.nombre(12.50) == "12,5")
        #expect(Texte.nombre(999) == "999" && Texte.nombre(6507, 0) == "6\u{202F}507" && Texte.nombre(-1_234_567.5) == "-1\u{202F}234\u{202F}567,5" && Texte.nombre(-123) == "-123")
        #expect(Texte.duree(3725) == "1:02:05")
        #expect(Texte.allure(330) == "5:30")
        #expect(Texte.allure(.infinity) == "–:––")
        #expect(Texte.dureeLongue(3900) == "1 h 05")
        #expect(Texte.distance("traction", "tarction") == 1)
    }
    @Test func unRM() {
        #expect(Force.unRM(charge: 100, reps: 1) == 100)
        // Epley 116,67 ; Brzycki 112,5 ; moyenne 114,58.
        #expect(abs(Force.unRM(charge: 100, reps: 5)! - 114.58) < 0.01)
        #expect(Force.unRM(charge: 100, reps: 13) == nil)
        #expect(Force.unRM(charge: 0, reps: 5) == nil)
        let m = Force.unRM(charge: 80, reps: 8)!
        #expect(abs(Force.charge(unRM: m, reps: 8) - 80) < 0.01)
    }
    @Test func volume() {
        let s = seance("squat_barre", 0, [(100, 5), (100, 5)])
        #expect(Force.volume(s, catalogue) == 1000)
        var t = s
        t.exercices[0].series.insert(Serie(type: .echauffement, charge: 60, reps: 5, valideeA: t0), at: 0)
        t.exercices[0].series.append(Serie(charge: 100, reps: 5)) // non validée
        #expect(Force.volume(t, catalogue) == 1000)
        #expect(Force.volume(seance("dev_couche_halteres", 0, [(20, 10)]), catalogue) == 400) // deux haltères
        #expect(Force.volume(seance("rowing_haltere", 0, [(20, 10)]), catalogue) == 200)
        #expect(Force.volume(seance("tractions_assistees_ex", 0, [(30, 10)]), catalogue) == 0)
    }
    @Test func disquesInventaireLimite() {
        let inv = Inventaire(halteres: [], reglables: Pile(min: 0, pas: 1, max: 0), kettlebells: [], disques: [LotDisques(20, 2), LotDisques(10, 2), LotDisques(5, 1), LotDisques(2.5, 4)], barres: ["barre_olympique": 20])
        let c = chargeur("squat_barre", inv, ["barre_olympique", "rack"])
        // Par côté : 20, 10, 2 × 2,5. Le disque de 5 est seul, donc inutilisable.
        #expect(c.valeurs == [20, 25, 30, 40, 45, 50, 60, 65, 70, 80, 85, 90])
        #expect(c.disques(pour: 85) == [20, 10, 2.5])
        #expect(c.disques(pour: 90) == [20, 10, 2.5, 2.5])
        #expect(c.disques(pour: 55) == nil)
        #expect(c.disques(pour: 10) == nil)
        #expect(c.plusProche(54) == 50)
        #expect(c.suivante(90) == 90)
        for v in c.valeurs { #expect(c.disques(pour: v).map { $0.reduce(0, +) * 2 + 20 } == v) }
    }
    @Test func chargesToujoursRealisables() {
        for x in catalogue.exercices where x.mesure == .charge {
            for inv in [Inventaire.salle, .maison] {
                let c = chargeur(x.id, inv)
                #expect(!c.valeurs.isEmpty, "\(x.id)")
                #expect(c.valeurs == c.valeurs.sorted())
                #expect(c.valeurs.count < 6000)
            }
        }
        #expect(chargeur("dev_couche_halteres").parHaltere)
        #expect(chargeur("dev_couche_halteres", .salle, ["halteres", "banc_plat"]).valeurs.contains(22))
        #expect(!chargeur("dev_couche_halteres", .salle, ["halteres", "banc_plat"]).valeurs.contains(21))
    }
    @Test func echauffement() {
        let e = Force.echauffement(charge: 100, reps: 5, chargeur: chargeur("squat_barre"))
        #expect(e.count >= 3)
        #expect(e.allSatisfy { $0.type == .echauffement && $0.charge! < 93 })
        #expect(e.map { $0.charge! } == e.map { $0.charge! }.sorted())
        #expect(Force.echauffement(charge: 20, reps: 5, chargeur: chargeur("squat_barre")).isEmpty)
    }
    @Test func records() {
        let a = seance("squat_barre", 7, [(100, 5)]), b = seance("squat_barre", 0, [(105, 5)])
        let r = Records.battus(par: b, avant: [a], catalogue)
        #expect(Set(r.map(\.genre)) == [.charge, .unRM, .volumeSerie])
        #expect(r.first { $0.genre == .charge }?.ancien == 100)
        #expect(Records.battus(par: a, avant: [], catalogue).isEmpty) // première fois : référence
        #expect(Records.battus(par: a, avant: [b], catalogue).isEmpty)
    }
    @Test func alerteSolo() {
        let x = catalogue.parID["dev_couche_barre"]!
        #expect(Force.alerteSolo(charge: 90, unRM: 100, exercice: x) != nil)
        #expect(Force.alerteSolo(charge: 60, unRM: 100, exercice: x) == nil)
        #expect(Force.alerteSolo(charge: 95, unRM: 100, exercice: catalogue.parID["presse_poitrine_ex"]!) == nil)
    }
}

struct ProgressionTests {
    let x = catalogue.parID["dev_couche_barre"]!
    let cible = Cible(repsMin: 8, repsMax: 12)
    func p(_ h: [Seance], _ m: MethodeProgression = .double, decharge: Bool = false, id: String = "dev_couche_barre", _ inv: Inventaire = .salle) -> Proposition {
        Progression.proposer(exercice: catalogue.parID[id]!, cible: cible, historique: h, chargeur: chargeur(id, inv), methode: m, decharge: decharge, maintenant: t0)
    }
    @Test func premiereFois() { #expect(p([]).charge == nil); #expect(p([]).reps == 8) }
    @Test func doubleProgression() {
        #expect(p([seance(x.id, 3, [(60, 12), (60, 12)])]).charge == 62.5)
        #expect(p([seance(x.id, 3, [(60, 12), (60, 12)])]).reps == 8)
        let q = p([seance(x.id, 3, [(60, 12), (60, 9)])])
        #expect(q.charge == 60 && q.reps == 10)
        let e = p([seance(x.id, 3, [(60, 7), (60, 6)])])
        #expect(e.charge == 60 && e.reps == 8)
        #expect(p([seance(x.id, 7, [(60, 6)]), seance(x.id, 3, [(60, 7)])]).charge == 52.5) // deux échecs : −10 %
    }
    @Test func lineaireEtRPE() {
        #expect(p([seance(x.id, 3, [(60, 8), (60, 8)])], .lineaire).charge == 62.5)
        #expect(p([seance(x.id, 3, [(60, 8)], rpe: 6.5)], .rpe).charge == 62.5)
        #expect(p([seance(x.id, 3, [(60, 8)], rpe: 9.5)], .rpe).charge == 57.5)
        #expect(p([seance(x.id, 3, [(60, 8)], rpe: 8)], .rpe).charge == 60)
    }
    @Test func prudence() {
        #expect(p([seance(x.id, 3, [(100, 10)])], decharge: true).charge == 85)
        #expect(p([seance(x.id, 30, [(100, 12)])]).charge! <= 90)
        // Palier suivant trop grand : haltères de 10 à 20 kg seulement.
        let inv = Inventaire(halteres: [10, 20], reglables: Pile(min: 0, pas: 0, max: 0), kettlebells: [], disques: [])
        let c = Chargeur(exercice: catalogue.parID["dev_couche_halteres"]!, inventaire: inv, disponible: ["halteres", "banc_plat"], equipements: catalogue.equipementParID)
        let q = Progression.proposer(exercice: catalogue.parID["dev_couche_halteres"]!, cible: cible, historique: [seance("dev_couche_halteres", 3, [(10, 12)])], chargeur: c, maintenant: t0)
        #expect(q.charge == 10 && q.reps == 13)
    }
    /// Jamais plus que le plafond (ou un palier de 2,5 kg), quelle que soit la méthode.
    @Test func plafondToujoursRespecte() {
        for id in ["dev_couche_barre", "squat_barre", "dev_epaules_halteres", "curl_ez", "leg_extension_ex"] {
            let c = chargeur(id)
            for m in MethodeProgression.allCases {
                for v in c.valeurs where v > 0 && v < 200 {
                    let q = Progression.proposer(exercice: catalogue.parID[id]!, cible: cible, historique: [seance(id, 3, [(v, 12)], rpe: 6)], chargeur: c, methode: m, maintenant: t0)
                    #expect(q.charge! <= max(v * (1 + Progression.plafond(catalogue.parID[id]!)), v + 2.5) + 0.01, "\(id) \(v) \(m)")
                    #expect(c.valeurs.contains(q.charge!))
                }
            }
        }
    }
    @Test func assistance() {
        let q = Progression.proposer(exercice: catalogue.parID["tractions_assistees_ex"]!, cible: cible, historique: [seance("tractions_assistees_ex", 3, [(40, 12)])], chargeur: chargeur("tractions_assistees_ex"), maintenant: t0)
        #expect(q.charge == 35)
    }
    @Test func decharge() {
        let h = (0..<42).filter { $0 % 2 == 0 }.map { seance(x.id, Double($0) + 0.1, [(60, 10)]) }
        #expect(Progression.dechargeConseillee(h, maintenant: t0) != nil)
        #expect(Progression.dechargeConseillee(Array(h.prefix(3)), maintenant: t0) == nil)
    }
}
