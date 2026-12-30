import Foundation
import KazFitCore
import SwiftData
import Testing
@testable import KazFit

/// Emplacement jetable, isolé des vraies données.
func emplacementNeuf() -> Emplacement {
    let r = URL.temporaryDirectory.appending(path: "test-\(UUID().uuidString)", directoryHint: .isDirectory)
    let e = Emplacement(dossier: r.appending(path: "base", directoryHint: .isDirectory), documents: r.appending(path: "documents", directoryHint: .isDirectory), preferences: UserDefaults(suiteName: "test-\(UUID().uuidString)") ?? .standard)
    try? FileManager.default.createDirectory(at: e.dossier, withIntermediateDirectories: true)
    try? FileManager.default.createDirectory(at: e.documents, withIntermediateDirectories: true)
    return e
}

@MainActor @Suite(.serialized) struct BaseTests {
    @Test func migrationV1() async throws {
        let e = emplacementNeuf()
        let s = Seance(titre: "Ancienne", debut: Date(timeIntervalSince1970: 1_700_000_000), fin: Date(timeIntervalSince1970: 1_700_003_600))
        do {
            let c = try SchemaV1.conteneur(e.fichier)
            c.mainContext.insert(SchemaV1.Document(cle: "seance:\(s.id.uuidString)", genre: "seance", date: s.debut, contenu: try Sauvegarde.encodeur().encode(s)))
            try c.mainContext.save()
        }
        let m = try await Magasin.ouvrir(e)
        #expect(try Sauvegarde.encodeur().encode(m.seances) == Sauvegarde.encodeur().encode([s]))
        m.enregistrer(Seance(titre: "Nouvelle", fin: .now))
        #expect(m.erreurEcriture == nil)
        #expect(try await Magasin.ouvrir(e).seances.count == 2)
    }

    @Test func baseIllisibleJamaisEcrasee() async throws {
        let e = emplacementNeuf()
        let abime = Data(repeating: 0x42, count: 30_000)
        try abime.write(to: e.fichier)
        let origine = e.fichier
        var copie: URL?
        do { _ = try await Magasin.ouvrir(e); Issue.record("La base abîmée a été ouverte") } catch Emplacement.Probleme.illisible(let c, _) { copie = c }
        #expect(try Data(contentsOf: origine) == abime)
        let c = try #require(copie)
        #expect(try Data(contentsOf: c.appending(path: origine.lastPathComponent)) == abime)
        e.nouvelleBase()
        let m = try await Magasin.ouvrir(e)
        m.enregistrer(Seance(titre: "Après", fin: .now))
        #expect(try Data(contentsOf: origine) == abime, "L’ancienne base doit rester intacte")
        #expect(try await Magasin.ouvrir(e).seances.count == 1)
    }

    @Test func allerRetourComplet() async throws {
        let a = try await Magasin.ouvrir(emplacementNeuf())
        a.remplacer(par: Essai.contenu(a))
        a.enregistrer(PhotoSuivi(image: Data([1, 2, 3])))
        let u = try await Sauvegardes.exporter(a.contenu(photos: true))
        let b = try await Magasin.ouvrir(emplacementNeuf())
        b.remplacer(par: try await Sauvegardes.lire(u).contenu)
        #expect(b.erreurEcriture == nil)
        #expect(!b.seances.isEmpty && b.photos().count == 1)
        // Les fichiers gardent les dates à la milliseconde : on compare donc ce qui est écrit.
        func ecrit(_ v: some Encodable) throws -> Data { try Sauvegarde.encodeur().encode(v) }
        let x = a.contenu(photos: true), y = b.contenu(photos: true)
        #expect(try ecrit(x.seances) == ecrit(y.seances), "séances")
        #expect(try ecrit(x.traces) == ecrit(y.traces), "tracés")
        #expect(try ecrit(x.programmes) == ecrit(y.programmes), "programmes")
        #expect(try ecrit(x.planning) == ecrit(y.planning), "calendrier")
        // Le matériel est un ensemble : son ordre d'écriture varie, on le compare donc à part.
        func sansMateriel(_ l: [Lieu]) -> [Lieu] { l.map { var n = $0; n.materiel = []; return n } }
        #expect(x.lieux.map(\.materiel) == y.lieux.map(\.materiel) && !x.lieux.allSatisfy(\.materiel.isEmpty), "matériel des lieux")
        #expect(try ecrit(sansMateriel(x.lieux)) == ecrit(sansMateriel(y.lieux)), "lieux")
        #expect(try ecrit(x.fiches) == ecrit(y.fiches), "fiches")
        #expect(try ecrit(x.mesures) == ecrit(y.mesures), "mesures")
        #expect(try ecrit(x.photos) == ecrit(y.photos), "photos")
        #expect(x.reglages == y.reglages, "réglages")
        let sortie = try #require(b.seances.first { $0.genre == .exterieur })
        #expect(b.trace(sortie.id) == a.trace(sortie.id) && (b.trace(sortie.id)?.count ?? 0) > 100)
        // Rouvrir depuis le disque donne la même chose.
        let c = try await Magasin.ouvrir(b.emplacement)
        #expect(c.seances == b.seances && c.reglages == b.reglages)
        // Fusionner deux fois ne crée aucun doublon.
        b.fusionner(avec: try await Sauvegardes.lire(u).contenu)
        #expect(b.seances.count == a.seances.count)
    }

    @Test func fichierCorrompuRefuse() async throws {
        let u = URL.temporaryDirectory.appending(path: "mauvais.json")
        try Data("{\"format\": 2, \"contenu\"".utf8).write(to: u)
        await #expect(throws: (any Error).self) { try await Sauvegardes.lire(u) }
    }

    @Test func milleSeances() async throws {
        let m = try await Magasin.ouvrir(emplacementNeuf())
        var c = Contenu()
        let ids = m.catalogue.exercices.filter { $0.mesure == .charge }.prefix(12).map(\.id)
        for i in 0..<1000 {
            let d = Date.now.addingTimeInterval(-Double(i) * 1.5 * 86_400)
            c.seances.append(Seance(titre: "Séance \(i)", debut: d, fin: d.addingTimeInterval(3600), exercices: (0..<6).map { k in
                ExerciceSeance(exerciceID: ids[(i + k) % ids.count], series: (0..<4).map { _ in Serie(charge: 40 + Double(i % 30), reps: 8, valideeA: d) })
            }))
        }
        m.remplacer(par: c)
        let h = ContinuousClock()
        var n: Magasin?
        let ouverture = try await h.measure { n = try await Magasin.ouvrir(m.emplacement) }
        let r = try #require(n)
        #expect(r.seances.count == 1000)
        #expect(ouverture < .seconds(4), "Ouverture : \(ouverture)")
        let ecriture = h.measure { r.enregistrer(Seance(titre: "Encore", fin: .now)) }
        #expect(ecriture < .milliseconds(300), "Écriture : \(ecriture)")
        let calculs = h.measure {
            _ = Records.tous(r.seances, r.catalogue)
            _ = Statistiques.semaines(r.seances, r.catalogue, nombre: 12, calendrier: r.calendrier)
            _ = Statistiques.serieHebdo(r.seances, objectif: 3, calendrier: r.calendrier)
        }
        #expect(calculs < .milliseconds(1500), "Calculs : \(calculs)")
        print("1 000 séances : ouverture \(ouverture), écriture \(ecriture), statistiques \(calculs)")
    }
}
