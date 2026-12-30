import Foundation
import KazFitCore
import SwiftUI
import Testing
import UIKit
@testable import KazFit

@MainActor @Suite(.serialized) struct SeanceTests {
    /// Fermeture forcée : un nouveau pilote retrouve la série, les valeurs et le repos.
    @Test func repriseApresFermeture() async throws {
        let e = emplacementNeuf(), m = try await Magasin.ouvrir(e)
        let p = Pilote(m)
        let j = try #require(m.fournis.first { $0.modele == "fullbody_debutant" }?.semaines[0].jours[0])
        p.demarrer(m.preparer(j))
        p.modifierSerie { $0.charge = 42.5; $0.reps = 9 }
        p.valider()
        let repos = try #require(p.repos)
        #expect(p.position == .init(0, 1))

        let m2 = try await Magasin.ouvrir(e), p2 = Pilote(m2)
        p2.reprendre()
        #expect(m2.active?.exercices[0].series[0].charge == 42.5 && m2.active?.exercices[0].series[0].faite == true)
        #expect(m2.active?.exercices[0].series[1].charge == 42.5, "La charge corrigée suit sur la série suivante")
        #expect(p2.position == .init(0, 1))
        #expect(abs((p2.repos?.fin ?? .distantPast).timeIntervalSince(repos.fin)) < 3)
        let s = try #require(p2.terminer(ressenti: 7, note: ""))
        #expect(s.exercices.count == 1 && s.seriesFaites == 1 && m2.active == nil && m2.seances.first?.id == s.id)
        #expect(try await Magasin.ouvrir(e).active == nil)
    }

    @Test func abandonEffaceTout() async throws {
        let m = try await Magasin.ouvrir(emplacementNeuf()), p = Pilote(m)
        p.demarrer(Seance(titre: "Vide"))
        #expect(p.terminer(ressenti: nil, note: "") == nil)
        #expect(m.active == nil && m.seances.isEmpty)
    }

    @Test func minuteurRepris() async throws {
        let e = emplacementNeuf(), m = try await Magasin.ouvrir(e), c = Capteurs(e.preferences)
        let a = Meneur(m, c)
        // Départ il y a 25 secondes : 10 s de préparation, puis plusieurs minutes d'effort.
        let debut = Date.now.addingTimeInterval(-25)
        a.demarrer(Seance(genre: .intervalles, titre: "AMRAP", debut: debut), plan: .minuteur(.amrap, .defaut(.amrap)))
        let b = Meneur(try await Magasin.ouvrir(e), c)
        b.reprendre()
        #expect(b.etat?.avancement.index == 1)
        #expect(abs(b.temps() - Date.now.timeIntervalSince(debut)) < 1)
        b.revenir()
        #expect(b.etat?.avancement.index == 1)
        b.corrigerTour(2)
        b.corrigerTour(-1)
        #expect(b.etat?.rounds == 1)
        b.pauser()
        let t = b.temps()
        try await Task.sleep(for: .milliseconds(400))
        #expect(b.temps() == t)
        let s = try #require(b.terminer(b.resume(), ressenti: 8, note: ""))
        #expect(s.genre == .intervalles && (s.kcal ?? 0) > 0)
        a.abandonner()
    }

    @Test func programmeCocheEtCalendrier() async throws {
        let m = try await Magasin.ouvrir(emplacementNeuf()), p = Pilote(m)
        let prog = m.fournis[0].copie()
        m.enregistrer(prog)
        m.enregistrer(Calendrier.planifier(prog, debut: .now, jours: [1, 2, 3, 4, 5, 6, 7], calendrier: m.calendrier))
        let x = try #require(m.prochaine), j = try #require(m.jour(x.ref))
        p.demarrer(m.preparer(j, ref: x.ref))
        p.valider()
        let s = try #require(p.terminer(ressenti: 6, note: ""))
        #expect(m.planning.first { $0.id == x.id }?.statut == .faite && m.planning.first { $0.id == x.id }?.seanceID == s.id)
        m.supprimer(s)
        #expect(m.planning.first { $0.id == x.id }?.statut == .prevue)
    }

    @Test func seancesARefaire() {
        let l = ["A", "A", "B", "C"].map { Seance(titre: $0, fin: .now, exercices: [ExerciceSeance(exerciceID: "pompes", series: [Serie(reps: 8)])]) }
        #expect(DemarrerView.differentes(l).map(\.titre) == ["A", "B"])
        #expect(DemarrerView.differentes([l[0]]).count == 1 && DemarrerView.differentes([]).isEmpty)
    }

    @Test func gpxAllerRetour() async throws {
        let m = try await Magasin.ouvrir(emplacementNeuf())
        let pts = (0..<1200).map { Localisation.pointSimule($0, Date(timeIntervalSince1970: 1_700_000_000 + Double($0))) }
        let u = URL.temporaryDirectory.appending(path: "essai-\(UUID().uuidString).gpx")
        try Data(GPX.ecrire(pts, nom: "Boucle", activite: .course).utf8).write(to: u)
        let s = try ImportGPX.importer(u, m)
        #expect(s.titre == "Boucle" && s.genre == .exterieur && (s.cardio?.distance ?? 0) > 1500)
        #expect((m.trace(s.id)?.count ?? 0) > 1000)
        #expect(throws: ImportGPX.Probleme.self) { try ImportGPX.importer(u, m) }
    }

    @Test func dessinsEtSymboles() throws {
        let c = try Catalogue.charger()
        let d = try #require(Dessins.tous)
        for x in c.exercices { if let a = x.animation { #expect(d.poses[a] != nil, "\(x.id) : \(a)") } }
        var noms = Set(c.equipements.map(\.icone) + GenreSeance.allCases.map(\.icone) + Activite.allCases.map(\.icone) + GenreMinuteur.allCases.map(\.icone) + Routine.Genre.allCases.map(\.icone))
        noms.formUnion(Lieu.modeles(c).map(\.icone))
        noms.formUnion(symbolesDuCode)
        #expect(noms.filter { UIImage(systemName: $0) == nil } == [])
    }

    @Test func voixFrancaiseLisible() {
        #expect(Meneur.parler(3725) == "1 heure 2 minutes")
        #expect(Meneur.parler(345) == "5 minutes 45 secondes")
    }
}
