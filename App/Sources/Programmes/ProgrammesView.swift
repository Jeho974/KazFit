import KazFitCore
import SwiftUI

/// Une adresse de navigation propre aux programmes, pour ne pas la confondre avec un exercice.
struct AdresseProgramme: Hashable { var id: UUID }

struct ProgrammesView: View {
    @Environment(Magasin.self) private var magasin
    @State private var objectif: Objectif?
    @State private var niveau: Niveau?
    @State private var faisables = false
    @State private var creer: Programme?

    var body: some View {
        List {
            if let p = magasin.programme(magasin.reglages.programmeActif) {
                Section("En cours") { NavigationLink(value: AdresseProgramme(id: p.id)) { ProgrammeActif(programme: p) } }.listRowBackground(Teinte.surface)
            }
            Section {
                NavigationLink { CalendrierView() } label: { Label("Calendrier", systemImage: "calendar") }
                NavigationLink { AssistantProgramme() } label: { Label("Créer avec l’assistant", systemImage: "wand.and.stars") }
                Button { creer = Self.vide } label: { Label { Text("Créer un programme vide").foregroundStyle(Teinte.encre) } icon: { Image(systemName: "square.and.pencil") } }.accessibilityIdentifier("creerProgramme")
            }
            .listRowBackground(Teinte.surface)
            let miens = magasin.programmes.filter { $0.id != magasin.reglages.programmeActif }
            if !miens.isEmpty {
                Section("Mes programmes") { ForEach(miens) { p in NavigationLink(value: AdresseProgramme(id: p.id)) { LigneProgramme(programme: p) } } }.listRowBackground(Teinte.surface)
            }
            Section {
                Flux {
                    menu("Objectif", objectif?.nom) { Picker("Objectif", selection: $objectif) { Text("Tous").tag(Objectif?.none); ForEach(Objectif.allCases, id: \.self) { Text($0.nom).tag(Optional($0)) } } }
                    menu("Niveau", niveau?.nom) { Picker("Niveau", selection: $niveau) { Text("Tous").tag(Niveau?.none); ForEach(Niveau.allCases, id: \.self) { Text($0.nom).tag(Optional($0)) } } }
                    Pastille("Faisable ici", choisie: faisables) { faisables.toggle() }
                }
                .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
            let l = magasin.fournis.filter { (objectif == nil || $0.objectif == objectif) && (niveau == nil || $0.niveau == niveau) && (!faisables || ici($0)) }
            Section("\(l.count) programmes fournis") {
                ForEach(l) { p in NavigationLink(value: AdresseProgramme(id: p.id)) { LigneProgramme(programme: p) } }
                if l.isEmpty { Text("Aucun programme ne correspond. Retirez un filtre, ou essayez l’assistant.").foregroundStyle(Teinte.encreDouce) }
            }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz()
        .navigationTitle("Programmes")
        .navigationDestination(for: AdresseProgramme.self) { ProgrammeView(id: $0.id) }
        .navigationDestination(for: String.self) { FicheExerciceView(id: $0) }
        .sheet(item: $creer) { p in EditeurProgramme(programme: p) }
    }

    private static var vide: Programme {
        Programme(nom: "", resume: "", objectif: .forme, niveau: .debutant, semaines: [Semaine(jours: [JourProgramme(nom: "Jour 1")])])
    }
    private func ici(_ p: Programme) -> Bool { p.exercices.allSatisfy { magasin.catalogue.parID[$0]?.faisable(avec: magasin.disponible) ?? true } }
    private func menu<C: View>(_ t: String, _ v: String?, @ViewBuilder _ c: () -> C) -> some View {
        Menu { c() } label: {
            HStack(spacing: 5) { Text(v ?? t); Image(systemName: "chevron.down").font(.caption.weight(.bold)) }
                .font(.system(.subheadline, weight: .semibold)).foregroundStyle(v == nil ? Teinte.encre : Teinte.fond)
                .padding(.horizontal, 14).frame(minHeight: 44).background(v == nil ? Teinte.creux : Teinte.encre, in: .capsule)
        }
        .accessibilityLabel(t).accessibilityValue(v ?? "Tous")
    }
}

struct LigneProgramme: View {
    let programme: Programme
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(programme.nom).font(.headline)
            Text(programme.resume).font(.subheadline).foregroundStyle(Teinte.encreDouce)
            Text("\(programme.niveau.nom), \(programme.semaines.count) semaines, \(programme.joursParSemaine) jour\(programme.joursParSemaine > 1 ? "s" : "")").font(.footnote.weight(.semibold))
        }
        .padding(.vertical, 4)
    }
}

