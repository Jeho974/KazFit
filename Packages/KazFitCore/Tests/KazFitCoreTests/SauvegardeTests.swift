import Foundation
import Testing
@testable import KazFitCore

struct SauvegardeTests {
    func contenu() -> Contenu {
        var c = Contenu()
        c.seances = [seance("squat_barre", 2, [(100, 5)], rpe: 8), seance("pompes", 1, [(nil, 20)])]
        c.traces = [TraceSauvee(id: c.seances[0].id, points: trace(20))]
        c.programmes = [Fournis.programmes()[0].copie()]
        c.planning = Calendrier.planifier(c.programmes[0], debut: t0, jours: [2, 4], calendrier: utc)
        c.lieux = [Lieu(nom: "Maison", icone: "house.fill", materiel: ["halteres"], inventaire: .maison, modifieLe: t0)]
        c.fiches = [FicheExercice(id: "squat", favori: true, note: "Talons \"au sol\"", modifieLe: t0)]
        c.exercicesPerso = [ExercicePerso(exercice: Exercice(id: "perso_1", nom: "Mon exercice", muscles: [.biceps], schema: .isolationHaut, perso: true), photo: Data([1, 2, 3]), modifieLe: t0)]
        c.equipementsPerso = [EquipementPerso(equipement: Equipement(id: "perso_eq", nom: "Bûche", categorie: .perso, icone: "tree"), modifieLe: t0)]
        c.mesures = [MesureCorps(genre: .poids, valeur: 72.4, date: t0, modifieLe: t0)]
        c.photos = [PhotoSuivi(date: t0, image: Data([9, 8]), modifieLe: t0)]
        var r = Reglages()
        r.minutes = 60; r.zones = [.genou]; r.lieuActif = c.lieux[0].id
        c.reglages = r
        return c
    }
    /// Les dates sont arrondies à la milliseconde : on compare deux générations.
    func stable(_ c: Contenu) throws -> Contenu { try Sauvegarde.lire(Sauvegarde(contenu: c, date: t0).encoder()).contenu }

