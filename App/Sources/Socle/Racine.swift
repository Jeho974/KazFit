import KazFitCore
import SwiftUI

/// Ouvre la base, puis montre l'app, ou l'écran de récupération si la base est illisible.
struct Racine: View {
    enum Etat { case ouverture, prete(Magasin), illisible(copie: URL?, detail: String) }
    let emplacement: Emplacement
    @State private var etat = Etat.ouverture
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            switch etat {
            case .ouverture:
                ProgressView("Ouverture de vos données").frame(maxWidth: .infinity, maxHeight: .infinity).background(Teinte.fond)
            case .prete(let m):
                Accueillir().environment(m).tint(Teinte.flamboyant).preferredColorScheme(m.reglages.theme.schema)
                    .environment(\.locale, Locale(identifier: "fr_FR"))
                    .onChange(of: phase) { _, p in if p == .background { Task { await m.sauvegardeAutomatique() } } }
            case .illisible(let copie, let detail):
                Recuperation(emplacement: emplacement, copie: copie, detail: detail) { etat = .prete($0) }
            }
        }
        .task { await ouvrir() }
    }

    private func ouvrir() async {
        guard case .ouverture = etat else { return }
        do {
            let m = try await Magasin.ouvrir(emplacement)
            #if DEBUG
            Essai.preparer(m)
            #endif
            etat = .prete(m)
        } catch Emplacement.Probleme.illisible(let copie, let detail) {
            etat = .illisible(copie: copie, detail: detail)
        } catch { etat = .illisible(copie: nil, detail: error.localizedDescription) }
    }
}

extension Reglages.Theme {
    var schema: ColorScheme? { self == .systeme ? nil : (self == .clair ? .light : .dark) }
}

/// Base illisible : l'ancienne reste en place, une copie est visible dans Fichiers.
struct Recuperation: View {
    let emplacement: Emplacement
    let copie: URL?
    let detail: String
    let reprise: (Magasin) -> Void
    @State private var choisir = false
    @State private var erreur: String?
    @State private var travail = false
    @State private var confirmerVide = false

    private var fichiers: [Sauvegardes.Fichier] { Sauvegardes(documents: emplacement.documents).liste() }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("KazFit n’arrive pas à lire vos données. Rien n’a été effacé.")
                    if copie != nil { Text("Une copie est gardée dans l’app Fichiers, dossier KazFit, « Base illisible ».") }
                    LabeledContent("Détail", value: detail).font(.footnote)
                }
                Section("Restaurer une sauvegarde") {
                    ForEach(fichiers.prefix(8)) { f in
                        Button { Task { await restaurer(f.url) } } label: {
                            LabeledContent(f.date.formatted(date: .long, time: .shortened), value: Int64(f.taille).formatted(.byteCount(style: .file)))
                        }
                        .accessibilityIdentifier("fichierSauvegarde")
                    }
                    if fichiers.isEmpty { Text("Aucune sauvegarde automatique trouvée sur cet iPhone.").foregroundStyle(Teinte.encreDouce) }
                    Button("Choisir un fichier", systemImage: "folder") { choisir = true }
                }
                Section {
                    Button("Repartir d’une base vide", systemImage: "square.dashed") { confirmerVide = true }
                } footer: { Text("L’ancienne base reste sur l’iPhone. Vous pourrez restaurer une sauvegarde plus tard.") }
                if let erreur { Section { Remarque(texte: erreur, genre: .alerte) } }
            }
            .fondKaz()
            .navigationTitle("Données illisibles")
            .disabled(travail)
            .overlay { if travail { ProgressView() } }
            .fileImporter(isPresented: $choisir, allowedContentTypes: [.json]) { r in
                if case .success(let u) = r { Task { await restaurer(u) } }
            }
            .confirmationDialog("Repartir d’une base vide ?", isPresented: $confirmerVide, titleVisibility: .visible) {
                Button("Créer une base vide") { Task { await repartir(nil) } }
            }
        }
    }

    private func restaurer(_ u: URL) async {
        travail = true
        defer { travail = false }
        do { await repartir(try await Sauvegardes.lire(u).contenu) } catch { erreur = error.localizedDescription }
    }
    private func repartir(_ c: Contenu?) async {
        emplacement.nouvelleBase()
        do {
            let m = try await Magasin.ouvrir(emplacement)
            if let c { m.remplacer(par: c) }
            reprise(m)
        } catch { erreur = "La nouvelle base n’a pas pu être créée. Vérifiez l’espace disponible." }
    }
}
