import KazFitCore
import SwiftUI

struct DemarrerView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    @Environment(Meneur.self) private var meneur
    @Environment(Routeur.self) private var routeur
    @State private var saisie = false

    var body: some View {
        List {
            if let s = magasin.active {
                Section { Button { routeur.seanceOuverte = true } label: { Label("Reprendre « \(s.titre) »", systemImage: "play.fill").font(.headline) }.accessibilityIdentifier("reprendreDemarrer") }.listRowBackground(Teinte.surface)
            }
            Section("Musculation") {
                NavigationLink { GenerateurView() } label: { ligne("Séance sur mesure", "Selon votre temps, votre matériel et votre fatigue", "wand.and.stars") }.accessibilityIdentifier("generateur")
                Button { libre() } label: { ligne("Séance libre", "Ajoutez les exercices au fur et à mesure", "dumbbell.fill") }.accessibilityIdentifier("seanceLibre")
                ForEach(recentes) { s in Button { refaire(s) } label: { ligne("Refaire « \(s.titre) »", "\(s.exercices.count) exercices, \(s.debut.formatted(.relative(presentation: .named).locale(Locale(identifier: "fr_FR"))))", "arrow.counterclockwise") } }
            }
            .listRowBackground(Teinte.surface)
            Section("Dehors") {
                ForEach(Activite.allCases, id: \.self) { a in NavigationLink { PreparerSortie(activite: a) } label: { Label(a.nom, systemImage: a.icone).frame(minHeight: 36) } }
            }
            .listRowBackground(Teinte.surface)
            Section("Cardio sur machine") {
                let ici = magasin.catalogue.equipements.filter { $0.categorie == .cardio && magasin.disponible.contains($0.id) }
                ForEach(ici) { e in NavigationLink { PreparerMachine(machine: e) } label: { Label(e.nom, systemImage: e.icone).frame(minHeight: 36) } }
                if ici.isEmpty { Text("Aucune machine de cardio dans « \(magasin.lieu?.nom ?? "ce lieu") ».").foregroundStyle(Teinte.encreDouce) }
                Button { saisie = true } label: { Label("Noter une séance déjà faite", systemImage: "square.and.pencil").frame(minHeight: 36) }
            }
            .listRowBackground(Teinte.surface)
            Section("Minuteurs") {
                ForEach(GenreMinuteur.allCases, id: \.self) { g in
                    NavigationLink {
                        ReglageMinuteur(genre: g, bouton: "Démarrer") { p in routeur.demarrer(magasin) { meneur.demarrer(Seance(genre: .intervalles, titre: p.nom, lieuID: magasin.lieu?.id), plan: p) } }
                    } label: { ligne(g.nom, g.aide, g.icone) }
                }
            }
            .listRowBackground(Teinte.surface)
            Section("Mobilité et respiration") {
                ForEach(Routine.Genre.allCases, id: \.self) { g in
                    NavigationLink { RoutinesView(genre: g) } label: { Label(g.nom, systemImage: g.icone).frame(minHeight: 36) }
                }
            }
            .listRowBackground(Teinte.surface)
        }
        .foregroundStyle(Teinte.encre)
        .fondKaz()
        .navigationTitle("Démarrer")
        .navigationDestination(for: String.self) { FicheExerciceView(id: $0) }
        .sheet(isPresented: $saisie) { SaisieCardio(machine: magasin.catalogue.equipements.first { $0.categorie == .cardio && magasin.disponible.contains($0.id) }?.id ?? "tapis") }
    }

    private func ligne(_ t: String, _ d: String, _ i: String) -> some View {
        Label { VStack(alignment: .leading, spacing: 2) { Text(t); Text(d).font(.footnote).foregroundStyle(Teinte.encreDouce) } } icon: { Image(systemName: i) }.frame(minHeight: 44)
    }
    /// Deux dernières séances de musculation différentes.
    private var recentes: [Seance] {
        Self.differentes(magasin.seances)
    }
    static func differentes(_ l: [Seance]) -> [Seance] {
        var r: [Seance] = []
        for s in l where r.count < 2 && s.genre == .musculation && !s.exercices.isEmpty && !r.contains(where: { $0.titre == s.titre }) { r.append(s) }
        return r
    }
    private func libre() { routeur.demarrer(magasin) { pilote.demarrer(Seance(titre: "Séance libre", lieuID: magasin.lieu?.id)) } }
    private func refaire(_ s: Seance) { Self.refaire(s, magasin, pilote, routeur) }
    static func refaire(_ s: Seance, _ magasin: Magasin, _ pilote: Pilote, _ routeur: Routeur) {
        routeur.demarrer(magasin) {
            let l = s.exercices.compactMap { e -> ExerciceSeance? in
                guard let x = magasin.catalogue.parID[e.exerciceID] else { return nil }
                var n = Deroulement.exercice(x, series: max(1, e.series.filter { $0.type != .echauffement }.count), cible: e.cible, repos: e.repos, groupe: e.groupe, note: e.note, methode: magasin.fiche(x.id).progression ?? magasin.reglages.progression, historique: magasin.seances, chargeur: magasin.chargeur(x))
                n.note = ""
                return n
            }
            pilote.demarrer(Seance(titre: s.titre, lieuID: magasin.lieu?.id, exercices: l))
        }
    }
}

