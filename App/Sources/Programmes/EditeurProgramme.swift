import KazFitCore
import SwiftUI

/// Éditeur complet. Rien n'est enregistré avant « Enregistrer ».
struct EditeurProgramme: View {
    @Environment(Magasin.self) private var magasin
    @Environment(\.dismiss) private var fermer
    @State var programme: Programme
    @State private var abandon = false
    @State private var initial: Programme?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nom du programme", text: $programme.nom).accessibilityIdentifier("nomProgramme")
                    TextField("Description", text: $programme.resume, axis: .vertical)
                    Picker("Objectif", selection: $programme.objectif) { ForEach(Objectif.allCases, id: \.self) { Text($0.nom).tag($0) } }
                    Picker("Niveau", selection: $programme.niveau) { ForEach(Niveau.allCases, id: \.self) { Text($0.nom).tag($0) } }
                    Picker("Progression", selection: $programme.progression) { ForEach(MethodeProgression.allCases, id: \.self) { Text($0.nom).tag($0) } }
                } footer: { Text(programme.progression.aide) }
                .listRowBackground(Teinte.surface)
                ForEach($programme.semaines) { $s in
                    let i = programme.semaines.firstIndex { $0.id == s.id } ?? 0
                    Section {
                        ForEach($s.jours) { $j in
                            NavigationLink { EditeurJour(jour: $j) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(j.nom.isEmpty ? "Sans nom" : j.nom).font(.headline)
                                    Text(j.genre == .musculation ? "\(j.exercices.count) exercice\(j.exercices.count > 1 ? "s" : ""), \(Texte.dureeLongue(Duree.estimer(j, magasin.catalogue)))" : "\(j.genre.nom), \(Texte.dureeLongue(Duree.estimer(j, magasin.catalogue)))").font(.subheadline).foregroundStyle(Teinte.encreDouce)
                                }
                            }
                            .swipeActions(edge: .leading) { Button("Dupliquer") { var c = Programme.copie(j); c.nom += ", copie"; s.jours.append(c) }.tint(Teinte.lagon) }
                        }
                        .onDelete { s.jours.remove(atOffsets: $0) }
                        .onMove { s.jours.move(fromOffsets: $0, toOffset: $1) }
                        Button("Ajouter un jour", systemImage: "plus") { s.jours.append(JourProgramme(nom: "Jour \(s.jours.count + 1)")) }.accessibilityIdentifier("ajouterJour")
                        Toggle("Semaine de décharge", isOn: $s.decharge)
                    } header: {
                        HStack {
                            Text("Semaine \(i + 1)")
                            Spacer()
                            Menu("Actions de la semaine \(i + 1)", systemImage: "ellipsis.circle") {
                                Button("Dupliquer", systemImage: "plus.square.on.square") { programme.semaines.insert(Programme.copie(s), at: i + 1) }
                                if i > 0 { Button("Monter", systemImage: "arrow.up") { programme.semaines.swapAt(i, i - 1) } }
                                if i + 1 < programme.semaines.count { Button("Descendre", systemImage: "arrow.down") { programme.semaines.swapAt(i, i + 1) } }
                                Button("Supprimer", systemImage: "trash", role: .destructive) { programme.semaines.remove(at: i) }.disabled(programme.semaines.count < 2)
                            }
                            .labelStyle(.iconOnly).font(.title3).frame(width: 44, height: 44)
                        }
                    }
                    .listRowBackground(Teinte.surface)
                }
                Section { Button("Ajouter une semaine", systemImage: "plus") { programme.semaines.append(Semaine(jours: [JourProgramme(nom: "Jour 1")])) } }.listRowBackground(Teinte.surface)
            }
            .fondKaz()
            .navigationTitle(magasin.programme(programme.id) == nil ? "Nouveau programme" : "Modifier").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { if programme == initial { fermer() } else { abandon = true } } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer", action: enregistrer).disabled(!valide).accessibilityIdentifier("enregistrerProgramme") }
            }
            .confirmationDialog("Abandonner les changements ?", isPresented: $abandon, titleVisibility: .visible) { Button("Abandonner", role: .destructive) { fermer() } }
            .interactiveDismissDisabled(initial != nil && programme != initial)
            .onAppear { if initial == nil { initial = programme } }
        }
    }
    private var valide: Bool { !programme.nom.trimmingCharacters(in: .whitespaces).isEmpty && programme.semaines.contains { !$0.jours.isEmpty } }

    private func enregistrer() {
        var p = programme
        p.modele = nil
        p.nom = p.nom.trimmingCharacters(in: .whitespaces)
        magasin.enregistrer(p)
        // Le calendrier suit : titres à jour, et séances dont le jour a disparu retirées.
        let l = magasin.planning.filter { $0.ref.programmeID == p.id && $0.statut == .prevue }
        magasin.supprimer(prevues: l.filter { magasin.jour($0.ref) == nil })
        magasin.enregistrer(l.compactMap { s in magasin.jour(s.ref).map { var n = s; n.titre = $0.nom; return n } })
        fermer()
    }
}

