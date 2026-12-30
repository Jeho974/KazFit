import KazFitCore
import SwiftUI

struct SauvegardeView: View {
    @Environment(Magasin.self) private var magasin
    @State private var avecPhotos = false
    @State private var travail = false
    @State private var choisir = false
    @State private var lue: Lue?
    @State private var message: String?
    @State private var erreur = false
    @State private var partage: Partageable?
    @State private var fichiers: [Sauvegardes.Fichier] = []

    struct Lue: Identifiable { let id = UUID(); var sauvegarde: Sauvegarde }

    var body: some View {
        List {
            Section {
                Button { Task { await exporter() } } label: { Label("Exporter une sauvegarde", systemImage: "square.and.arrow.up") }
                if magasin.reglages.suiviCorps { Toggle("Inclure les photos de suivi", isOn: $avecPhotos) }
                if let d = magasin.reglages.derniereSauvegarde { LabeledContent("Dernier export", value: d.formatted(date: .long, time: .shortened)) }
            } footer: {
                Text("Une réinstallation ou un changement de signature peut effacer vos données. Enregistrez régulièrement ce fichier dans Fichiers.")
            }
            .listRowBackground(Teinte.surface)
            Section {
                Button("Restaurer depuis un fichier", systemImage: "square.and.arrow.down") { choisir = true }
            } footer: { Text("Vous verrez un aperçu avant toute modification.") }
            .listRowBackground(Teinte.surface)
            if let message { Section { Remarque(texte: message, genre: erreur ? .alerte : .info) }.listRowBackground(Teinte.surface) }
            Section {
                ForEach(fichiers) { f in
                    Button { Task { await ouvrir(f.url) } } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(f.date.formatted(date: .long, time: .shortened)).foregroundStyle(Teinte.encre)
                            Text("\(f.url.lastPathComponent.hasPrefix("KazFit-avant") ? "Avant une restauration" : "Automatique"), \(Int64(f.taille).formatted(.byteCount(style: .file)))").font(.footnote).foregroundStyle(Teinte.encreDouce)
                        }
                    }
                    .accessibilityIdentifier("fichierSauvegarde")
                }
                if fichiers.isEmpty { Text("La première sera créée quand vous quitterez l’app après une séance.").foregroundStyle(Teinte.encreDouce) }
            } header: { Text("Sauvegardes sur cet iPhone") } footer: {
                Text("KazFit garde les \(Sauvegardes.nombreGarde) dernières, une par jour au plus, sans les photos. Elles sont visibles dans Fichiers, dossier KazFit.")
            }
            .listRowBackground(Teinte.surface)
            Section {
                Button("Exporter les séances en CSV", systemImage: "tablecells") { exporterCSV() }.disabled(magasin.seances.isEmpty)
            } header: { Text("Tableur") } footer: { Text(magasin.seances.isEmpty ? "Disponible après votre première séance." : "S’ouvre dans Numbers ou Excel. Les courses s’exportent en GPX depuis leur fiche.") }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz()
        .navigationTitle("Sauvegarde").navigationBarTitleDisplayMode(.inline)
        .disabled(travail)
        .overlay { if travail { ProgressView().controlSize(.large) } }
        .onAppear { fichiers = magasin.sauvegardes.liste() }
        .fileImporter(isPresented: $choisir, allowedContentTypes: [.json]) { r in
            switch r {
            case .success(let u): Task { await ouvrir(u) }
            case .failure(let e): dire(e.localizedDescription, erreur: true)
            }
        }
        .sheet(item: $lue) { l in
            RestaurationView(sauvegarde: l.sauvegarde) { t in dire(t); fichiers = magasin.sauvegardes.liste() }
        }
        .sheet(item: $partage) { p in FeuillePartage(url: p.url) }
    }

    private func dire(_ t: String, erreur e: Bool = false) { message = t; erreur = e }

    private func exporter() async {
        travail = true
        defer { travail = false }
        do {
            partage = Partageable(url: try await Sauvegardes.exporter(magasin.contenu(photos: avecPhotos && magasin.reglages.suiviCorps)))
            magasin.regler { $0.derniereSauvegarde = .now }
        } catch { dire("Export impossible : \(error.localizedDescription)", erreur: true) }
    }
    private func ouvrir(_ u: URL) async {
        travail = true
        defer { travail = false }
        do { lue = Lue(sauvegarde: try await Sauvegardes.lire(u)); message = nil } catch { dire(error.localizedDescription, erreur: true) }
    }
    private func exporterCSV() {
        let u = URL.temporaryDirectory.appending(path: "KazFit-seances.csv")
        do {
            try Data(Sauvegarde.csv(magasin.seances, magasin.catalogue, fuseau: .current).utf8).write(to: u, options: .atomic)
            partage = Partageable(url: u)
        } catch { dire("Export impossible : \(error.localizedDescription)", erreur: true) }
    }
}

