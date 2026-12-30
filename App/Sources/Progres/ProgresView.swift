import Charts
import KazFitCore
import SwiftUI

private let fr = Locale(identifier: "fr_FR")

struct ProgresView: View {
    @Environment(Magasin.self) private var magasin
    var body: some View {
        Group {
            if magasin.seances.isEmpty {
                EtatVide("Vos progrès apparaîtront ici", icone: "chart.line.uptrend.xyaxis", "Terminez une première séance pour voir vos volumes, vos records et votre régularité.")
                    .toolbar { if magasin.reglages.suiviCorps { NavigationLink("Corps") { CorpsView() } } }
            } else { contenu }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Teinte.fond)
        .navigationTitle("Progrès")
        .navigationDestination(for: String.self) { FicheExerciceView(id: $0) }
    }

    private var contenu: some View {
        let c = magasin.calendrier, l = magasin.seances
        let s = Statistiques.semaines(l, magasin.catalogue, nombre: 12, calendrier: c)
        let suite = Statistiques.serieHebdo(l, objectif: magasin.reglages.jours, calendrier: c)
        return List {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    RangeeValeurs {
                        Valeur("\(l.count)", "Séances au total")
                        Valeur("\(suite)", suite > 1 ? "Semaines d’affilée" : "Semaine d’affilée")
                    }
                    Text("Objectif de \(magasin.reglages.jours) séance\(magasin.reglages.jours > 1 ? "s" : "") par semaine. Les jours de repos comptent comme normaux.").font(.footnote).foregroundStyle(Teinte.encreDouce)
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(Teinte.surface)
            Section { GraphiqueSemaines(semaines: s) }.listRowBackground(Teinte.surface)
            Section {
                lien("Historique", "clock.arrow.circlepath") { HistoriqueView() }
                lien("Calendrier d’activité", "square.grid.3x3.fill") { ActiviteView() }
                lien("Volume par muscle", "figure.arms.open") { MusclesView() }
                lien("Records", "trophy.fill") { RecordsView() }
                lien("Progression par exercice", "chart.xyaxis.line") { ProgressionsView() }
                lien("Course et extérieur", "figure.run") { CourseView() }
                lien("Charge d’entraînement", "gauge.with.dots.needle.67percent") { ChargeView() }
                if magasin.reglages.suiviCorps { lien("Suivi du corps", "lock.fill") { CorpsView() } }
            }
            .listRowBackground(Teinte.surface)
            Section("Dernières séances") {
                ForEach(l.prefix(3)) { s in NavigationLink { DetailSeance(id: s.id) } label: { LigneSeance(seance: s) } }
            }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz()
    }
    private func lien<V: View>(_ t: String, _ i: String, @ViewBuilder _ v: @escaping () -> V) -> some View {
        NavigationLink { v() } label: { Label(t, systemImage: i).foregroundStyle(Teinte.encre).frame(minHeight: 36) }
    }
}

/// Une mesure à la fois, un seul axe. Toucher une barre donne sa valeur exacte.
struct GraphiqueSemaines: View {
    enum Mesure: String, CaseIterable { case duree = "Durée", volume = "Volume", distance = "Distance", charge = "Charge" }
    let semaines: [Statistiques.SemaineStat]
    var mesures = [Mesure.duree, .volume, .distance]
    @State private var mesure: Mesure?
    @State private var choix: Date?
    private var m: Mesure { mesure ?? mesures[0] }
    private func valeur(_ s: Statistiques.SemaineStat) -> Double { switch m { case .duree: s.duree / 60; case .volume: s.volume; case .distance: s.distance / 1000; case .charge: s.charge } }
    private func texte(_ s: Statistiques.SemaineStat) -> String {
        switch m {
        case .duree: Texte.dureeLongue(s.duree)
        case .volume: "\(Texte.nombre(s.volume, 0)) kg"
        case .distance: "\(Texte.km(s.distance)) km"
        case .charge: "\(Texte.nombre(s.charge, 0)) points"
        }
    }
    var body: some View {
        let vue = choix.flatMap { d in semaines.last { $0.debut <= d } } ?? semaines.last
        VStack(alignment: .leading, spacing: 12) {
            if mesures.count > 1 { Picker("Mesure", selection: Binding { m } set: { mesure = $0 }) { ForEach(mesures, id: \.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented) }
            if let v = vue { Valeur(texte(v), "Semaine du \(v.debut.formatted(.dateTime.day().month(.wide).locale(fr)))") }
            if semaines.allSatisfy({ valeur($0) == 0 }) { Text("Rien à montrer sur ces 12 semaines.").foregroundStyle(Teinte.encreDouce).frame(maxWidth: .infinity, minHeight: 140) } else {
                Chart(semaines) { s in
                    BarMark(x: .value("Semaine", s.debut, unit: .weekOfYear), y: .value(m.rawValue, valeur(s)), width: .ratio(0.7))
                        .foregroundStyle(s.id == vue?.id ? Teinte.lagon : Teinte.lagon.opacity(0.45)).cornerRadius(4)
                        .accessibilityLabel("Semaine du \(s.debut.formatted(.dateTime.day().month(.wide).locale(fr)))").accessibilityValue(texte(s))
                }
                .chartXSelection(value: $choix)
                .chartXAxis { AxisMarks(values: Reperes.mois(semaines.map(\.debut))) { AxisValueLabel(format: .dateTime.month(.abbreviated).locale(fr)) } }
                .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) { AxisGridLine().foregroundStyle(Teinte.trait); AxisValueLabel() } }
                .frame(height: 170)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: Historique

struct LigneSeance: View {
    @Environment(Magasin.self) private var magasin
    let seance: Seance
    private var resume: String {
        var t = [Texte.dureeLongue(seance.duree)]
        if let d = seance.cardio?.distance, d > 0 { t.append("\(Texte.km(d)) km") }
        if seance.genre == .musculation { t.append("\(seance.seriesFaites) séries") }
        return t.joined(separator: ", ")
    }
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: seance.cardio?.activite?.icone ?? seance.genre.icone).font(.title3).foregroundStyle(Teinte.lagon).colonneIcone(34)
            VStack(alignment: .leading, spacing: 2) {
                Text(seance.titre).font(.headline).foregroundStyle(Teinte.encre)
                Text(seance.debut.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(fr))).font(.subheadline).foregroundStyle(Teinte.encreDouce)
                Text(resume).font(.subheadline.monospacedDigit()).foregroundStyle(Teinte.encre)
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}

struct HistoriqueView: View {
    @Environment(Magasin.self) private var magasin
    @State private var texte = ""
    @State private var genre: GenreSeance?
    @State private var importer = false
    @State private var saisie = false
    @State private var erreur: String?

    private var liste: [Seance] {
        let q = Texte.normaliser(texte)
        return magasin.seances.filter { s in
            (genre == nil || s.genre == genre) && (q.isEmpty || Texte.normaliser(s.titre + " " + s.note).contains(q) || s.exercices.contains { Texte.normaliser(magasin.catalogue.nom($0.exerciceID)).contains(q) })
        }
    }
    var body: some View {
        let l = liste, c = magasin.calendrier
        let mois = Dictionary(grouping: l) { c.dateInterval(of: .month, for: $0.debut)?.start ?? $0.debut }.sorted { $0.key > $1.key }
        List {
            ForEach(mois, id: \.key) { m, s in
                Section(m.formatted(.dateTime.month(.wide).year().locale(fr))) { ForEach(s) { x in NavigationLink { DetailSeance(id: x.id) } label: { LigneSeance(seance: x) } } }.listRowBackground(Teinte.surface)
            }
        }
        .fondKaz()
        .overlay { if l.isEmpty { texte.isEmpty ? AnyView(EtatVide("Aucune séance", icone: "clock", "Rien ne correspond à ce filtre.")) : AnyView(ContentUnavailableView.search(text: texte)) } }
        .searchable(text: $texte, prompt: "Séance, exercice, note")
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle("Historique").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu("Filtrer", systemImage: genre == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill") {
                Picker("Genre", selection: $genre) { Text("Tout").tag(GenreSeance?.none); ForEach(GenreSeance.allCases, id: \.self) { Label($0.nom, systemImage: $0.icone).tag(Optional($0)) } }
            }
            Menu("Ajouter", systemImage: "plus") {
                Button("Importer un GPX", systemImage: "square.and.arrow.down") { importer = true }
                Button("Cardio déjà fait", systemImage: "square.and.pencil") { saisie = true }
            }
        }
        .fileImporter(isPresented: $importer, allowedContentTypes: [.init(importedAs: "com.topografix.gpx"), .xml]) { r in
            if case .success(let u) = r { do { try ImportGPX.importer(u, magasin) } catch { erreur = error.localizedDescription } }
        }
        .sheet(isPresented: $saisie) { SaisieCardio(machine: "tapis") }
        .alert("Import impossible", isPresented: Binding { erreur != nil } set: { if !$0 { erreur = nil } }) { Button("OK") {} } message: { Text(erreur ?? "") }
    }
}

enum ImportGPX {
    enum Probleme: LocalizedError {
        case sansDates, doublon
        var errorDescription: String? { self == .doublon ? "Cette sortie est déjà dans votre historique." : "Ce tracé ne contient pas d’heures : KazFit ne peut pas en tirer une séance." }
    }
    @discardableResult static func importer(_ u: URL, _ m: Magasin) throws -> Seance {
        let ouvert = u.startAccessingSecurityScopedResource()
        defer { if ouvert { u.stopAccessingSecurityScopedResource() } }
        let g = try GPX.lire(Data(contentsOf: u))
        guard g.dates, let a = g.points.first, let z = g.points.last, z.t > a.t else { throw Probleme.sansDates }
        guard !m.seances.contains(where: { $0.genre == .exterieur && abs($0.debut.timeIntervalSince(a.t)) < 5 }) else { throw Probleme.doublon }
        let activite = g.activite ?? .course
        var s = Suivi(activite: activite, pauseAuto: true, tourAuto: m.reglages.tourAuto), troncon = g.points[0].troncon
        for p in g.points {
            if p.troncon != troncon { s.pause(); s.reprendre(); troncon = p.troncon }
            s.ajouter(p)
        }
        var x = Seance(genre: .exterieur, titre: g.nom ?? activite.nom, debut: a.t, fin: z.t, cardio: s.resume())
        x.kcal = Calories.estimer(x, poids: m.poids).rounded()
        m.enregistrer(x)
        m.enregistrer(trace: s.points, pour: x.id, date: x.debut)
        return x
    }
}

// MARK: Détail

struct DetailSeance: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    @Environment(Routeur.self) private var routeur
    @Environment(\.dismiss) private var fermer
    let id: UUID
    @State private var trace: [PointGPS]?
    @State private var supprimer = false
    @State private var modifier = false
    @State private var partage: Partageable?
    @State private var masque = true

