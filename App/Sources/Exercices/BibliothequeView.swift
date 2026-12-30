import KazFitCore
import SwiftUI

struct BibliothequeView: View {
    @Environment(Magasin.self) private var magasin
    @State private var filtre = Filtre()
    @State private var filtres = false
    @State private var creer = false

    var body: some View {
        let favoris = magasin.favoris
        let l = magasin.catalogue.filtrer(filtre, disponible: magasin.disponible, favoris: favoris)
        List {
            if filtre.texte.isEmpty {
                Section {
                    Flux {
                        Pastille("Favoris", icone: "heart", choisie: filtre.favoris) { filtre.favoris.toggle() }
                        if let lieu = magasin.lieu { Pastille("Faisable : \(lieu.nom)", icone: lieu.icone, choisie: filtre.lieuActif) { filtre.lieuActif.toggle() } }
                        Pastille("Sans matériel", icone: "figure.stand", choisie: filtre.sansMateriel) { filtre.sansMateriel.toggle() }
                    }
                    .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                    .listRowBackground(Color.clear).listRowSeparator(.hidden)
                }
            }
            if l.isEmpty {
                EtatVide(titre: "Aucun exercice", icone: "magnifyingglass", texte: filtre.nombre > 0 ? "Aucun exercice ne correspond à ces filtres." : "Essayez un autre mot, ou créez votre exercice.") {
                    if filtre.nombre > 0 { Button("Effacer les filtres") { let t = filtre.texte; filtre = Filtre(); filtre.texte = t } } else { Button("Créer un exercice") { creer = true } }
                }
                .listRowBackground(Color.clear).listRowSeparator(.hidden)
            } else {
                Section {
                    // Une ligne plutôt qu'un en-tête : collé en haut, il se superposerait à la liste.
                    Text("\(l.count) exercice\(l.count > 1 ? "s" : "")").font(.subheadline.weight(.semibold)).foregroundStyle(Teinte.encreDouce).listRowBackground(Color.clear)
                    ForEach(l) { e in NavigationLink(value: e.id) { LigneExercice(exercice: e, favori: favoris.contains(e.id)) } }
                }
                .listRowBackground(Teinte.surface)
            }
        }
        .listStyle(.plain)
        .fondKaz()
        .navigationTitle("Exercices")
        .navigationDestination(for: String.self) { FicheExerciceView(id: $0) }
        .searchable(text: $filtre.texte, placement: .navigationBarDrawer(displayMode: .always), prompt: "Nom, muscle ou matériel")
        .scrollDismissesKeyboard(.immediately)
        .autocorrectionDisabled()
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { Button("Créer un exercice", systemImage: "plus") { creer = true } }
            ToolbarItem(placement: .topBarTrailing) {
                Button { filtres = true } label: {
                    Label(filtre.nombre > 0 ? "Filtres, \(filtre.nombre) actifs" : "Filtres", systemImage: filtre.nombre > 0 ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                }
            }
        }
        .sheet(isPresented: $filtres) { FiltresView(filtre: $filtre) }
        .sheet(isPresented: $creer) { EditeurExercice() }
    }
}

struct LigneExercice: View {
    @Environment(Magasin.self) private var magasin
    let exercice: Exercice
    var favori = false
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(exercice.nom).font(.headline).foregroundStyle(Teinte.encre)
                Text(detail).font(.subheadline).foregroundStyle(Teinte.encreDouce)
            }
            Spacer(minLength: 0)
            if favori { Image(systemName: "heart.fill").foregroundStyle(Teinte.flamboyant).accessibilityLabel("Favori") }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
    private var detail: String {
        let m = exercice.materiel.compactMap { $0.first }.compactMap { magasin.catalogue.equipementParID[$0]?.nom.lowercased() }
        return exercice.muscles.prefix(2).map(\.nom).joined(separator: ", ") + " · " + (m.isEmpty ? "sans matériel" : m.prefix(2).joined(separator: " et "))
    }
}

struct FiltresView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(\.dismiss) private var fermer
    @Binding var filtre: Filtre
    var body: some View {
        NavigationStack {
            List {
                Section("Groupe musculaire") { ChoixMultiple(options: GroupeMusculaire.allCases, choix: $filtre.groupes, nom: \.nom).padding(.vertical, 4) }.listRowBackground(Teinte.surface)
                Section("Mouvement") { ChoixMultiple(options: Schema.allCases, choix: $filtre.schemas, nom: \.nom).padding(.vertical, 4) }.listRowBackground(Teinte.surface)
                Section("Niveau") { ChoixMultiple(options: Niveau.allCases, choix: $filtre.niveaux, nom: \.nom).padding(.vertical, 4) }.listRowBackground(Teinte.surface)
                Section {
                    Toggle("Mes exercices personnels", isOn: $filtre.persos)
                    Toggle("Favoris", isOn: $filtre.favoris)
                    Toggle("Sans matériel", isOn: $filtre.sansMateriel)
                    if let l = magasin.lieu { Toggle("Faisable ici : \(l.nom)", isOn: $filtre.lieuActif) }
                    NavigationLink { ChoixMateriel(choix: $filtre.materiels) } label: { LabeledContent("Matériel", value: filtre.materiels.isEmpty ? "Tous" : "\(filtre.materiels.count)") }
                }
                .listRowBackground(Teinte.surface)
            }
            .fondKaz()
            .navigationTitle("Filtres").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Effacer") { let t = filtre.texte; filtre = Filtre(); filtre.texte = t }.disabled(filtre.nombre == 0) }
                ToolbarItem(placement: .confirmationAction) { Button("Voir") { fermer() } }
            }
        }
    }
}

/// Choix d'équipements, par catégorie.
struct ChoixMateriel: View {
    @Environment(Magasin.self) private var magasin
    @Binding var choix: Set<String>
    var body: some View {
        List {
            ForEach(CategorieMateriel.allCases, id: \.self) { c in
                let l = magasin.catalogue.equipements.filter { $0.categorie == c }
                if !l.isEmpty {
                    Section(c.nom) { ChoixMultiple(options: l.map(\.id), choix: $choix) { magasin.catalogue.equipementParID[$0]?.nom ?? $0 }.padding(.vertical, 4) }.listRowBackground(Teinte.surface)
                }
            }
        }
        .fondKaz().navigationTitle("Matériel").navigationBarTitleDisplayMode(.inline)
    }
}