private struct ProgrammeActif: View {
    @Environment(Magasin.self) private var magasin
    let programme: Programme
    var body: some View {
        let l = magasin.planning.filter { $0.ref.programmeID == programme.id }, faites = l.filter { $0.statut == .faite }.count
        VStack(alignment: .leading, spacing: 8) {
            Text(programme.nom).font(.titreBloc)
            if !l.isEmpty { ProgressView(value: Double(faites), total: Double(l.count)) { Text("\(faites) séance\(faites > 1 ? "s" : "") sur \(l.count)").font(.subheadline).foregroundStyle(Teinte.encreDouce) } }
        }
        .padding(.vertical, 4)
    }
}

struct ProgrammeView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    @Environment(Meneur.self) private var meneur
    @Environment(Routeur.self) private var routeur
    @Environment(\.dismiss) private var fermer
    let id: UUID
    @State private var semaine = 0
    @State private var planifier = false
    @State private var editer: Programme?
    @State private var supprimer = false

    private var fourni: Programme? { magasin.fournis.first { $0.id == id } }
    private var programme: Programme? { magasin.programme(id) ?? fourni }

    var body: some View {
        if let p = programme { contenu(p) } else { EtatVide("Programme supprimé", icone: "trash", "Il n’existe plus.") }
    }

    private func contenu(_ p: Programme) -> some View {
        let actif = magasin.reglages.programmeActif == p.id
        let s = min(semaine, max(0, p.semaines.count - 1))
        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if !p.resume.isEmpty { Text(p.resume).foregroundStyle(Teinte.encreDouce) }
                RangeeValeurs {
                    Valeur("\(p.semaines.count)", "Semaines")
                    Valeur("\(p.joursParSemaine)", "Jours par semaine")
                    Valeur(Texte.dureeLongue(p.semaines.first?.jours.map { Duree.estimer($0, magasin.catalogue) }.max() ?? 0), "Au plus")
                }
                Text("\(p.objectif.nom), \(p.niveau.nom.lowercased()). \(p.progression.nom).").font(.subheadline)
                if p.semaines.count > 1 {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(p.semaines.indices, id: \.self) { i in Pastille(p.semaines[i].decharge ? "S\(i + 1), décharge" : "S\(i + 1)", choisie: i == s) { semaine = i } }
                        }
                    }
                    .scrollIndicators(.hidden).contentMargins(.horizontal, 16, for: .scrollContent).padding(.horizontal, -16)
                }
                if p.semaines.indices.contains(s) {
                    ForEach(Array(p.semaines[s].jours.enumerated()), id: \.element.id) { k, j in
                        VStack(alignment: .leading, spacing: 12) {
                            Text(j.nom).font(.titreBloc)
                            ApercuJour(jour: j)
                            HStack(spacing: 10) {
                                NavigationLink { JourView(jour: j) } label: { Text("Détail") }
                                Button("Faire maintenant") { Lanceur.lancer(j, ref: magasin.programme(p.id) == nil ? nil : RefProgramme(programmeID: p.id, semaine: s, jour: k), magasin, pilote, meneur, routeur) }
                            }
                            .buttonStyle(.secondaire)
                        }
                        .bloc()
                    }
                }
            }
            .padding(16)
        }
        .background(Teinte.fond)
        .navigationTitle(p.nom).navigationBarTitleDisplayMode(.inline)
        .actionEnBas {
            if actif { Button("Modifier le calendrier") { planifier = true }.buttonStyle(.secondaire) }
            else { Button("Suivre ce programme") { planifier = true }.buttonStyle(.principal).accessibilityIdentifier("suivreProgramme") }
        }
        .toolbar {
            Menu("Actions", systemImage: "ellipsis") {
                if fourni == nil { Button("Modifier", systemImage: "pencil") { editer = p } }
                Button(fourni == nil ? "Dupliquer" : "Copier et modifier", systemImage: "plus.square.on.square") { editer = p.copie(nom: "\(p.nom), copie") }
                if actif { Button("Arrêter ce programme", systemImage: "stop.circle") { arreter(p) } }
                if fourni == nil { Button("Supprimer", systemImage: "trash", role: .destructive) { supprimer = true } }
            }
        }
        .sheet(isPresented: $planifier) { PlanifierView(programme: p) }
        .sheet(item: $editer) { EditeurProgramme(programme: $0) }
        .confirmationDialog("Supprimer « \(p.nom) » ?", isPresented: $supprimer, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) { arreter(p); magasin.supprimer(p); fermer() }
        } message: { Text("Les séances déjà faites restent dans votre historique.") }
    }
    private func arreter(_ p: Programme) {
        magasin.supprimer(prevues: magasin.planning.filter { $0.ref.programmeID == p.id && $0.statut == .prevue })
        if magasin.reglages.programmeActif == p.id { magasin.regler { $0.programmeActif = nil } }
        Task { await Rappels.actualiser(magasin) }
    }
}