    var body: some View {
        if let s = magasin.seances.first(where: { $0.id == id }) { contenu(s) } else { EtatVide("Séance supprimée", icone: "trash", "Elle n’existe plus.") }
    }
    private func contenu(_ s: Seance) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("\(s.debut.formatted(.dateTime.weekday(.wide).day().month(.wide).year().hour().minute().locale(fr)))\(magasin.lieu(s.lieuID).map { ", \($0.nom)" } ?? "")").foregroundStyle(Teinte.encreDouce)
                if let trace, trace.count > 1 { CarteParcours(points: trace).frame(height: 300).clipShape(.rect(cornerRadius: 18)) }
                ResumeSeance(seance: s)
                if !s.note.isEmpty { Text(s.note).bloc() }
                if let t = s.cardio?.tours, !t.isEmpty { ToursView(tours: t, total: t.count, velo: s.cardio?.activite == .velo) }
                if let trace, trace.compactMap(\.alt).count > 10 { ProfilAltitude(points: trace) }
                ForEach(s.exercices) { e in
                    let x = magasin.catalogue.parID[e.exerciceID]
                    VStack(alignment: .leading, spacing: 6) {
                        NavigationLink { FicheExerciceView(id: e.exerciceID) } label: { HStack { Text(magasin.catalogue.nom(e.exerciceID)).font(.titreBloc).multilineTextAlignment(.leading); Spacer(); Image(systemName: "chevron.right").font(.footnote) }.frame(minHeight: 44) }.buttonStyle(.plain)
                        ForEach(Array(e.series.enumerated()), id: \.element.id) { k, v in
                            HStack {
                                Text(v.type.sigle ?? "\(e.series[..<k].filter { $0.type != .echauffement }.count + 1)").foregroundStyle(Teinte.encreDouce).frame(width: 30, alignment: .leading)
                                Text(v.resume(x?.mesure ?? .reps)).fontWeight(.semibold)
                                Spacer()
                                if let r = v.rpe { Text("RPE \(Texte.nombre(r))").foregroundStyle(Teinte.encreDouce) }
                            }
                            .monospacedDigit()
                        }
                        if e.douleur == true { Remarque(texte: "Arrêté à cause d’une douleur.", genre: .alerte) }
                        if !e.note.isEmpty { Text(e.note).font(.subheadline).foregroundStyle(Teinte.encreDouce) }
                    }
                }
            }
            .padding(16)
        }
        .background(Teinte.fond)
        .navigationTitle(s.titre).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu("Actions", systemImage: "ellipsis") {
                if !s.exercices.isEmpty { Button("Refaire", systemImage: "arrow.counterclockwise") { DemarrerView.refaire(s, magasin, pilote, routeur) } }
                Button("Modifier", systemImage: "pencil") { modifier = true }
                Button("Partager une image", systemImage: "square.and.arrow.up") { image(s) }
                if let trace, trace.count > 1 {
                    Toggle("Masquer départ et arrivée", isOn: $masque)
                    Button("Exporter en GPX", systemImage: "map") { gpx(s, trace) }
                }
                Button("Supprimer", systemImage: "trash", role: .destructive) { supprimer = true }
            }
        }
        .onAppear { if trace == nil, s.genre == .exterieur { trace = magasin.trace(id) } }
        .sheet(item: $partage) { FeuillePartage(url: $0.url) }
        .sheet(isPresented: $modifier) { EditeurSeance(seance: s) }
        .confirmationDialog("Supprimer cette séance ?", isPresented: $supprimer, titleVisibility: .visible) { Button("Supprimer", role: .destructive) { magasin.supprimer(s); fermer() } } message: { Text("Elle disparaîtra aussi de vos statistiques.") }
    }

    private func partageable(_ t: [PointGPS]) -> [PointGPS] { masque ? Trace.masquer(t, metres: magasin.reglages.masquage) : t }
    private func gpx(_ s: Seance, _ t: [PointGPS]) {
        let u = URL.temporaryDirectory.appending(path: "KazFit-\(s.debut.formatted(.iso8601.year().month().day())).gpx")
        guard (try? Data(GPX.ecrire(partageable(t), nom: s.titre, activite: s.cardio?.activite ?? .course).utf8).write(to: u)) != nil else { return }
        partage = Partageable(url: u)
    }
    private func image(_ s: Seance) {
        let r = ImageRenderer(content: ImagePartage(seance: s, volume: Force.volume(s, magasin.catalogue), points: trace.map(partageable) ?? []))
        r.scale = 3
        let u = URL.temporaryDirectory.appending(path: "KazFit-seance.png")
        guard let d = r.uiImage?.pngData(), (try? d.write(to: u)) != nil else { return }
        partage = Partageable(url: u)
    }
}

