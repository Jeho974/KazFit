import KazFitCore
import SwiftUI

/// Séance de musculation, utilisable d'une main : les réglages et la validation sont en bas.
struct SeanceView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    @Environment(\.dismiss) private var fermer
    @Environment(\.scenePhase) private var phase
    enum Feuille: Identifiable { case ajouter, remplacer(Int), ordre, fin, fiche(String), disques; var id: String { "\(self)" } }
    @State private var feuille: Feuille?
    @State private var douleur = false
    @State private var abandon = false
    @State private var bilan: Seance?

    var body: some View {
        NavigationStack {
            Group {
                if let bilan { BilanView(seance: bilan) { fermer() } } else if let s = pilote.seance { contenu(s) } else { Color.clear.onAppear { fermer() } }
            }
            .background(Teinte.fond)
        }
        .onAppear { ecran(true) }
        .onDisappear { ecran(false) }
        .onChange(of: phase) { _, p in if p == .active { pilote.corrigerHorloge() } }
        .interactiveDismissDisabled()
    }

    private func ecran(_ allume: Bool) { UIApplication.shared.isIdleTimerDisabled = allume && magasin.reglages.ecranAllume }

    private func contenu(_ s: Seance) -> some View {
        VStack(spacing: 0) {
            if s.exercices.isEmpty {
                EtatVide(titre: "Séance vide", icone: "dumbbell", texte: "Ajoutez votre premier exercice.") {
                    Button("Ajouter un exercice") { feuille = .ajouter }.buttonStyle(.borderedProminent)
                }
            } else {
                Bandeau(seance: s)
                ScrollView {
                    if let p = pilote.position, s.exercices.indices.contains(p.exercice) {
                        ExerciceEnCours(seance: s, index: p.exercice, feuille: $feuille, douleur: $douleur).padding(16)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { PanneauSerie(feuille: $feuille) }
            }
        }
        .navigationTitle(s.titre)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { Button("Réduire", systemImage: "chevron.down") { fermer() } }
            ToolbarItem(placement: .principal) {
                VStack(spacing: 0) {
                    Text(s.titre).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(timerInterval: s.debut...Date.distantFuture, countsDown: false).font(.footnote.monospacedDigit()).foregroundStyle(Teinte.encreDouce)
                }
                .accessibilityElement(children: .combine)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Actions", systemImage: "ellipsis") {
                    Button("Ajouter un exercice", systemImage: "plus") { feuille = .ajouter }
                    Button("Réorganiser", systemImage: "arrow.up.arrow.down") { feuille = .ordre }
                    Button("Terminer la séance", systemImage: "flag.checkered") { feuille = .fin }
                    Button("Abandonner", systemImage: "trash", role: .destructive) { abandon = true }
                }
                .accessibilityIdentifier("menuSeance")
            }
        }
        .sheet(item: $feuille) { f in
            switch f {
            case .ajouter: ChoixExercice(titre: "Ajouter") { x in pilote.modifier { $0.exercices.append(magasin.preparer(exercice: x, avant: s)) }; pilote.choisir(exercice: (pilote.seance?.exercices.count ?? 1) - 1) }
            case .remplacer(let i): RemplacerView(index: i)
            case .ordre: OrdreView()
            case .fin: FinView { bilan = $0; if $0 == nil { fermer() } }
            case .fiche(let id): NavigationStack { FicheExerciceView(id: id).navigationDestination(for: String.self) { FicheExerciceView(id: $0) } }
            case .disques: CalculateurDisques()
            }
        }
        .confirmationDialog("Abandonner la séance ?", isPresented: $abandon, titleVisibility: .visible) {
            Button("Abandonner et effacer", role: .destructive) { pilote.abandonner(); fermer() }
        } message: { Text("Les séries validées de cette séance seront supprimées.") }
        .alert("Arrêtez cet exercice", isPresented: $douleur) {
            Button("Choisir un remplacement") { arreter(remplacer: true) }
            Button("Passer à la suite") { arreter(remplacer: false) }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("N’insistez pas sur une douleur. Si elle est vive, si elle dure ou si une articulation gonfle, consultez. Douleur dans la poitrine ou malaise : appelez le 15 ou le 112.")
        }
    }

    private func arreter(remplacer: Bool) {
        guard let i = pilote.position?.exercice else { return }
        pilote.arreterRepos()
        pilote.modifier { $0.exercices[i].douleur = true }
        if remplacer { feuille = .remplacer(i) } else if let s = pilote.seance, let p = Deroulement.courante(s, depuis: i) { pilote.choisir(p) }
    }
}