struct Partageable: Identifiable { let id = UUID(); var url: URL }

/// Feuille de partage du système, avec « Enregistrer dans Fichiers ».
struct FeuillePartage: UIViewControllerRepresentable {
    var url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [url], applicationActivities: nil) }
    func updateUIViewController(_ v: UIActivityViewController, context: Context) {}
}

/// Aperçu avant de fusionner ou de remplacer.
struct RestaurationView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(\.dismiss) private var fermer
    let sauvegarde: Sauvegarde
    var fini: (String) -> Void
    enum Mode: String, CaseIterable { case fusionner = "Fusionner", remplacer = "Remplacer" }
    @State private var mode = Mode.fusionner
    @State private var apercu: [Sauvegarde.Ligne] = []
    @State private var confirmer = false
    @State private var travail = false
    @State private var erreur: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Créée le", value: sauvegarde.date.formatted(date: .long, time: .shortened))
                    Picker("Mode", selection: $mode) { ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) } }.pickerStyle(.segmented)
                } footer: {
                    Text(mode == .fusionner ? "Ajoute ce qui manque et garde la version la plus récente de chaque élément. Rien n’est supprimé."
                        : "Efface les données de cet iPhone et les remplace par celles du fichier. Une copie de l’état actuel est gardée.")
                }
                .listRowBackground(Teinte.surface)
                Section("Aperçu") {
                    ForEach(apercu) { l in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(l.nom).font(.headline)
                            Text(texte(l)).font(.subheadline).foregroundStyle(Teinte.encreDouce)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if apercu.isEmpty { Text("Ce fichier ne contient que des réglages.") }
                }
                .listRowBackground(Teinte.surface)
                if let erreur { Section { Remarque(texte: erreur, genre: .alerte) }.listRowBackground(Teinte.surface) }
            }
            .fondKaz()
            .navigationTitle("Restaurer").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } } }
            .actionEnBas {
                Button(mode == .fusionner ? "Fusionner" : "Remplacer mes données") { if mode == .remplacer { confirmer = true } else { Task { await appliquer() } } }
                    .buttonStyle(.principal).disabled(travail)
                    .accessibilityIdentifier("appliquerRestauration")
            }
            .confirmationDialog("Remplacer toutes vos données ?", isPresented: $confirmer, titleVisibility: .visible) {
                Button("Remplacer", role: .destructive) { Task { await appliquer() } }.accessibilityIdentifier("confirmerRemplacement")
            }
            .onAppear { apercu = Sauvegarde.fusionner(magasin.contenu(photos: true), sauvegarde.contenu).apercu }
        }
    }

    private func texte(_ l: Sauvegarde.Ligne) -> String {
        if mode == .remplacer { return "\(l.ajouts + l.misesAJour + l.identiques) dans le fichier, \(l.locaux + l.misesAJour + l.identiques) actuellement sur l’iPhone" }
        var t = ["\(l.ajouts) à ajouter"]
        if l.misesAJour > 0 { t.append("\(l.misesAJour) à mettre à jour") }
        if l.identiques + l.locaux > 0 { t.append("\(l.identiques + l.locaux) inchangé\(l.identiques + l.locaux > 1 ? "s" : "")") }
        return t.joined(separator: ", ")
    }

    private func appliquer() async {
        travail = true
        defer { travail = false }
        do {
            try await magasin.sauvegardes.ecrire(magasin.contenu(photos: false), prefixe: "KazFit-avant-restauration")
        } catch {
            erreur = "La copie de sécurité n’a pas pu être créée. Rien n’a été modifié."
            return
        }
        if mode == .fusionner { magasin.fusionner(avec: sauvegarde.contenu) } else { magasin.remplacer(par: sauvegarde.contenu) }
        fini(mode == .fusionner ? "Sauvegarde fusionnée." : "Données remplacées.")
        fermer()
    }
}
