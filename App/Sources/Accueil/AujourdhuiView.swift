import KazFitCore
import SwiftUI

struct AujourdhuiView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    @Environment(Meneur.self) private var meneur
    @Environment(Routeur.self) private var routeur
    @State private var reglages = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                Lambrequin(jours: magasin.joursSemaine)
                principal
                manquees
                semaine
                recuperation
            }
            .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 24)
        }
        .background(Teinte.fond)
        .navigationTitle("Aujourd’hui")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if magasin.lieux.count > 1 {
                    Menu {
                        Picker("Lieu actif", selection: Binding { magasin.lieu?.id } set: { v in magasin.regler { $0.lieuActif = v } }) {
                            ForEach(magasin.lieux) { l in Label(l.nom, systemImage: l.icone).tag(Optional(l.id)) }
                        }
                    } label: { Label("Lieu : \(magasin.lieu?.nom ?? "")", systemImage: magasin.lieu?.icone ?? "mappin") }
                }
            }
            ToolbarItem(placement: .topBarTrailing) { Button("Réglages", systemImage: "gearshape.fill") { reglages = true } }
        }
        .sheet(isPresented: $reglages) { ReglagesView() }
        .navigationDestination(for: String.self) { FicheExerciceView(id: $0) }
    }

    // MARK: Action principale

    @ViewBuilder private var principal: some View {
        if let s = magasin.active {
            VStack(alignment: .leading, spacing: 14) {
                Text("Séance interrompue").font(.subheadline.weight(.semibold)).foregroundStyle(Teinte.encreDouce)
                Text(s.titre).font(.titreEcran)
                Text("Commencée \(s.debut.formatted(.relative(presentation: .named).locale(Locale(identifier: "fr_FR"))))\(s.genre == .musculation ? ", \(s.seriesFaites) série\(s.seriesFaites > 1 ? "s" : "") faite\(s.seriesFaites > 1 ? "s" : "")" : "").").foregroundStyle(Teinte.encreDouce)
                Button("Reprendre", systemImage: "play.fill") { routeur.seanceOuverte = true }.buttonStyle(.principal).accessibilityIdentifier("reprendre")
            }
            .bloc(20)
        } else if let p = magasin.prochaine, let j = magasin.jour(p.ref) {
            let auj = magasin.calendrier.isDateInToday(p.date)
            VStack(alignment: .leading, spacing: 14) {
                Text(auj ? "Séance du jour" : "Prochaine séance, \(p.date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "fr_FR"))))").font(.subheadline.weight(.semibold)).foregroundStyle(Teinte.encreDouce)
                Text(p.titre).font(.titreEcran).fixedSize(horizontal: false, vertical: true)
                ApercuJour(jour: j)
                Button(auj ? "Commencer" : "Commencer maintenant", systemImage: "play.fill") { lancer(j, p.ref) }.buttonStyle(.principal).accessibilityIdentifier("commencer")
            }
            .bloc(20)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                Text("Rien de prévu").font(.titreEcran)
                Text("Choisissez un programme, ou laissez KazFit composer une séance avec votre matériel.").foregroundStyle(Teinte.encreDouce)
                Button("Démarrer une séance", systemImage: "play.fill") { routeur.onglet = .demarrer }.buttonStyle(.principal).accessibilityIdentifier("versDemarrer")
                Button("Voir les programmes") { routeur.onglet = .programmes }.buttonStyle(.secondaire)
            }
            .bloc(20)
        }
    }
    private func lancer(_ j: JourProgramme, _ r: RefProgramme) { Lanceur.lancer(j, ref: r, magasin, pilote, meneur, routeur) }

    @ViewBuilder private var manquees: some View {
        let l = magasin.manquees
        if !l.isEmpty, magasin.active == nil {
            VStack(alignment: .leading, spacing: 10) {
                Text(l.count == 1 ? "Une séance n’a pas été faite" : "\(l.count) séances n’ont pas été faites").font(.headline)
                Text("Ça arrive. Décalez la suite du programme, ou laissez-les de côté.").font(.subheadline).foregroundStyle(Teinte.encreDouce)
                HStack(spacing: 10) {
                    Button("Décaler la suite") {
                        for id in Set(l.map(\.ref.programmeID)) { magasin.enregistrer(Calendrier.reprendre(magasin.planning, programme: id, maintenant: .now, calendrier: magasin.calendrier)) }
                        Task { await Rappels.actualiser(magasin) }
                    }
                    Button("Passer") { magasin.enregistrer(l.map { var s = $0; s.statut = .sautee; return s }) }
                }
                .buttonStyle(.secondaire)
            }
        }
    }

    // MARK: Semaine

    private var semaine: some View {
        let l = magasin.seancesSemaine, volume = l.reduce(0) { $0 + Force.volume($1, magasin.catalogue) }
        let km = l.reduce(0) { $0 + ($1.cardio?.distance ?? 0) }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Cette semaine").font(.titreBloc).accessibilityAddTraits(.isHeader)
            RangeeValeurs {
                Valeur("\(l.count)/\(magasin.reglages.jours)", "Séances")
                Valeur(Texte.dureeLongue(l.reduce(0) { $0 + $1.duree }), "Durée")
                if km > 0 { Valeur(Texte.km(km), "Distance", unite: "km") } else { Valeur(Texte.nombre(volume, 0), "Volume", unite: "kg") }
            }
            if let c = Progression.dechargeConseillee(magasin.seances, calendrier: magasin.calendrier) { Remarque(texte: c) }
        }
    }

    // MARK: Récupération

    private var recuperation: some View {
        let r = Statistiques.recuperation(Array(magasin.seances.prefix(30)), magasin.catalogue)
        let fatigues = r.filter { $0.value < 0.6 }.sorted { $0.value < $1.value }.prefix(4).map(\.key.nom)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Récupération musculaire").font(.titreBloc).accessibilityAddTraits(.isHeader)
            Text(fatigues.isEmpty ? (r.contains { $0.value < 0.92 } ? "Presque récupéré. Les muscles colorés ont travaillé ces derniers jours." : "Tous vos muscles semblent frais.") : "Encore en récupération : \(fatigues.joined(separator: ", ").lowercased()).").foregroundStyle(Teinte.encreDouce)
            CarteMusculaire(intensites: r.mapValues { max(0, 1 - $0) }.filter { $0.value > 0.08 }, teinte: Teinte.lagon, hauteur: 230,
                            description: fatigues.isEmpty ? "Carte musculaire, aucun muscle fatigué" : "Carte musculaire, muscles fatigués : \(fatigues.joined(separator: ", "))")
            Text("Estimation d’après vos séries des sept derniers jours. Fiez-vous d’abord à vos sensations.").font(.footnote).foregroundStyle(Teinte.encreDouce)
        }
    }
}