/// Contenu détaillé d'une journée.
struct JourView: View {
    @Environment(Magasin.self) private var magasin
    let jour: JourProgramme
    private struct Groupe: Identifiable { var id: UUID; var nom: String; var prescriptions: [Prescription] }
    /// Les exercices seuls qui se suivent partagent une section ; un superset garde la sienne.
    private var groupes: [Groupe] {
        var r: [Groupe] = []
        for b in jour.blocs {
            if b.prescriptions.count == 1, r.last?.nom == "Exercices" { r[r.count - 1].prescriptions += b.prescriptions }
            else { r.append(Groupe(id: b.id, nom: b.prescriptions.count == 1 ? "Exercices" : b.nom, prescriptions: b.prescriptions)) }
        }
        return r
    }
    var body: some View {
        List {
            if let r = jour.routine.flatMap({ id in magasin.routines.first { $0.id == id } }) {
                Section(r.nom) { ForEach(Array(r.etapes.enumerated()), id: \.offset) { _, e in LabeledContent(magasin.catalogue.nom(e.exerciceID), value: Texte.dureeLongue(Double(e.duree)) + (e.deuxCotes ? " par côté" : "")) } }.listRowBackground(Teinte.surface)
            }
            if let p = jour.plan { Section("Étapes") { EtapesPlan(plan: p) }.listRowBackground(Teinte.surface) }
            ForEach(groupes) { g in
                Section(g.nom) {
                    ForEach(g.prescriptions) { p in
                        NavigationLink(value: p.exerciceID) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(magasin.nom(p.exerciceID)).font(.headline)
                                Text("\(p.series) × \(p.cible.texte), repos \(Texte.duree(Double(p.repos)))").font(.subheadline).foregroundStyle(Teinte.encreDouce)
                                if !p.note.isEmpty { Text(p.note).font(.footnote) }
                            }
                        }
                    }
                }
                .listRowBackground(Teinte.surface)
            }
        }
        .fondKaz()
        .navigationTitle(jour.nom).navigationBarTitleDisplayMode(.inline)
    }
}

