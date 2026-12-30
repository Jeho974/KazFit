import Foundation
import Testing
@testable import KazFitCore

struct CatalogueTests {
    @Test func contenu() {
        #expect(catalogue.exercices.count >= 350)
        #expect(Fournis.programmes().count >= 20)
        #expect(Fournis.routines().count >= 15)
        for p in Fournis.programmes() {
            for i in p.exercices { #expect(catalogue.parID[i] != nil, "\(p.nom) \(i)") }
            for s in p.semaines { for j in s.jours { #expect(Duree.estimer(j, catalogue) > 300, "\(p.nom) \(j.nom)") } }
        }
    }
    @Test func recherche() {
        func premier(_ s: String) -> String? { catalogue.rechercher(s).first?.id }
        #expect(premier("traction")?.hasPrefix("tractions") == true)
        #expect(premier("developpe couche")?.hasPrefix("dev_couche") == true)
        #expect(premier("dévelopé couché barre") == "dev_couche_barre")
        #expect(catalogue.rechercher("sqaut").first!.nom.hasPrefix("Squat"))
        #expect(catalogue.rechercher("squat").prefix(3).contains { $0.id == "squat_barre" })
        #expect(premier("bench press") == "dev_couche_barre")
        #expect(catalogue.rechercher("soulevé").contains { $0.id == "souleve_de_terre" })
        #expect(catalogue.rechercher("zzzzzz").isEmpty)
        #expect(catalogue.rechercher("").count == catalogue.exercices.count)
        #expect(catalogue.rechercher("élastique").count > 10)
    }
    @Test func rechercheRapide() {
        let d = Date()
        for m in ["dev", "sqat", "mollet", "trac", "rowing haltere"] { _ = catalogue.rechercher(m) }
        #expect(Date().timeIntervalSince(d) < 1.5)
    }
    @Test func filtres() {
        var f = Filtre()
        f.groupes = [.pectoraux]
        f.sansMateriel = true
        let l = catalogue.filtrer(f)
        #expect(!l.isEmpty && l.allSatisfy { $0.materiel.isEmpty && $0.muscles.contains(.pectoraux) })
        f = Filtre()
        f.lieuActif = true
        #expect(catalogue.filtrer(f, disponible: ["halteres"]).allSatisfy { $0.faisable(avec: ["halteres"]) })
    }
    @Test func nomSelonLeMateriel() {
        #expect(catalogue.nom("hip_thrust_haltere", avec: ["bidon"]) == "Hip thrust avec bidon d’eau")
        #expect(catalogue.nom("fente_halteres", avec: ["kettlebells"]) == "Fentes avec kettlebells")
        #expect(catalogue.nom("fente_halteres", avec: ["halteres", "bidon"]) == "Fentes aux haltères")
        #expect(catalogue.nom("fente_halteres", avec: []) == "Fentes aux haltères")
        #expect(catalogue.nom("pompes", avec: []) == catalogue.nom("pompes"))
    }
    @Test func remplacementsRealisables() {
        for x in catalogue.exercices where x.schema != .cardio && x.schema != .mobilite {
            for dispo in [Set<String>(), maisonHalteres, salle] {
                #expect(catalogue.remplacants(de: x.id, disponible: dispo).allSatisfy { $0.faisable(avec: dispo) && $0.id != x.id })
            }
            #expect(!catalogue.remplacants(de: x.id, disponible: salle).isEmpty, "\(x.id)")
        }
        #expect(catalogue.remplacants(de: "dev_couche_barre", disponible: []).contains { $0.id == "pompes" })
        #expect(catalogue.remplacants(de: "squat_barre", disponible: salle, zones: [.genou]).allSatisfy { !$0.zones.contains(.genou) })
    }
}

struct GenerateurTests {
    static let lieux: [(String, Set<String>)] = [
        ("rien", []), ("mur et chaise", ["mur", "chaise"]), ("haltères", maisonHalteres), ("élastiques", ["elastiques", "mini_bandes"]),
        ("kettlebell", ["kettlebells"]), ("barre", ["barre_olympique", "rack", "banc_plat", "barre_traction"]), ("salle", salle),
    ]
    @Test(arguments: lieux) func combinaisons(_ lieu: (String, Set<String>)) {
        var n = 0
        for o in Objectif.allCases {
            for m in [10, 15, 20, 30, 45, 60, 75, 90] {
                for niv in Niveau.allCases {
                    for a in Generateur.Accent.allCases {
                        for z: Set<Zone> in [[], [.genou, .basDuDos]] {
                            for g: UInt64 in [1, 2] {
                                let d = Generateur.Demande(objectif: o, minutes: m, niveau: niv, materiel: lieu.1, accent: a, zones: z, graine: g)
                                guard let r = Generateur.generer(d, catalogue) else { Issue.record("rien pour \(lieu.0) \(o) \(m) \(a)"); continue }
                                n += 1
                                for i in r.jour.exercices {
                                    let x = catalogue.parID[i]!
                                    if !x.faisable(avec: lieu.1) || x.niveau > niv || !z.isDisjoint(with: x.zones) { Issue.record("\(i) interdit : \(lieu.0) \(niv) \(z)") }
                                }
                                if Set(r.jour.exercices).count != r.jour.exercices.count { Issue.record("doublon \(r.jour.exercices)") }
                                let ecart = abs(Duree.estimer(r.jour, catalogue) / 60 - Double(m)) / Double(m)
                                if ecart > 0.10 { Issue.record("\(lieu.0) \(o) \(m) min \(niv) \(a) \(z) : \(Duree.estimer(r.jour, catalogue) / 60)") }
                            }
                        }
                    }
                }
            }
        }
        #expect(n == 5 * 8 * 3 * 7 * 2 * 2)
    }
    @Test func equilibreEtExplication() {
        let r = Generateur.generer(.init(objectif: .muscle, minutes: 60, niveau: .intermediaire, materiel: salle), catalogue)!
        let s = Set(r.jour.exercices.map { catalogue.parID[$0]!.schema })
        #expect(s.contains(.genou) && s.contains(.hanche) && s.contains(.tronc))
        #expect(!s.isDisjoint(with: [.pousseeH, .pousseeV]) && !s.isDisjoint(with: [.tirageH, .tirageV]))
        #expect(r.explication.hasSuffix(".") && r.explication.contains("min"))
        #expect(Generateur.generer(.init(minutes: 45, materiel: salle, graine: 7), catalogue)?.jour.exercices == Generateur.generer(.init(minutes: 45, materiel: salle, graine: 7), catalogue)?.jour.exercices)
    }
    @Test func fatigueEtMuscles() {
        let frais = Generateur.generer(.init(objectif: .muscle, minutes: 45, niveau: .intermediaire, materiel: salle, muscles: [.biceps]), catalogue)!
        #expect(frais.jour.exercices.contains { catalogue.parID[$0]!.muscles.contains(.biceps) })
        let r = Generateur.generer(.init(minutes: 45, materiel: salle, recuperation: [.quadriceps: 0.1]), catalogue)!
        #expect(r.explication.contains("quadriceps"))
    }
    @Test func programmeComplet() {
        for j in 1...6 {
            let p = Generateur.programme(objectif: .muscle, niveau: .debutant, jours: j, minutes: 45, materiel: maisonHalteres, catalogue)!
            #expect(p.semaines.count == 6 && p.joursParSemaine == j && p.semaines[5].decharge)
            #expect(p.exercices.allSatisfy { catalogue.parID[$0]!.faisable(avec: maisonHalteres) })
        }
    }
    @Test func calendrier() {
        let p = Fournis.programmes().first { $0.modele == "fullbody_debutant" }!
        let l = Calendrier.planifier(p, debut: t0, jours: [2, 4, 6], calendrier: utc)
        #expect(l.count == p.semaines.reduce(0) { $0 + $1.jours.count })
        #expect(l.allSatisfy { [2, 4, 6].contains(utc.component(.weekday, from: $0.date)) && utc.component(.hour, from: $0.date) == 18 })
        #expect(l.map(\.date) == l.map(\.date).sorted() && Set(l.map(\.date)).count == l.count)
        let plusTard = t0.addingTimeInterval(10 * 86_400)
        #expect(!Calendrier.manquees(l, maintenant: plusTard, calendrier: utc).isEmpty)
        let r = Calendrier.reprendre(l, programme: p.id, maintenant: plusTard, calendrier: utc)
        #expect(Calendrier.manquees(r, maintenant: plusTard, calendrier: utc).isEmpty)
        #expect(r.count == l.count)
    }
}