// MARK: Générateur

struct GenerateurView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    @Environment(Meneur.self) private var meneur
    @Environment(Routeur.self) private var routeur
    @State private var minutes = 45
    @State private var accent = Generateur.Accent.complet
    @State private var objectif = Objectif.forme
    @State private var muscles: Set<Muscle> = []
    @State private var fatigue = true
    @State private var graine: UInt64 = 1
    @State private var pret = false

    private var demande: Generateur.Demande {
        let m = magasin, r = m.reglages
        return Generateur.Demande(objectif: objectif, minutes: minutes, niveau: r.niveau, materiel: m.disponible, accent: accent, muscles: muscles, zones: r.zones,
                                  recuperation: fatigue ? Statistiques.recuperation(Array(m.seances.prefix(30)), m.catalogue) : [:],
                                  recents: Set(m.seances.prefix(2).flatMap { $0.exercices.map(\.exerciceID) }), favoris: m.favoris, graine: graine)
    }

    var body: some View {
        let r = pret ? Generateur.generer(demande, magasin.catalogue) : nil
        List {
            Section {
                Compteur(titre: "minutes", valeur: "\(minutes)") { minutes = max(10, minutes - 5) } plus: { minutes = min(120, minutes + 5) }
                Picker("Accent", selection: $accent) { ForEach(Generateur.Accent.allCases, id: \.self) { Text($0.nom).tag($0) } }
                Picker("Objectif", selection: $objectif) { ForEach(Objectif.allCases, id: \.self) { Text($0.nom).tag($0) } }
                Toggle("Ménager les muscles fatigués", isOn: $fatigue)
                NavigationLink { ScrollView { ChoixMultiple(options: Muscle.allCases, choix: $muscles, nom: \.nom).padding(16) }.background(Teinte.fond).navigationTitle("Muscles à viser") } label: {
                    LabeledContent("Muscles à viser", value: muscles.isEmpty ? "Équilibre" : "\(muscles.count)")
                }
            } footer: { Text("Matériel : \(magasin.lieu?.nom ?? "tout"). Niveau : \(magasin.reglages.niveau.nom.lowercased()).") }
            .listRowBackground(Teinte.surface)
            if let r {
                Section("Proposition, \(Texte.dureeLongue(r.secondes))") {
                    Text(r.explication).font(.subheadline)
                    ForEach(r.jour.blocs) { b in
                        ForEach(b.prescriptions) { p in
                            NavigationLink(value: p.exerciceID) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(magasin.catalogue.nom(p.exerciceID)).font(.headline)
                                    Text("\(p.series) × \(p.cible.texte)\(b.prescriptions.count > 1 ? ", \(b.nom.lowercased())" : "")").font(.subheadline).foregroundStyle(Teinte.encreDouce)
                                }
                            }
                        }
                    }
                    Button("Proposer autre chose", systemImage: "arrow.triangle.2.circlepath") { graine &+= 1 }
                }
                .listRowBackground(Teinte.surface)
            } else if pret { Section { Remarque(texte: "Aucune séance possible avec ces choix. Élargissez les muscles visés ou vérifiez le matériel du lieu.", genre: .alerte) }.listRowBackground(Teinte.surface) }
        }
        .fondKaz()
        .navigationTitle("Sur mesure").navigationBarTitleDisplayMode(.inline)
        .actionEnBas {
            Button("Commencer", systemImage: "play.fill") { if let r { Lanceur.lancer(r.jour, magasin, pilote, meneur, routeur) } }.buttonStyle(.principal).disabled(r == nil).accessibilityIdentifier("commencerGeneree")
        }
        .onAppear { if !pret { minutes = magasin.reglages.minutes; objectif = magasin.reglages.objectif; graine = UInt64(Date.now.timeIntervalSince1970 / 86_400); pret = true } }
    }
}