struct EditeurJour: View {
    @Environment(Magasin.self) private var magasin
    @Binding var jour: JourProgramme
    @State private var ajouter = false
    @State private var minuteur = false

    var body: some View {
        Form {
            Section {
                TextField("Nom du jour", text: $jour.nom)
                Picker("Type", selection: Binding { jour.genre } set: { changer($0) }) { ForEach(GenreSeance.allCases, id: \.self) { Label($0.nom, systemImage: $0.icone).tag($0) } }
                if jour.genre == .musculation { Stepper("Échauffement : \(jour.echauffement) min", value: $jour.echauffement, in: 0...20) }
            }
            .listRowBackground(Teinte.surface)
            switch jour.genre {
            case .musculation: blocs
            case .mobilite:
                Section("Routine") {
                    Picker("Routine", selection: $jour.routine) { ForEach(magasin.routines) { r in Text("\(r.nom), \(Texte.dureeLongue(r.duree))").tag(Optional(r.id)) } }.pickerStyle(.inline).labelsHidden()
                }
                .listRowBackground(Teinte.surface)
            case .exterieur, .machine:
                Section("Séance") {
                    if jour.genre == .exterieur { Picker("Activité", selection: $jour.activite) { ForEach(Activite.allCases, id: \.self) { Text($0.nom).tag(Optional($0)) } } }
                    Menu("Choisir une séance guidée") {
                        ForEach(jour.genre == .exterieur ? SeanceGuidee.exterieur : SeanceGuidee.tapis + SeanceGuidee.machine) { g in Button(g.plan.nom) { jour.plan = g.plan } }
                    }
                }
                .listRowBackground(Teinte.surface)
                etapes
            case .intervalles:
                Section { Button("Régler le minuteur", systemImage: "slider.horizontal.3") { minuteur = true } }.listRowBackground(Teinte.surface)
                etapes
            }
        }
        .fondKaz()
        .navigationTitle(jour.nom).navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $ajouter) { ChoixExercice(titre: "Ajouter") { x in jour.blocs.append(Bloc([Prescription(exerciceID: x.id, series: 3, cible: Deroulement.cibleParDefaut(x), repos: 90)])) } }
        .sheet(isPresented: $minuteur) { NavigationStack { ReglageMinuteur(genre: jour.plan?.genre ?? .intervalles, bouton: "Utiliser") { jour.plan = $0; minuteur = false } } }
    }

    private func changer(_ g: GenreSeance) {
        jour.genre = g
        jour.activite = g == .exterieur ? (jour.activite ?? .course) : nil
        jour.routine = g == .mobilite ? (jour.routine ?? magasin.routines.first?.id) : nil
        switch g {
        case .exterieur: jour.plan = SeanceGuidee.exterieur[1].plan
        case .machine: jour.plan = SeanceGuidee.machine[0].plan
        case .intervalles: jour.plan = .minuteur(.intervalles, .defaut(.intervalles))
        default: jour.plan = nil
        }
    }

    @ViewBuilder private var etapes: some View {
        if let p = jour.plan { Section("Étapes, \(Texte.dureeLongue(Duree.estimer(jour, magasin.catalogue)))") { EtapesPlan(plan: p) }.listRowBackground(Teinte.surface) }
    }

    @ViewBuilder private var blocs: some View {
        ForEach($jour.blocs) { $b in
            let i = jour.blocs.firstIndex { $0.id == b.id } ?? 0
            Section {
                ForEach($b.prescriptions) { $p in LignePrescription(p: $p) }
                    .onDelete { b.prescriptions.remove(atOffsets: $0); if b.prescriptions.isEmpty { jour.blocs.removeAll { $0.id == b.id } } }
            } header: {
                HStack {
                    Text(b.nom)
                    Spacer()
                    Menu("Actions du bloc", systemImage: "ellipsis.circle") {
                        if i > 0 {
                            Button("Monter", systemImage: "arrow.up") { jour.blocs.swapAt(i, i - 1) }
                            Button("Enchaîner avec le précédent", systemImage: "link") { let l = b.prescriptions; jour.blocs[i - 1].prescriptions += l; jour.blocs.remove(at: i) }
                        }
                        if i + 1 < jour.blocs.count { Button("Descendre", systemImage: "arrow.down") { jour.blocs.swapAt(i, i + 1) } }
                        if b.prescriptions.count > 1 { Button("Séparer", systemImage: "scissors") { let l = b.prescriptions.map { Bloc([$0]) }; jour.blocs.replaceSubrange(i...i, with: l) } }
                        Button("Dupliquer", systemImage: "plus.square.on.square") { jour.blocs.insert(Bloc(b.prescriptions.map { var n = $0; n.id = UUID(); return n }), at: i + 1) }
                        Button("Supprimer", systemImage: "trash", role: .destructive) { jour.blocs.remove(at: i) }
                    }
                    .labelStyle(.iconOnly).font(.title3).frame(width: 44, height: 44)
                }
            }
            .listRowBackground(Teinte.surface)
        }
        Section {
            Button("Ajouter un exercice", systemImage: "plus") { ajouter = true }.accessibilityIdentifier("ajouterExercice")
        } footer: { Text("Durée estimée : \(Texte.dureeLongue(Duree.estimer(jour, magasin.catalogue))).") }
        .listRowBackground(Teinte.surface)
    }
}

