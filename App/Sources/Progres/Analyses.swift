import Charts
import KazFitCore
import SwiftUI

private let fr = Locale(identifier: "fr_FR")

/// Un carré par jour sur six mois. Les jours actifs portent aussi un relief, pas seulement une couleur.
struct ActiviteView: View {
    @Environment(Magasin.self) private var magasin
    var body: some View {
        let c = magasin.calendrier, debut = c.date(byAdding: .weekOfYear, value: -25, to: magasin.debutSemaine) ?? .now
        let par = Dictionary(grouping: magasin.seances.filter { $0.debut >= debut }) { c.startOfDay(for: $0.debut) }.mapValues { $0.reduce(0) { $0 + $1.duree } / 60 }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Valeur("\(par.count)", "Jours actifs en six mois", taille: 44)
                ForEach(mois(debut, c), id: \.self) { m in ligneMois(m, par, c) }
                HStack(spacing: 14) {
                    legende(0, "Repos"); legende(20, "Moins de 30 min"); legende(80, "Plus long")
                }
                .font(.footnote)
            }
            .padding(16)
        }
        .background(Teinte.fond)
        .navigationTitle("Activité").navigationBarTitleDisplayMode(.inline)
    }
    private func mois(_ d: Date, _ c: Calendar) -> [Date] {
        let fin = c.dateInterval(of: .month, for: .now)?.start ?? .now
        return (0..<6).compactMap { c.date(byAdding: .month, value: -$0, to: fin) }
    }
    private func ligneMois(_ m: Date, _ par: [Date: Double], _ c: Calendar) -> some View {
        let n = c.range(of: .day, in: .month, for: m)?.count ?? 30, vide = (c.component(.weekday, from: m) - c.firstWeekday + 7) % 7
        let jours = (0..<n).compactMap { c.date(byAdding: .day, value: $0, to: m) }
        let actifs = jours.filter { par[c.startOfDay(for: $0)] != nil }.count
        return VStack(alignment: .leading, spacing: 6) {
            Text("\(m.formatted(.dateTime.month(.wide).year().locale(fr))), \(actifs) jour\(actifs > 1 ? "s" : "")").font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(0..<vide, id: \.self) { _ in Color.clear.frame(height: 22) }
                ForEach(jours, id: \.self) { d in carre(par[c.startOfDay(for: d)] ?? 0) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.formatted(.dateTime.month(.wide).year().locale(fr))).accessibilityValue("\(actifs) jours actifs")
    }
    private func carre(_ minutes: Double) -> some View {
        RoundedRectangle(cornerRadius: 5).fill(minutes == 0 ? Teinte.creux : Teinte.lagon.opacity(minutes < 30 ? 0.45 : 1)).frame(height: 22)
            .overlay { if minutes > 0 { Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(minutes < 30 ? Teinte.encre : Teinte.surLagon) } }
    }
    private func legende(_ m: Double, _ t: String) -> some View { HStack(spacing: 6) { carre(m).frame(width: 26); Text(t).foregroundStyle(Teinte.encreDouce) } }
}