// MARK: Sortie et machine

struct PreparerSortie: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Meneur.self) private var meneur
    @Environment(Routeur.self) private var routeur
    let activite: Activite
    @State private var guidee: String?

    var body: some View {
        List {
            Section {
                switch meneur.localisation.etat {
                case .autorise: Label("GPS prêt", systemImage: "location.fill")
                case .approximatif: Remarque(texte: "Position approximative : la distance ne sera pas fiable. Activez « Position exacte » dans Réglages.", genre: .alerte)
                case .refuse: Remarque(texte: "Position refusée : seul le temps sera mesuré.", genre: .alerte)
                case .inconnu: Remarque(texte: "Au départ, iOS demandera l’accès à votre position. Choisissez « Lorsque l’app est active » : le suivi continue écran verrouillé.")
                }
                Toggle("Pause automatique", isOn: magasin.lier(\.pauseAuto))
                Toggle("Annonces à chaque tour", isOn: magasin.lier(\.annonceKm))
                NavigationLink { CapteursView() } label: { Label("Ceinture cardio", systemImage: "heart.fill") }
            }
            .listRowBackground(Teinte.surface)
            if magasin.reglages.meteo { Section("Météo") { MeteoVue() }.listRowBackground(Teinte.surface) }
            if activite != .velo {
                Section("Séance guidée") {
                    choix(nil, "Sortie libre", "Sans consigne")
                    ForEach(SeanceGuidee.exterieur) { g in choix(g.id, g.plan.nom, g.resume) }
                }
                .listRowBackground(Teinte.surface)
                if let g = plan { Section("Étapes") { EtapesPlan(plan: g) }.listRowBackground(Teinte.surface) }
            }
        }
        .fondKaz()
        .navigationTitle(activite.nom).navigationBarTitleDisplayMode(.inline)
        .actionEnBas { Button("Partir", systemImage: "play.fill", action: partir).buttonStyle(.principal).accessibilityIdentifier("partir") }
        .onAppear { meneur.localisation.demander() }
    }
    private var plan: PlanIntervalles? { SeanceGuidee.exterieur.first { $0.id == guidee }?.plan }
    private func choix(_ id: String?, _ t: String, _ d: String) -> some View {
        Button { guidee = id } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) { Text(t).foregroundStyle(Teinte.encre); Text(d).font(.footnote).foregroundStyle(Teinte.encreDouce) }
                Spacer()
                if guidee == id { Image(systemName: "checkmark").fontWeight(.bold).foregroundStyle(Teinte.flamboyant) }
            }
            .frame(minHeight: 44).contentShape(.rect)
        }
        .accessibilityAddTraits(guidee == id ? .isSelected : [])
    }
    private func partir() {
        let p = plan
        routeur.demarrer(magasin) {
            meneur.demarrer(Seance(genre: .exterieur, titre: p?.nom ?? activite.nom, cardio: ResumeCardio(activite: activite)), plan: p, activite: activite)
        }
    }
}

