import Charts
import KazFitCore
import LocalAuthentication
import PhotosUI
import SwiftUI

private let fr = Locale(identifier: "fr_FR")

/// Poids, mensurations et photos. Entièrement facultatif, masqué tant que l'option est éteinte.
struct CorpsView: View {
    @Environment(\.dynamicTypeSize) private var taille
    @Environment(Magasin.self) private var magasin
    @State private var genre = MesureCorps.Genre.poids
    @State private var ajouter = false
    var body: some View {
        let l = magasin.mesures.filter { $0.genre == genre }.sorted { $0.date < $1.date }
        List {
            Section {
                Picker("Mesure", selection: $genre) { ForEach(MesureCorps.Genre.allCases, id: \.self) { Text($0.nom).tag($0) } }
                if let d = l.last {
                    Valeur(Texte.nombre(d.valeur, 1), d.date.formatted(.dateTime.day().month(.wide).year().locale(fr)), unite: d.genre.unite, taille: 40)
                    if l.count > 1 {
                        Chart(l) { m in
                            LineMark(x: .value("Date", m.date), y: .value(genre.nom, m.valeur)).foregroundStyle(Teinte.lagon).lineStyle(StrokeStyle(lineWidth: 2))
                            PointMark(x: .value("Date", m.date), y: .value(genre.nom, m.valeur)).foregroundStyle(Teinte.lagon).symbolSize(50)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .chartXScale(range: .plotDimension(padding: 8))
                        .chartXAxis { AxisMarks(values: Reperes.jours(l.map(\.date), large: taille.isAccessibilitySize)) { AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(fr)) } }
                        .frame(height: 180)
                    }
                } else { Text("Aucune mesure pour l’instant.").foregroundStyle(Teinte.encreDouce) }
                Button("Ajouter une mesure", systemImage: "plus") { ajouter = true }
            }
            .listRowBackground(Teinte.surface)
            Section { NavigationLink { PhotosView() } label: { Label("Photos de suivi", systemImage: "photo.on.rectangle.angled") } }.listRowBackground(Teinte.surface)
            if !l.isEmpty {
                Section("Historique") {
                    ForEach(l.reversed()) { m in LabeledContent(m.date.formatted(.dateTime.day().month(.wide).year().locale(fr)), value: "\(Texte.nombre(m.valeur, 1)) \(m.genre.unite)") }
                        .onDelete { i in let r = Array(l.reversed()); for k in i { magasin.supprimer(r[k]) } }
                }
                .listRowBackground(Teinte.surface)
            }
        }
        .fondKaz()
        .navigationTitle("Suivi du corps").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $ajouter) { NouvelleMesure(genre: genre) }
    }
}