/// Étapes d'un plan, avec les répétitions regroupées.
struct EtapesPlan: View {
    let plan: PlanIntervalles
    private struct Ligne: Identifiable { var id: Int; var fois: Int; var segments: [Segment] }
    private var lignes: [Ligne] {
        var r: [Ligne] = [], i = 0
        let s = plan.segments
        func meme(_ a: Segment, _ b: Segment) -> Bool { a.genre == b.genre && a.duree == b.duree && a.distance == b.distance && (a.libelle == b.libelle || a.libelle.hasPrefix("Minute") || a.libelle.hasPrefix("Round")) }
        while i < s.count {
            // Cherche une paire effort-récupération, puis une étape seule, qui se répète.
            var pris = false
            for n in [2, 1] where i + n <= s.count {
                var fois = 1
                while i + (fois + 1) * n <= s.count, (0..<n).allSatisfy({ meme(s[i + $0], s[i + fois * n + $0]) }) { fois += 1 }
                if fois > 1 {
                    r.append(Ligne(id: i, fois: fois, segments: Array(s[i..<(i + n)])))
                    i += fois * n
                    pris = true
                    break
                }
            }
            if !pris { r.append(Ligne(id: i, fois: 1, segments: [s[i]])); i += 1 }
        }
        return r
    }
    var body: some View {
        ForEach(lignes) { l in
            VStack(alignment: .leading, spacing: 4) {
                if l.fois > 1 { Text("\(l.fois) fois").font(.headline) }
                ForEach(l.segments) { s in
                    HStack(alignment: .firstTextBaseline) {
                        Text(s.texteBut).font(.headline.monospacedDigit()).frame(minWidth: 70, alignment: .leading)
                        VStack(alignment: .leading) {
                            Text(s.libelle)
                            if !s.consigne.isEmpty { Text(s.consigne).font(.footnote).foregroundStyle(Teinte.encreDouce) }
                        }
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// Choix des jours et de la date de départ.
struct PlanifierView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Routeur.self) private var routeur
    @Environment(\.dismiss) private var fermer
    let programme: Programme
    @State private var jours: Set<Int> = []
    @State private var debut = Date.now
    @State private var heure = Date.now
    @State private var rappels = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Flux { ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { j in Pastille(Self.nom(j), choisie: jours.contains(j)) { if jours.contains(j) { jours.remove(j) } else { jours.insert(j) } } } }.padding(.vertical, 4)
                } header: { Text("Jours d’entraînement") } footer: {
                    if jours.count < programme.joursParSemaine { Text("Ce programme prévoit \(programme.joursParSemaine) séances par semaine : avec \(jours.count) jour\(jours.count > 1 ? "s" : ""), chaque semaine du programme s’étalera davantage.") }
                }
                .listRowBackground(Teinte.surface)
                Section {
                    DatePicker("À partir du", selection: $debut, in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date)
                    DatePicker("Vers", selection: $heure, displayedComponents: .hourAndMinute)
                    Toggle("Me rappeler les séances", isOn: $rappels)
                }
                .listRowBackground(Teinte.surface)
            }
            .fondKaz()
            .navigationTitle("Planifier").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } } }
            .actionEnBas { Button("Lancer le programme") { Task { await lancer() } }.buttonStyle(.principal).disabled(jours.isEmpty).accessibilityIdentifier("lancerProgramme") }
            .onAppear {
                let r = magasin.reglages
                jours = r.joursSemaine.count >= programme.joursParSemaine ? r.joursSemaine : Set(Calendrier.repartition(programme.joursParSemaine))
                heure = Calendar.current.date(bySettingHour: r.heure, minute: 0, second: 0, of: .now) ?? .now
                rappels = r.rappels
            }
        }
    }
    static func nom(_ j: Int) -> String { ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."][(j - 1) % 7] }

    private func lancer() async {
        // Un programme fourni devient une copie personnelle, modifiable.
        let p = magasin.programme(programme.id) ?? programme.copie()
        magasin.enregistrer(p)
        // Les séances à venir de l'ancien programme sont retirées, les séances faites restent.
        magasin.supprimer(prevues: magasin.planning.filter { $0.statut == .prevue })
        let c = magasin.calendrier, hm = c.dateComponents([.hour, .minute], from: heure)
        let faites = Set(magasin.planning.filter { $0.ref.programmeID == p.id }.map(\.ref))
        let l = Calendrier.planifier(p, debut: debut, jours: jours, heure: hm.hour ?? 18, calendrier: c).filter { !faites.contains($0.ref) }
            .map { var s = $0; s.date.addTimeInterval(Double(hm.minute ?? 0) * 60); return s }
        magasin.enregistrer(l)
        let j = jours, h = hm.hour ?? 18
        magasin.regler { $0.programmeActif = p.id; $0.joursSemaine = j; $0.heure = h; $0.jours = min(j.count, p.joursParSemaine) }
        if rappels != magasin.reglages.rappels {
            let ok = rappels ? await Rappels.autoriser() : false
            magasin.regler { $0.rappels = ok }
        }
        await Rappels.actualiser(magasin)
        magasin.actualiserWidget()
        fermer()
        routeur.onglet = .aujourdhui
    }
}