struct PreparerMachine: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Meneur.self) private var meneur
    @Environment(Routeur.self) private var routeur
    let machine: Equipement
    @State private var guidee: String?
    private var guidees: [SeanceGuidee] { machine.id.hasPrefix("tapis") ? SeanceGuidee.tapis + SeanceGuidee.machine.prefix(1) : SeanceGuidee.machine }

    var body: some View {
        List {
            Section {
                NavigationLink { CapteursView() } label: { Label("Ceinture ou machine Bluetooth", systemImage: "sensor.tag.radiowaves.forward.fill") }
            } footer: { Text("Facultatif. KazFit lit les mesures ; vous gardez toujours la main sur les commandes de la machine.") }
            .listRowBackground(Teinte.surface)
            Section("Séance") {
                Picker("Séance", selection: $guidee) {
                    Text("Libre").tag(String?.none)
                    ForEach(guidees) { g in VStack(alignment: .leading) { Text(g.plan.nom); Text(g.resume).font(.footnote).foregroundStyle(Teinte.encreDouce) }.tag(Optional(g.id)) }
                }
                .pickerStyle(.inline).labelsHidden()
            }
            .listRowBackground(Teinte.surface)
            if let p = plan { Section("Étapes, \(Texte.dureeLongue(p.duree))") { EtapesPlan(plan: p) }.listRowBackground(Teinte.surface) }
        }
        .fondKaz()
        .navigationTitle(machine.nom).navigationBarTitleDisplayMode(.inline)
        .actionEnBas {
            Button("Commencer", systemImage: "play.fill") {
                let p = plan
                routeur.demarrer(magasin) { meneur.demarrer(Seance(genre: .machine, titre: p?.nom ?? machine.nom, lieuID: magasin.lieu?.id, cardio: ResumeCardio(machineID: machine.id)), plan: p, machineID: machine.id) }
            }
            .buttonStyle(.principal)
        }
    }
    private var plan: PlanIntervalles? { guidees.first { $0.id == guidee }?.plan }
}

// MARK: Minuteurs

struct ReglageMinuteur: View {
    let genre: GenreMinuteur
    let bouton: String
    let choisi: (PlanIntervalles) -> Void
    @State private var r: PlanIntervalles.Reglage
    init(genre: GenreMinuteur, bouton: String, choisi: @escaping (PlanIntervalles) -> Void) {
        self.genre = genre; self.bouton = bouton; self.choisi = choisi
        let d = UserDefaults.standard.data(forKey: "minuteur-\(genre.rawValue)").flatMap { try? JSONDecoder().decode(PlanIntervalles.Reglage.self, from: $0) }
        _r = State(initialValue: d ?? .defaut(genre))
    }
    private var plan: PlanIntervalles { .minuteur(genre, r) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(genre.aide).foregroundStyle(Teinte.encreDouce)
                Valeur(Texte.duree(plan.duree), "Durée totale", taille: 64)
                VStack(spacing: 16) {
                    switch genre {
                    case .amrap, .forTime: temps(genre == .amrap ? "durée" : "temps limite", \.effort, pas: 60, min: 60, max: 5400)
                    case .emom:
                        temps("intervalle", \.effort, pas: 15, min: 15, max: 600)
                        tours
                    default:
                        temps("effort", \.effort, pas: 5, min: 5, max: 1800)
                        temps("repos", \.repos, pas: 5, min: 0, max: 900)
                        tours
                        Compteur(titre: r.series > 1 ? "séries" : "série", valeur: "\(r.series)") { r.series = max(1, r.series - 1) } plus: { r.series = min(20, r.series + 1) }
                        if r.series > 1 { temps("repos entre les séries", \.reposSeries, pas: 15, min: 0, max: 900) }
                    }
                    temps("préparation", \.preparation, pas: 5, min: 0, max: 60)
                }
                .bloc()
                Button("Remettre les valeurs habituelles") { r = .defaut(genre) }.frame(minHeight: 44)
            }
            .padding(16)
        }
        .background(Teinte.fond)
        .navigationTitle(genre.nom).navigationBarTitleDisplayMode(.inline)
        .actionEnBas {
            Button(bouton) {
                UserDefaults.standard.set(try? JSONEncoder().encode(r), forKey: "minuteur-\(genre.rawValue)")
                choisi(plan)
            }
            .buttonStyle(.principal).accessibilityIdentifier("lancerMinuteur")
        }
    }
    private var tours: some View { Compteur(titre: r.tours > 1 ? "tours" : "tour", valeur: "\(r.tours)") { r.tours = max(1, r.tours - 1) } plus: { r.tours = min(100, r.tours + 1) } }
    private func temps(_ t: String, _ k: WritableKeyPath<PlanIntervalles.Reglage, Double>, pas: Double, min a: Double, max b: Double) -> some View {
        Compteur(titre: t, valeur: Texte.duree(r[keyPath: k])) { r[keyPath: k] = max(a, r[keyPath: k] - pas) } plus: { r[keyPath: k] = min(b, r[keyPath: k] + pas) }
    }
}