/// Image à partager : le tracé seul, sans carte ni adresse.
private struct ImagePartage: View {
    let seance: Seance
    let volume: Double
    let points: [PointGPS]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 4) { ForEach(0..<7, id: \.self) { _ in Pendant().fill(Color(uiColor: UIColor(hex: 0xFF6B4A))).frame(height: 26) } }
            Text(seance.titre).font(.system(size: 34, weight: .heavy)).fontWidth(.condensed)
            Text(seance.debut.formatted(.dateTime.day().month(.wide).year().locale(fr))).opacity(0.7)
            if points.count > 1 { Parcours(troncons: Trace.alleger(points, max: 600)).stroke(Color(uiColor: UIColor(hex: 0x4FD0C4)), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)).frame(height: 190).padding(10) }
            HStack(alignment: .top) {
                valeur(Texte.duree(seance.duree), "Durée")
                if let d = seance.cardio?.distance, d > 0 { valeur("\(Texte.km(d)) km", "Distance") } else if volume > 0 { valeur("\(Texte.nombre(volume, 0)) kg", "Volume") }
            }
            Text("KazFit").font(.headline).opacity(0.7)
        }
        .foregroundStyle(.white).padding(26).frame(width: 360, alignment: .leading).background(Color(uiColor: UIColor(hex: 0x0B1413)))
    }
    private func valeur(_ v: String, _ l: String) -> some View { VStack(alignment: .leading) { Text(v).font(.chiffre(34)); Text(l).font(.footnote).opacity(0.7) }.frame(maxWidth: .infinity, alignment: .leading) }
}