/// Résumé d'une journée : durée estimée et exercices.
struct ApercuJour: View {
    @Environment(Magasin.self) private var magasin
    let jour: JourProgramme
    var complet = false
    var body: some View {
        let ids = jour.exercices
        VStack(alignment: .leading, spacing: 8) {
            Label("\(jour.genre.nom), environ \(Texte.dureeLongue(Duree.estimer(jour, magasin.catalogue)))", systemImage: jour.genre.icone).font(.subheadline.weight(.semibold))
            if !ids.isEmpty {
                Text(ids.prefix(complet ? 99 : 5).map { magasin.nom($0) }.joined(separator: ", ") + (ids.count > 5 && !complet ? " et \(ids.count - 5) autre\(ids.count > 6 ? "s" : "")" : ""))
                    .font(.subheadline).foregroundStyle(Teinte.encreDouce).fixedSize(horizontal: false, vertical: true)
                let absents = ids.filter { !(magasin.catalogue.parID[$0]?.faisable(avec: magasin.disponible) ?? true) }.count
                if absents > 0, let l = magasin.lieu { Remarque(texte: "\(absents) exercice\(absents > 1 ? "s" : "") \(absents > 1 ? "seront remplacés" : "sera remplacé") : le matériel manque dans « \(l.nom) ».") }
            }
        }
    }
}

/// Ouvre la bonne séance selon son genre.
enum Lanceur {
    static func lancer(_ j: JourProgramme, ref: RefProgramme? = nil, _ m: Magasin, _ pilote: Pilote, _ meneur: Meneur, _ r: Routeur) {
        r.demarrer(m) {
            var s = Seance(genre: j.genre, titre: j.nom, lieuID: j.genre == .exterieur ? nil : m.lieu?.id, programme: ref)
            switch j.genre {
            case .musculation: pilote.demarrer(m.preparer(adapter(j, m), ref: ref))
            case .mobilite:
                let r = m.routines.first { $0.id == j.routine } ?? m.routines.first
                meneur.demarrer(s, plan: r?.plan(m.catalogue.nom) ?? j.plan)
            case .intervalles: meneur.demarrer(s, plan: j.plan)
            case .exterieur:
                s.cardio = ResumeCardio(activite: j.activite ?? .course)
                meneur.demarrer(s, plan: j.plan, activite: j.activite ?? .course)
            case .machine:
                let id = m.catalogue.equipements.first { $0.categorie == .cardio && m.disponible.contains($0.id) }?.id ?? "tapis"
                s.cardio = ResumeCardio(machineID: id)
                meneur.demarrer(s, plan: j.plan, machineID: id)
            }
        }
    }
    /// Remplace les exercices impossibles dans le lieu actif par leur équivalent le plus proche.
    static func adapter(_ j: JourProgramme, _ m: Magasin) -> JourProgramme {
        var n = j
        var pris = Set(j.exercices)
        for b in n.blocs.indices {
            for p in n.blocs[b].prescriptions.indices {
                let id = n.blocs[b].prescriptions[p].exerciceID
                guard let x = m.catalogue.parID[id], !x.faisable(avec: m.disponible), let y = m.catalogue.remplacants(de: id, disponible: m.disponible, zones: m.reglages.zones, exclus: pris, limite: 1).first else { continue }
                pris.insert(y.id)
                n.blocs[b].prescriptions[p].exerciceID = y.id
                if y.mesure != x.mesure, [y.mesure, x.mesure].contains(where: { $0 == .duree || $0 == .distance }) { n.blocs[b].prescriptions[p].cible = Deroulement.cibleParDefaut(y) }
            }
        }
        return n
    }
}