private struct NouvelleMesure: View {
    @Environment(Magasin.self) private var magasin
    @Environment(\.dismiss) private var fermer
    let genre: MesureCorps.Genre
    @State private var valeur: Double?
    @State private var date = Date.now
    var body: some View {
        NavigationStack {
            Form {
                HStack { TextField(genre.nom, value: $valeur, format: .number.locale(fr)).keyboardType(.decimalPad).font(.title2.monospacedDigit()); Text(genre.unite) }.listRowBackground(Teinte.surface)
                DatePicker("Date", selection: $date, in: ...Date.now).listRowBackground(Teinte.surface)
                if let v = valeur, !genre.plage.contains(v) { Remarque(texte: "Valeur attendue entre \(Int(genre.plage.lowerBound)) et \(Int(genre.plage.upperBound)) \(genre.unite).", genre: .alerte).listRowBackground(Teinte.surface) }
            }
            .fondKaz()
            .navigationTitle(genre.nom).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") { if let valeur { magasin.enregistrer(MesureCorps(genre: genre, valeur: valeur, date: date)); fermer() } }.disabled(valeur.map { !genre.plage.contains($0) } ?? true) }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Photos gardées dans l'app seulement, jamais dans la photothèque ni dans l'export sauf choix explicite.
struct PhotosView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(\.scenePhase) private var phase
    @State private var ouvert = false
    @State private var photos: [PhotoSuivi] = []
    @State private var choix: PhotosPickerItem?
    @State private var appareil = false
    @State private var grande: PhotoSuivi?
    @State private var erreur: String?

    var body: some View {
        Group {
            if ouvert || !magasin.reglages.verrouPhotos { galerie } else {
                EtatVide(titre: "Photos verrouillées", icone: "faceid", texte: erreur ?? "Elles restent dans KazFit, sur cet iPhone.") { Button("Déverrouiller") { Task { await deverrouiller() } }.buttonStyle(.borderedProminent) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Teinte.fond)
        .navigationTitle("Photos").navigationBarTitleDisplayMode(.inline)
        .task { if magasin.reglages.verrouPhotos { await deverrouiller() } else { photos = magasin.photos() } }
        .onChange(of: phase) { _, p in if p == .background, magasin.reglages.verrouPhotos { ouvert = false; photos = []; grande = nil } }
    }
    private var galerie: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 14) {
                ForEach(photos) { p in
                    Button { grande = p } label: {
                        VStack(alignment: .leading) {
                            if let i = UIImage(data: p.image) { Image(uiImage: i).resizable().scaledToFit().clipShape(.rect(cornerRadius: 12)) }
                            Text(p.date.formatted(.dateTime.day().month(.wide).year().locale(fr))).font(.footnote).foregroundStyle(Teinte.encre)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Photo du \(p.date.formatted(.dateTime.day().month(.wide).year().locale(fr)))")
                    .contextMenu { Button("Supprimer", systemImage: "trash", role: .destructive) { supprimer(p) } }
                }
            }
            .padding(16)
        }
        .overlay { if photos.isEmpty { EtatVide("Aucune photo", icone: "camera", "Ajoutez-en une seulement si cela vous aide.") } }
        .toolbar {
            if UIImagePickerController.isSourceTypeAvailable(.camera) { Button("Prendre une photo", systemImage: "camera") { appareil = true } }
            PhotosPicker(selection: $choix, matching: .images) { Label("Choisir une photo", systemImage: "plus") }
        }
        .onChange(of: choix) { _, c in
            Task {
                if let d = try? await c?.loadTransferable(type: Data.self), let i = Photo.reduire(d) { ajouter(i) }
                choix = nil
            }
        }
        .fullScreenCover(isPresented: $appareil) { PriseDeVue { if let d = Photo.reduire($0) { ajouter(d) } }.ignoresSafeArea() }
        .sheet(item: $grande) { p in
            NavigationStack {
                Group { if let i = UIImage(data: p.image) { Image(uiImage: i).resizable().scaledToFit() } }
                    .frame(maxWidth: .infinity, maxHeight: .infinity).background(Teinte.fond)
                    .navigationTitle(p.date.formatted(.dateTime.day().month(.wide).year().locale(fr))).navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Fermer") { grande = nil } }
                        ToolbarItem(placement: .destructiveAction) { Button("Supprimer", systemImage: "trash", role: .destructive) { supprimer(p); grande = nil } }
                    }
            }
        }
    }
    private func ajouter(_ d: Data) { magasin.enregistrer(PhotoSuivi(image: d)); photos = magasin.photos() }
    private func supprimer(_ p: PhotoSuivi) { magasin.supprimer(p); photos = magasin.photos() }
    private func deverrouiller() async {
        guard !ouvert else { return }
        let c = LAContext()
        var e: NSError?
        // Repli sur le code de l'iPhone. Sans code du tout, il n'y a rien à vérifier.
        guard c.canEvaluatePolicy(.deviceOwnerAuthentication, error: &e) else { ouvert = true; photos = magasin.photos(); return }
        do {
            ouvert = try await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Voir vos photos de suivi")
            if ouvert { photos = magasin.photos() }
        } catch { erreur = "Déverrouillage annulé." }
    }
}