nonisolated private struct Parcours: Shape {
    let troncons: [[PointGPS]]
    func path(in r: CGRect) -> Path {
        let l = troncons.flatMap { $0 }
        guard let a = l.map(\.lat).min(), let b = l.map(\.lat).max(), let c = l.map(\.lon).min(), let d = l.map(\.lon).max() else { return Path() }
        let k = cos((a + b) / 2 * .pi / 180), large = max((d - c) * k, 1e-9), haut = max(b - a, 1e-9), e = min(r.width / large, r.height / haut)
        var p = Path()
        for t in troncons where t.count > 1 {
            p.addLines(t.map { CGPoint(x: r.midX + (($0.lon - (c + d) / 2) * k) * e, y: r.midY - ($0.lat - (a + b) / 2) * e) })
        }
        return p
    }
}

private struct ProfilAltitude: View {
    let points: [PointGPS]
    private struct P: Identifiable { var id: Int; var km: Double; var alt: Double }
    private var l: [P] {
        var d = 0.0, r: [P] = [], avant: PointGPS?
        let pas = max(1, points.count / 200)
        for (i, p) in points.enumerated() {
            if let a = avant, a.troncon == p.troncon { d += a.distance(p) }
            avant = p
            if i % pas == 0, let a = p.alt { r.append(P(id: i, km: d / 1000, alt: a)) }
        }
        return r
    }
    var body: some View {
        let l = l, bas = (l.map(\.alt).min() ?? 0) - 5
        VStack(alignment: .leading, spacing: 8) {
            Text("Altitude").font(.titreBloc)
            Chart(l) { p in
                AreaMark(x: .value("Kilomètres", p.km), yStart: .value("Bas", bas), yEnd: .value("Altitude", p.alt)).foregroundStyle(Teinte.lagon.opacity(0.18))
                LineMark(x: .value("Kilomètres", p.km), y: .value("Altitude", p.alt)).foregroundStyle(Teinte.lagon).lineStyle(StrokeStyle(lineWidth: 2))
            }
            .chartYScale(domain: bas...((l.map(\.alt).max() ?? 10) + 5))
            .chartXAxisLabel("km").chartYAxisLabel("m")
            .frame(height: 140)
        }
    }
}