    @Test func allerRetourSansPerte() throws {
        let c = try stable(contenu())
        let d = try Sauvegarde(contenu: c, date: t0).encoder()
        let r = try Sauvegarde.lire(d)
        #expect(r.contenu == c)
        #expect(try Sauvegarde.lire(r.encoder()).contenu == r.contenu)
    }
    @Test func fichiersInvalides() throws {
        let bon = try Sauvegarde(contenu: contenu(), date: t0).encoder()
        #expect(throws: Sauvegarde.Erreur.illisible) { try Sauvegarde.lire(bon.prefix(bon.count / 2)) }
        #expect(throws: Sauvegarde.Erreur.illisible) { try Sauvegarde.lire(Data()) }
        #expect(throws: Sauvegarde.Erreur.autreFichier) { try Sauvegarde.lire(Data(#"{"a":1}"#.utf8)) }
        #expect(throws: Sauvegarde.Erreur.tropRecente(99)) { try Sauvegarde.lire(Data(#"{"application":"KazFit","format":99}"#.utf8)) }
        #expect(throws: Sauvegarde.Erreur.illisible) { try Sauvegarde.lire(Data(#"{"application":"KazFit","format":2,"date":0,"contenu":{"seances":3}}"#.utf8)) }
    }
    @Test func migrationFormat1() throws {
        var j = try JSONSerialization.jsonObject(with: Sauvegarde(contenu: contenu(), date: t0).encoder()) as! [String: Any]
        var c = j["contenu"] as! [String: Any]
        for k in ["equipementsPerso", "photos", "traces"] { c[k] = nil }
        c["reglages"] = ["minutes": 30, "inconnu": true]
        j["contenu"] = c
        j["format"] = 1
        let s = try Sauvegarde.lire(JSONSerialization.data(withJSONObject: j))
        #expect(s.format == 2 && s.contenu.photos.isEmpty && s.contenu.seances.count == 2)
        #expect(s.contenu.reglages?.minutes == 30 && s.contenu.reglages?.reposDefaut == 90)
    }
    @Test func fusion() throws {
        let a = contenu()
        var b = a
        b.seances[0].note = "plus récente"; b.seances[0].modifieLe = t0.addingTimeInterval(100)
        b.seances[1].note = "plus ancienne"; b.seances[1].modifieLe = .distantPast
        b.seances.append(seance("squat", 5, [(nil, 10)]))
        b.mesures = []
        let (r, l) = Sauvegarde.fusionner(a, b)
        #expect(r.seances.count == 3 && r.seances[0].note == "plus récente" && r.seances[1].note == "")
        #expect(r.mesures == a.mesures)
        let s = l.first { $0.nom == "Séances" }!
        #expect(s.ajouts == 1 && s.misesAJour == 1 && s.identiques == 1)
        #expect(l.first { $0.nom == "Mesures" }?.locaux == 1)
        #expect(Sauvegarde.fusionner(r, r).contenu == r)
    }
    @Test func csv() {
        var s = seance("dev_couche_barre", 0, [(62.5, 8)])
        s.titre = "Poussée; \"lourde\""
        let l = Sauvegarde.csv([s], catalogue, fuseau: TimeZone(identifier: "Indian/Reunion")!).split(separator: "\n")
        #expect(l.count == 2)
        #expect(l[1].contains("\"Poussée; \"\"lourde\"\"\"") && l[1].contains(";62,5;8;"))
        #expect(l[0].split(separator: ";").count == 13)
        // Un tableur ne lirait pas « 10 250,5 » comme un nombre.
        var c = Seance(genre: .exterieur, titre: "Course", fin: Date())
        c.cardio = ResumeCardio(activite: .course)
        c.cardio?.distance = 10_250.5
        #expect(Sauvegarde.csv([c], catalogue, fuseau: .gmt).contains(";10250,5;"))
    }
    @Test func milleSeances() throws {
        let h = (0..<1000).map { i in
            var s = seance("squat_barre", Double(i), [(100, 5), (100, 5), (100, 5)])
            for id in ["dev_couche_barre", "rowing_barre", "curl_ez", "planche"] { s.exercices += seance(id, Double(i), [(60, 10), (60, 10), (60, 9)]).exercices }
            return s
        }
        let d = Date()
        _ = Records.tous(h, catalogue)
        _ = Statistiques.semaines(h, catalogue, nombre: 52, maintenant: t0, calendrier: utc)
        _ = Statistiques.recuperation(h, catalogue, maintenant: t0)
        _ = Statistiques.progression("squat_barre", h, catalogue)
        _ = Progression.derniere("squat_barre", h)
        #expect(Date().timeIntervalSince(d) < 4) // compilation sans optimisation
        var c = Contenu()
        c.seances = h
        #expect(try Sauvegarde.lire(Sauvegarde(contenu: c).encoder()).contenu.seances.count == 1000)
    }
}

struct StatistiquesTests {
    @Test func seriesParMuscle() {
        let r = Statistiques.series([seance("dev_couche_barre", 0, [(60, 10), (60, 10)])], catalogue)
        #expect(r[.pectoraux] == 2 && r[.triceps] == 1)
    }
    @Test func recuperation() {
        let r = Statistiques.recuperation([seance("squat_barre", 0.1, Array(repeating: (100, 5), count: 8))], catalogue, maintenant: t0)
        #expect(r[.quadriceps]! < 0.6 && r[.biceps] == 1)
        let plusTard = Statistiques.recuperation([seance("squat_barre", 5, Array(repeating: (100, 5), count: 8))], catalogue, maintenant: t0)
        #expect(plusTard[.quadriceps]! > 0.9)
    }
    @Test func serieHebdoSansCulpabiliser() {
        // Deux séances par semaine : les jours de repos ne cassent rien, la semaine en cours non plus.
        let h = [8.0, 10, 15, 17, 22, 24].map { seance("squat", $0, [(nil, 10)]) }
        #expect(Statistiques.serieHebdo(h, objectif: 2, maintenant: t0, calendrier: utc) == 3)
        #expect(Statistiques.serieHebdo(h, objectif: 3, maintenant: t0, calendrier: utc) == 0)
    }
}