private struct LignePrescription: View {
    @Environment(Magasin.self) private var magasin
    @Binding var p: Prescription
    @State private var ouvert = false
    var body: some View {
        DisclosureGroup(isExpanded: $ouvert) {
            Stepper("\(p.series) série\(p.series > 1 ? "s" : "")", value: $p.series, in: 1...12)
            if p.cible.duree != nil {
                Stepper("Durée : \(p.cible.duree ?? 30) s", value: Binding { p.cible.duree ?? 30 } set: { p.cible.duree = $0 }, in: 5...600, step: 5)
            } else if p.cible.distance != nil {
                Stepper("Distance : \(Texte.nombre(p.cible.distance ?? 30, 0)) m", value: Binding { p.cible.distance ?? 30 } set: { p.cible.distance = $0 }, in: 5...2000, step: 5)
            } else {
                Stepper("De \(p.cible.repsMin ?? 8) reps", value: Binding { p.cible.repsMin ?? 8 } set: { p.cible.repsMin = $0; p.cible.repsMax = max($0, p.cible.repsMax ?? $0) }, in: 1...100)
                Stepper("À \(p.cible.repsMax ?? 12) reps", value: Binding { p.cible.repsMax ?? 12 } set: { p.cible.repsMax = $0; p.cible.repsMin = min($0, p.cible.repsMin ?? $0) }, in: 1...100)
            }
            Stepper("Repos : \(Texte.duree(Double(p.repos)))", value: $p.repos, in: 0...600, step: 15)
            Picker("Type de série", selection: $p.type) { ForEach(TypeSerie.allCases.filter { $0 != .echauffement }, id: \.self) { Text($0.nom).tag($0) } }
            Text(p.type.aide).font(.footnote).foregroundStyle(Teinte.encreDouce)
            Picker("Effort visé", selection: $p.cible.rpe) { Text("Libre").tag(Double?.none); ForEach([6, 7, 7.5, 8, 8.5, 9, 9.5, 10], id: \.self) { Text("RPE \(Texte.nombre($0))").tag(Optional($0)) } }
            TextField("Note", text: $p.note, axis: .vertical)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(magasin.catalogue.nom(p.exerciceID)).font(.headline)
                Text("\(p.series) × \(p.cible.texte), repos \(Texte.duree(Double(p.repos)))").font(.subheadline).foregroundStyle(Teinte.encreDouce)
            }
        }
    }
}