struct MusclesView: View {
    @Environment(Magasin.self) private var magasin
    @State private var semaines = 1
    var body: some View {
        let d = magasin.calendrier.date(byAdding: .weekOfYear, value: 1 - semaines, to: magasin.debutSemaine) ?? .now
        let s = Statistiques.series(magasin.seances.filter { $0.debut >= d }, magasin.catalogue).mapValues { $0 / Double(semaines) }
        let l = s.sorted { ($0.value, $1.key.nom) > ($1.value, $0.key.nom) }, max = l.first?.value ?? 1
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Picker("Période", selection: $semaines) { Text("Cette semaine").tag(1); Text("4 semaines").tag(4); Text("12 semaines").tag(12) }.pickerStyle(.segmented)
                if l.isEmpty { EtatVide("Pas de musculation sur cette période", icone: "figure.arms.open", "La carte se colore avec vos séries.") } else {
                    CarteMusculaire(intensites: s.mapValues { $0 / max }, hauteur: 300, description: "Carte de chaleur, muscles les plus travaillés : \(l.prefix(3).map(\.key.nom).joined(separator: ", "))")
                    Text(semaines == 1 ? "Séries par muscle" : "Séries par muscle et par semaine, en moyenne").font(.titreBloc)
                    VStack(spacing: 10) {
                        ForEach(l, id: \.key) { m, n in
                            HStack(spacing: 10) {
                                Text(m.nom).font(.subheadline).frame(width: 130, alignment: .leading)
                                GeometryReader { g in RoundedRectangle(cornerRadius: 4).fill(Teinte.flamboyant).frame(width: Swift.max(4, g.size.width * n / max)) }.frame(height: 12)
                                Text(Texte.nombre(n, 1)).font(.headline.monospacedDigit()).lineLimit(1).fixedSize().frame(minWidth: 44, alignment: .trailing)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    Text("Un muscle secondaire compte pour une demi-série. Repère courant : 10 à 20 séries par muscle et par semaine pour progresser.").font(.footnote).foregroundStyle(Teinte.encreDouce)
                }
            }
            .padding(16)
        }
        .background(Teinte.fond)
        .navigationTitle("Volume par muscle").navigationBarTitleDisplayMode(.inline)
    }
}

struct RecordsView: View {
    @Environment(Magasin.self) private var magasin
    @State private var texte = ""
    var body: some View {
        let t = Records.tous(magasin.seances, magasin.catalogue), q = Texte.normaliser(texte)
        let ids = t.keys.map { ($0, magasin.catalogue.nom($0)) }.filter { q.isEmpty || Texte.normaliser($0.1).contains(q) }.sorted { $0.1.localizedCompare($1.1) == .orderedAscending }
        List {
            ForEach(ids, id: \.0) { id, nom in
                Section(nom) {
                    ForEach((t[id] ?? [:]).values.sorted { $0.genre.nom < $1.genre.nom }) { r in
                        LabeledContent { Text(r.texte).font(.headline.monospacedDigit()).foregroundStyle(Teinte.encre) } label: {
                            Text(r.genre.nom)
                            Text(r.date.formatted(.dateTime.day().month(.wide).year().locale(fr)))
                        }
                    }
                }
                .listRowBackground(Teinte.surface)
            }
            Section { Text("1RM estimé : moyenne des formules d’Epley et de Brzycki, à partir de séries de 12 répétitions au plus. C’est une estimation, pas une charge à tenter seul.").font(.footnote).foregroundStyle(Teinte.encreDouce) }.listRowBackground(Color.clear)
        }
        .fondKaz()
        .overlay { if t.isEmpty { EtatVide("Pas encore de record", icone: "trophy", "Vos meilleures séries de musculation s’afficheront ici.") } }
        .searchable(text: $texte, prompt: "Exercice")
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle("Records").navigationBarTitleDisplayMode(.inline)
    }
}

struct ProgressionsView: View {
    @Environment(Magasin.self) private var magasin
    var body: some View {
        let n = magasin.seances.reduce(into: [String: Int]()) { r, s in for id in Set(s.exercices.map(\.exerciceID)) { r[id, default: 0] += 1 } }
        List {
            ForEach(n.sorted { ($0.value, $1.key) > ($1.value, $0.key) }, id: \.key) { id, k in
                NavigationLink { ProgressionExercice(id: id) } label: { LabeledContent(magasin.catalogue.nom(id), value: "\(k) séance\(k > 1 ? "s" : "")") }
            }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz()
        .overlay { if n.isEmpty { EtatVide("Aucun exercice enregistré", icone: "chart.xyaxis.line", "Faites une séance de musculation pour suivre votre progression.") } }
        .navigationTitle("Progression").navigationBarTitleDisplayMode(.inline)
    }
}

struct ProgressionExercice: View {
    enum Mesure: String { case unRM = "1RM estimé", charge = "Charge", volume = "Volume", reps = "Répétitions", duree = "Durée" }
    @Environment(Magasin.self) private var magasin
    @Environment(\.dynamicTypeSize) private var taille
    let id: String
    @State private var mesure: Mesure?
    @State private var choix: Date?
    var body: some View {
        let l = Statistiques.progression(id, magasin.seances, magasin.catalogue), x = magasin.catalogue.parID[id]
        let options: [Mesure] = x?.mesure == .duree ? [.duree] : (l.contains { $0.unRM != nil } ? [.unRM, .charge, .volume] : [.reps])
        let m = mesure ?? options[0]
        let p = l.compactMap { v in valeur(v, m).map { (v.date, $0) } }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if options.count > 1 { Picker("Mesure", selection: Binding { m } set: { mesure = $0 }) { ForEach(options, id: \.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented) }
                if let v = choix.flatMap({ c in p.min { abs($0.0.timeIntervalSince(c)) < abs($1.0.timeIntervalSince(c)) } }) ?? p.last {
                    Valeur(texte(v.1, m), v.0.formatted(.dateTime.day().month(.wide).year().locale(fr)), taille: 40)
                    Chart(p, id: \.0) { d, y in
                        LineMark(x: .value("Date", d), y: .value(m.rawValue, y)).foregroundStyle(Teinte.lagon).lineStyle(StrokeStyle(lineWidth: 2))
                        PointMark(x: .value("Date", d), y: .value(m.rawValue, y)).foregroundStyle(d == v.0 ? Teinte.flamboyant : Teinte.lagon).symbolSize(d == v.0 ? 120 : 50)
                            .accessibilityLabel(d.formatted(.dateTime.day().month(.wide).locale(fr))).accessibilityValue(texte(y, m))
                    }
                    .chartXSelection(value: $choix)
                    .chartYScale(domain: .automatic(includesZero: m == .volume))
                    .chartXScale(range: .plotDimension(padding: 8))
                    .chartXAxis { AxisMarks(values: Reperes.jours(p.map(\.0), large: taille.isAccessibilitySize)) { AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(fr)) } }
                    .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisGridLine().foregroundStyle(Teinte.trait); AxisValueLabel() } }
                    .frame(height: 240)
                    if p.count > 1, let a = p.first?.1, a > 0 { Text("\(texte(a, m)) au départ, soit \(v.1 >= a ? "+" : "−")\(Texte.nombre(abs(v.1 - a) / a * 100, 0))\u{00A0}%.").foregroundStyle(Teinte.encreDouce) }
                } else { EtatVide("Pas encore de données", icone: "chart.xyaxis.line", "Validez des séries de cet exercice.") }
            }
            .padding(16)
        }
        .background(Teinte.fond)
        .navigationTitle(magasin.catalogue.nom(id)).navigationBarTitleDisplayMode(.inline)
    }
    private func valeur(_ v: Statistiques.PointExercice, _ m: Mesure) -> Double? {
        switch m { case .unRM: v.unRM; case .charge: v.charge; case .volume: v.volume; case .reps: Double(v.reps); case .duree: Double(v.duree) }
    }
    private func texte(_ v: Double, _ m: Mesure) -> String {
        switch m { case .unRM, .charge: "\(Texte.nombre(v, 1)) kg"; case .volume: "\(Texte.nombre(v, 0)) kg"; case .reps: "\(Int(v)) reps"; case .duree: Texte.duree(v) }
    }
}