// MARK: Mobilité

struct RoutinesView: View {
    @Environment(Magasin.self) private var magasin
    let genre: Routine.Genre
    var body: some View {
        List {
            if genre == .echauffement, let j = magasin.prochaine.flatMap({ magasin.jour($0.ref) }), let r = Self.conseil(j, magasin) {
                Section("Pour « \(j.nom) »") { ligne(r) }.listRowBackground(Teinte.surface)
            }
            Section { ForEach(magasin.routines.filter { $0.genre == genre }) { ligne($0) } }.listRowBackground(Teinte.surface)
        }
        .fondKaz()
        .navigationTitle(genre.nom).navigationBarTitleDisplayMode(.inline)
    }
    static func conseil(_ j: JourProgramme, _ m: Magasin) -> Routine? {
        let g = j.exercices.compactMap { m.catalogue.parID[$0]?.muscles.first?.groupe }
        return g.isEmpty ? nil : Routine.echauffement(pour: g, parmi: m.routines)
    }
    private func ligne(_ r: Routine) -> some View {
        NavigationLink { RoutineView(routine: r) } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(r.nom).font(.headline)
                Text(r.resume).font(.subheadline).foregroundStyle(Teinte.encreDouce)
                Text(Texte.dureeLongue(r.duree)).font(.footnote.weight(.semibold))
            }
            .padding(.vertical, 4)
        }
    }
}

struct RoutineView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Meneur.self) private var meneur
    @Environment(Routeur.self) private var routeur
    let routine: Routine
    var body: some View {
        List {
            Section { Text(routine.resume); LabeledContent("Durée", value: Texte.dureeLongue(routine.duree)) }.listRowBackground(Teinte.surface)
            Section("\(routine.etapes.count) étapes") {
                ForEach(Array(routine.etapes.enumerated()), id: \.offset) { _, e in
                    NavigationLink(value: e.exerciceID) { LabeledContent(magasin.catalogue.nom(e.exerciceID), value: "\(e.duree) s\(e.deuxCotes ? " par côté" : "")") }
                }
            }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz()
        .navigationTitle(routine.nom).navigationBarTitleDisplayMode(.inline)
        .actionEnBas {
            Button("Commencer", systemImage: "play.fill") {
                routeur.demarrer(magasin) { meneur.demarrer(Seance(genre: .mobilite, titre: routine.nom, lieuID: magasin.lieu?.id), plan: routine.plan(magasin.catalogue.nom)) }
            }
            .buttonStyle(.principal)
        }
    }
}