/// Correction d'une séance enregistrée.
struct EditeurSeance: View {
    @Environment(Magasin.self) private var magasin
    @Environment(\.dismiss) private var fermer
    @State var seance: Seance
    @State private var ressenti = 6
    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("Titre", text: $seance.titre); TextField("Note", text: $seance.note, axis: .vertical); ChoixRessenti(valeur: $ressenti) }.listRowBackground(Teinte.surface)
                if seance.cardio?.machineID != nil { Section("Mesures") { ChampsCardio(machine: seance.cardio?.machineID ?? "", resume: Binding { seance.cardio ?? ResumeCardio() } set: { seance.cardio = $0 }) }.listRowBackground(Teinte.surface) }
                ForEach($seance.exercices) { $e in
                    Section(magasin.catalogue.nom(e.exerciceID)) {
                        ForEach($e.series) { $s in
                            HStack {
                                champ("Charge", unite: "kg", Binding { s.charge } set: { s.charge = $0 })
                                if s.duree != nil { champ("Durée", unite: "s", Binding { s.duree.map(Double.init) } set: { s.duree = $0.map { Int($0) } }) }
                                else { champ("Répétitions", unite: "reps", Binding { s.reps.map(Double.init) } set: { s.reps = $0.map { Int($0) } }) }
                            }
                        }
                        .onDelete { e.series.remove(atOffsets: $0) }
                    }
                    .listRowBackground(Teinte.surface)
                }
            }
            .fondKaz()
            .navigationTitle("Modifier").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        seance.ressenti = ressenti
                        seance.exercices.removeAll { $0.series.isEmpty && $0.douleur != true }
                        seance.kcal = Calories.estimer(seance, poids: magasin.poids).rounded()
                        magasin.enregistrer(seance)
                        fermer()
                    }
                }
            }
            .onAppear { ressenti = seance.ressenti ?? 6 }
        }
    }
    private func champ(_ nom: String, unite: String, _ v: Binding<Double?>) -> some View {
        HStack(spacing: 4) {
            TextField("–", value: v, format: .number.locale(fr)).keyboardType(.decimalPad).multilineTextAlignment(.trailing).font(.headline.monospacedDigit()).accessibilityLabel(nom)
            Text(unite).foregroundStyle(Teinte.encreDouce)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
    }
}