/// Programme construit par règles à partir du profil et du lieu actif.
struct AssistantProgramme: View {
    @Environment(Magasin.self) private var magasin
    @State private var semaines = 6
    @State private var graine: UInt64 = 1
    @State private var propose: Programme?
    @State private var planifier = false
    @State private var editer: Programme?

    var body: some View {
        Form {
            Section {
                Picker("Objectif", selection: magasin.lier(\.objectif)) { ForEach(Objectif.allCases, id: \.self) { Text($0.nom).tag($0) } }
                Picker("Niveau", selection: magasin.lier(\.niveau)) { ForEach(Niveau.allCases, id: \.self) { Text($0.nom).tag($0) } }
                Stepper("\(magasin.reglages.jours) séance\(magasin.reglages.jours > 1 ? "s" : "") par semaine", value: magasin.lier(\.jours), in: 1...6)
                Stepper("\(magasin.reglages.minutes) minutes", value: magasin.lier(\.minutes), in: 10...120, step: 5)
                Stepper("\(semaines) semaines", value: $semaines, in: 1...16)
                LabeledContent("Matériel", value: magasin.lieu?.nom ?? "Tout")
            } footer: { Text("Le lieu actif se change dans Aujourd’hui.") }
            .listRowBackground(Teinte.surface)
            if let p = propose {
                Section("Proposition") {
                    Text(p.resume)
                    ForEach(p.semaines.first?.jours ?? []) { j in VStack(alignment: .leading, spacing: 6) { Text(j.nom).font(.headline); ApercuJour(jour: j, complet: true) }.padding(.vertical, 4) }
                    Button("Une autre version", systemImage: "arrow.triangle.2.circlepath") { graine &+= 1; proposer() }
                    Button("Modifier avant de lancer", systemImage: "pencil") { editer = p }
                }
                .listRowBackground(Teinte.surface)
            }
        }
        .fondKaz()
        .navigationTitle("Assistant").navigationBarTitleDisplayMode(.inline)
        .actionEnBas {
            if propose == nil { Button("Proposer un programme", action: proposer).buttonStyle(.principal) } else { Button("Suivre ce programme") { planifier = true }.buttonStyle(.principal) }
        }
        .onChange(of: magasin.reglages) { propose = nil }
        .onChange(of: semaines) { propose = nil }
        .sheet(isPresented: $planifier) { if let propose { PlanifierView(programme: propose) } }
        .sheet(item: $editer) { EditeurProgramme(programme: $0) }
    }
    private func proposer() {
        let r = magasin.reglages
        propose = Generateur.programme(objectif: r.objectif, niveau: r.niveau, jours: r.jours, minutes: r.minutes, materiel: magasin.disponible, zones: r.zones, semaines: semaines, graine: graine, magasin.catalogue)
    }
}