/// Exercices de la séance, avec l'avancement de chacun.
private struct Bandeau: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    let seance: Seance
    var body: some View {
        ScrollViewReader { lecteur in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(Array(seance.exercices.enumerated()), id: \.element.id) { i, e in
                        let choisi = pilote.position?.exercice == i, faites = e.series.filter(\.faite).count
                        Button { pilote.choisir(exercice: i) } label: {
                            HStack(spacing: 6) {
                                if e.douleur == true { Image(systemName: "xmark") } else if e.termine { Image(systemName: "checkmark") } else { Text("\(faites)/\(e.series.count)").monospacedDigit() }
                                Text(magasin.catalogue.nom(e.exerciceID)).lineLimit(1)
                                if e.groupe != nil { Image(systemName: "link").font(.caption2).accessibilityLabel("Enchaîné") }
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(choisi ? Teinte.fond : Teinte.encre)
                            .padding(.horizontal, 12).frame(minHeight: 44).frame(maxWidth: 230)
                            .background(choisi ? Teinte.encre : Teinte.creux, in: .capsule)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(magasin.catalogue.nom(e.exerciceID)), \(faites) séries sur \(e.series.count)")
                        .accessibilityAddTraits(choisi ? .isSelected : [])
                        .id(i)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 6)
            }
            .scrollIndicators(.hidden)
            .onChange(of: pilote.position?.exercice, initial: true) { _, i in if let i { withAnimation { lecteur.scrollTo(i, anchor: .center) } } }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

private struct ExerciceEnCours: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    let seance: Seance
    let index: Int
    @Binding var feuille: SeanceView.Feuille?
    @Binding var douleur: Bool

    private var e: ExerciceSeance { seance.exercices[index] }

    var body: some View {
        let x = magasin.catalogue.parID[e.exerciceID]
        let avant = Progression.derniere(e.exerciceID, magasin.seances, avant: seance.debut)
        let precedentes = avant?.exercice.series.filter(\.deTravail) ?? []
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(magasin.catalogue.nom(e.exerciceID)).font(.titreEcran).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                Text([e.cible.map { "Objectif : \($0.texte)" }, x?.unilateral == true ? "par côté" : nil, "repos \(Texte.duree(Double(e.repos)))"].compactMap { $0 }.joined(separator: ", "))
                    .font(.subheadline).foregroundStyle(Teinte.encreDouce)
            }
            if e.douleur == true { Remarque(texte: "Exercice arrêté à cause d’une douleur.", genre: .alerte) }
            if let c = e.conseil { Remarque(texte: c) }
            let note = magasin.fiche(e.exerciceID).note
            if !note.isEmpty { Label(note, systemImage: "note.text").font(.subheadline) }
            if let x, let s = pilote.serie, let c = s.charge, let t = Force.alerteSolo(charge: c, unRM: Records.unRM(e.exerciceID, magasin.seances), exercice: x) { Remarque(texte: t, genre: .alerte) }

            VStack(spacing: 4) {
                ForEach(Array(e.series.enumerated()), id: \.element.id) { k, s in ligne(k, s, precedentes, x) }
            }
            HStack(spacing: 10) {
                Button("Série", systemImage: "plus") {
                    pilote.modifier { a in
                        var n = a.exercices[index].series.last ?? Serie()
                        n.id = UUID(); n.valideeA = nil; n.rpe = nil
                        a.exercices[index].series.append(n)
                    }
                }
                .buttonStyle(.secondaire)
                if x?.mesure == .charge, !e.series.contains(where: { $0.type == .echauffement }), let c = e.series.first?.charge, let x {
                    let l = Force.echauffement(charge: c, reps: e.series.first?.reps ?? 8, chargeur: magasin.chargeur(x, lieu: magasin.lieu(seance.lieuID)))
                    if !l.isEmpty, !e.series.contains(where: \.faite) {
                        Button("Échauffement", systemImage: "flame") { pilote.modifier { $0.exercices[index].series.insert(contentsOf: l, at: 0) }; pilote.choisir(.init(index, 0)) }.buttonStyle(.secondaire)
                    }
                }
            }
            Flux {
                Button("Remplacer", systemImage: "arrow.triangle.2.circlepath") { feuille = .remplacer(index) }
                Button("Fiche", systemImage: "info.circle") { feuille = .fiche(e.exerciceID) }
                Button("Ça fait mal", systemImage: "bandage") { douleur = true }
                Menu("Enchaîner", systemImage: "link") {
                    if index + 1 < seance.exercices.count { Button("Avec l’exercice suivant") { enchainer() } }
                    if e.groupe != nil { Button("Ne plus enchaîner") { pilote.modifier { $0.exercices[index].groupe = nil } } }
                }
                .disabled(index + 1 >= seance.exercices.count && e.groupe == nil)
                Menu("Repos", systemImage: "timer") {
                    ForEach([0, 30, 45, 60, 75, 90, 120, 150, 180, 240, 300], id: \.self) { r in
                        Button(r == 0 ? "Sans repos" : Texte.duree(Double(r))) {
                            pilote.modifier { $0.exercices[index].repos = r }
                            if r > 0 { magasin.modifierFiche(e.exerciceID) { $0.repos = r } }
                        }
                    }
                }
            }
            .buttonStyle(.bordered).controlSize(.large).tint(Teinte.encre)
            TextField("Note pour cet exercice", text: Binding { e.note } set: { t in pilote.modifier { $0.exercices[index].note = t } }, axis: .vertical)
                .padding(12).background(Teinte.surface, in: .rect(cornerRadius: 12))
        }
    }

    private func enchainer() {
        pilote.modifier { a in
            let g = a.exercices[index].groupe ?? a.exercices[index + 1].groupe ?? ((a.exercices.compactMap(\.groupe).max() ?? -1) + 1)
            a.exercices[index].groupe = g
            a.exercices[index + 1].groupe = g
        }
    }

    private func ligne(_ k: Int, _ s: Serie, _ precedentes: [Serie], _ x: Exercice?) -> some View {
        let p = Deroulement.Position(index, k), choisie = pilote.position == p
        let rang = e.series[..<k].filter { $0.type != .echauffement }.count
        let avant = s.type != .echauffement && rang < precedentes.count ? precedentes[rang] : nil
        let mesure = x?.mesure ?? .reps
        return HStack(spacing: 10) {
            Menu {
                Picker("Type de série", selection: Binding { s.type } set: { t in pilote.modifier { $0.exercices[index].series[k].type = t } }) {
                    ForEach(TypeSerie.allCases, id: \.self) { t in Text(t.nom).tag(t) }
                }
                if s.faite { Button("Annuler la validation", systemImage: "arrow.uturn.backward") { pilote.annulerValidation(p) } }
                Button("Supprimer la série", systemImage: "trash", role: .destructive) { pilote.modifier { $0.exercices[index].series.remove(at: k) } }.disabled(e.series.count < 2)
            } label: {
                Text(s.type.sigle ?? "\(rang + 1)").font(.chiffre(20)).foregroundStyle(Teinte.encre).frame(width: 44, height: 44).background(Teinte.creux, in: .rect(cornerRadius: 10))
            }
            .accessibilityLabel("Série \(rang + 1), \(s.type.nom). Options")
            Button { pilote.choisir(p) } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(s.resume(mesure)).font(.chiffre(22)).foregroundStyle(Teinte.encre)
                        if let avant { Text("Avant : \(avant.resume(mesure))").font(.footnote).foregroundStyle(Teinte.encreDouce) }
                        else if s.type != .normale { Text(s.type.nom).font(.footnote).foregroundStyle(Teinte.encreDouce) }
                    }
                    Spacer(minLength: 4)
                    if let r = s.rpe { Text(magasin.reglages.methodeEffort == .rir ? "RIR \(Texte.nombre(10 - r))" : "RPE \(Texte.nombre(r))").font(.footnote.weight(.semibold)).foregroundStyle(Teinte.encreDouce) }
                    Image(systemName: s.faite ? "checkmark.circle.fill" : (choisie ? "circle.inset.filled" : "circle")).font(.title2).foregroundStyle(s.faite ? Teinte.lagon : (choisie ? Teinte.flamboyant : Teinte.encreDouce))
                }
                .frame(minHeight: 50).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Série \(rang + 1) : \(s.resume(mesure))")
            .accessibilityValue(s.faite ? "Validée" : (choisie ? "En cours" : "À faire"))
        }
        .padding(.horizontal, 10).padding(.vertical, 3)
        .background(choisie ? Teinte.surface : .clear, in: .rect(cornerRadius: 14))
        .overlay { if choisie { RoundedRectangle(cornerRadius: 14).stroke(Teinte.encre, lineWidth: 2) } }
    }
}