struct CourseView: View {
    @Environment(\.dynamicTypeSize) private var texte
    @Environment(Magasin.self) private var magasin
    @State private var records: [(nom: String, metres: Double, temps: Double, date: Date, id: UUID)]?
    var body: some View {
        let l = magasin.seances.filter { $0.genre == .exterieur }
        List {
            Section { GraphiqueSemaines(semaines: Statistiques.semaines(l, magasin.catalogue, nombre: 12, calendrier: magasin.calendrier), mesures: [.distance, .duree]) }.listRowBackground(Teinte.surface)
            Section {
                if let records {
                    ForEach(records, id: \.metres) { r in
                        NavigationLink { DetailSeance(id: r.id) } label: {
                            LabeledContent { VStack(alignment: texte.isAccessibilitySize ? .leading : .trailing) { Text(Texte.duree(r.temps)).font(.headline.monospacedDigit()).foregroundStyle(Teinte.encre); Text("\(Texte.allure(r.temps / r.metres * 1000)) /km").font(.footnote) } } label: { Text(r.nom); Text(r.date.formatted(.dateTime.day().month(.wide).year().locale(fr))) }
                        }
                    }
                    if records.isEmpty { Text("Courez au moins un kilomètre pour établir un premier temps.").foregroundStyle(Teinte.encreDouce) }
                } else { HStack(spacing: 12) { ProgressView(); Text("Recherche de vos meilleurs temps") } }
            } header: { Text("Meilleurs temps en course") } footer: { Text("Calculés dans vos sorties, sur une portion continue, sans pause ni trou de signal.") }
            .listRowBackground(Teinte.surface)
            Section("Sorties") { ForEach(l.prefix(30)) { s in NavigationLink { DetailSeance(id: s.id) } label: { LigneSeance(seance: s) } } }.listRowBackground(Teinte.surface)
        }
        .fondKaz()
        .overlay { if l.isEmpty { EtatVide("Aucune sortie", icone: "figure.run", "Vos courses, marches et sorties à vélo s’afficheront ici.").background(Teinte.fond) } }
        .navigationTitle("Course et extérieur").navigationBarTitleDisplayMode(.inline)
        .task {
            var t: [(id: UUID, date: Date, points: [PointGPS])] = []
            for s in l where s.cardio?.activite == .course || s.cardio?.activite == .trail {
                if let p = magasin.trace(s.id) { t.append((s.id, s.debut, p)) }
                await Task.yield()
                if Task.isCancelled { return }
            }
            let tout = t
            records = await Task.detached { Trace.records(tout) }.value
        }
    }
}

struct ChargeView: View {
    @Environment(Magasin.self) private var magasin
    var body: some View {
        let s = Statistiques.semaines(magasin.seances, magasin.catalogue, nombre: 12, calendrier: magasin.calendrier)
        let passe = s.dropLast().suffix(4).map(\.charge), m = passe.isEmpty ? 0 : passe.reduce(0, +) / Double(passe.count), v = s.last?.charge ?? 0
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                GraphiqueSemaines(semaines: s, mesures: [.charge])
                RangeeValeurs { Valeur(Texte.nombre(v, 0), "Cette semaine"); Valeur(Texte.nombre(m, 0), "Moyenne des 4 dernières") }
                if m > 0, v > m * 1.5 { Remarque(texte: "Cette semaine dépasse nettement votre habitude. Une hausse progressive est mieux tolérée : gardez du repos.", genre: .alerte) }
                else if let c = Progression.dechargeConseillee(magasin.seances, calendrier: magasin.calendrier) { Remarque(texte: c) }
                Text("Charge = durée en minutes × ressenti sur 10 (méthode de Foster). Sans ressenti noté, KazFit compte 5. C’est un repère pour comparer vos semaines entre elles, pas une mesure médicale.").font(.footnote).foregroundStyle(Teinte.encreDouce)
            }
            .padding(16)
        }
        .background(Teinte.fond)
        .navigationTitle("Charge").navigationBarTitleDisplayMode(.inline)
    }
}
