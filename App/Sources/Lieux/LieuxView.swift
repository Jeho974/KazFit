import KazFitCore
import SwiftUI

extension Lieu {
    /// Points de départ proposés, à ajuster ensuite.
    static func modeles(_ c: Catalogue) -> [Lieu] {
        let sans = ["chaise", "mur", "marche", "table", "serviette", "tapis_sol"]
        let salle = c.equipements.filter { [.charges, .bancs, .machinesHaut, .machinesBas, .cardio].contains($0.categorie) }.map(\.id)
            + ["tapis_sol", "elastiques", "mini_bandes", "swiss_ball", "rouleau", "step", "box", "corde_a_sauter", "roue_abdos", "ceinture_lest", "mur", "sangles"]
        return [
            Lieu(nom: "Maison", icone: "house.fill", materiel: Set(sans + ["sac_a_dos", "bidon"]), inventaire: .maison),
            Lieu(nom: "Salle", icone: "dumbbell.fill", materiel: Set(salle), inventaire: .salle),
            Lieu(nom: "Extérieur", icone: "tree.fill", materiel: ["marche"], inventaire: .maison),
            Lieu(nom: "Voyage", icone: "suitcase.fill", materiel: Set(sans + ["elastiques"]), inventaire: .maison),
        ]
    }
    static let icones = ["house.fill", "dumbbell.fill", "tree.fill", "suitcase.fill", "building.2.fill", "beach.umbrella.fill", "figure.run", "mountain.2.fill", "bed.double.fill", "star.fill"]
}

struct LieuxView: View {
    @Environment(\.dynamicTypeSize) private var texte
    @Environment(Magasin.self) private var magasin
    @State private var nouveau: Lieu?

    var body: some View {
        List {
            Section {
                ForEach(magasin.lieux) { l in
                    NavigationLink { LieuEditeur(lieu: l) } label: { ligne(l) }
                        .swipeActions(edge: .leading) {
                            Button("Activer", systemImage: "checkmark") { magasin.regler { $0.lieuActif = l.id } }.tint(Teinte.lagon)
                        }
                        .contextMenu { Button("Utiliser ce lieu", systemImage: "checkmark") { magasin.regler { $0.lieuActif = l.id } } }
                }
                .onDelete { for l in $0.map({ magasin.lieux[$0] }) { magasin.supprimer(l) } }
            } footer: {
                if !magasin.lieux.isEmpty { Text("Le lieu actif décide des exercices proposés, des remplacements et des charges.") }
            }
            .listRowBackground(Teinte.surface)
            Section("Ajouter un lieu") {
                ForEach(Lieu.modeles(magasin.catalogue).filter { x in !magasin.lieux.contains { $0.nom == x.nom } }) { l in
                    Button { magasin.enregistrer(l) } label: { Label(l.nom, systemImage: l.icone) }
                }
                Button("Autre lieu", systemImage: "plus") { nouveau = Lieu(nom: "Nouveau lieu", icone: "star.fill", materiel: [], inventaire: .maison) }
            }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz()
        .navigationTitle("Lieux")
        .navigationDestination(item: $nouveau) { LieuEditeur(lieu: $0) }
        .toolbar { if !magasin.lieux.isEmpty { EditButton() } }
    }

    @ViewBuilder private func actif(_ l: Lieu) -> some View {
        if magasin.lieu?.id == l.id { HStack(spacing: 6) { Image(systemName: "checkmark.circle.fill").accessibilityHidden(true); Text("Actif") }.font(.subheadline.weight(.semibold)).foregroundStyle(Teinte.lagon).lineLimit(1).fixedSize() }
    }
    private func ligne(_ l: Lieu) -> some View {
        HStack(spacing: 14) {
            Image(systemName: l.icone).colonneIcone().foregroundStyle(Teinte.lagon)
            VStack(alignment: .leading, spacing: 2) {
                Text(l.nom).font(.headline)
                Text("\(l.materiel.count) équipement\(l.materiel.count > 1 ? "s" : "")").font(.subheadline).foregroundStyle(Teinte.encreDouce)
                if texte.isAccessibilitySize { actif(l) }
            }
            Spacer()
            if !texte.isAccessibilitySize { actif(l) }
        }
        .accessibilityElement(children: .combine)
    }
}

struct LieuEditeur: View {
    @Environment(Magasin.self) private var magasin
    @State var lieu: Lieu
    @State private var recherche = ""
    @State private var creer = false

    private var equipements: [Equipement] {
        let mots = Texte.mots(recherche)
        guard !mots.isEmpty else { return magasin.catalogue.equipements }
        return magasin.catalogue.equipements.filter { e in let n = Texte.normaliser(e.nom); return mots.allSatisfy { n.contains($0) } }
    }

    var body: some View {
        List {
            if recherche.isEmpty {
                Section {
                    TextField("Nom du lieu", text: $lieu.nom).font(.headline)
                    ScrollView(.horizontal) {
                        HStack {
                            ForEach(Lieu.icones, id: \.self) { i in
                                Button { lieu.icone = i } label: {
                                    Image(systemName: i).font(.title3).frame(width: 48, height: 48)
                                        .foregroundStyle(lieu.icone == i ? Teinte.fond : Teinte.encre)
                                        .background(lieu.icone == i ? Teinte.encre : Teinte.creux, in: .rect(cornerRadius: 12))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Icône \((Lieu.icones.firstIndex(of: i) ?? 0) + 1)")
                                .accessibilityAddTraits(lieu.icone == i ? .isSelected : [])
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    if magasin.lieu?.id == lieu.id { Label("Lieu actif", systemImage: "checkmark.circle.fill").foregroundStyle(Teinte.lagon) }
                    else { Button("Utiliser ce lieu", systemImage: "checkmark.circle") { magasin.enregistrer(lieu); magasin.regler { $0.lieuActif = lieu.id } } }
                }
                .listRowBackground(Teinte.surface)
                Section {
                    NavigationLink { InventaireView(lieu: $lieu) } label: { Label("Haltères, disques et barres", systemImage: "scalemass.fill") }
                } footer: { Text("KazFit ne propose que des charges que vous pouvez monter ici.") }
                .listRowBackground(Teinte.surface)
            }
            ForEach(CategorieMateriel.allCases, id: \.self) { c in
                let l = equipements.filter { $0.categorie == c }
                if !l.isEmpty { section(c, l) }
            }
            Section {
                Button("Ajouter un équipement personnel", systemImage: "plus") { creer = true }
            }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz()
        .navigationTitle(lieu.nom.isEmpty ? "Lieu" : lieu.nom)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $recherche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Chercher un équipement")
        .scrollDismissesKeyboard(.immediately)
        .onAppear { if magasin.lieu(lieu.id) == nil { magasin.enregistrer(lieu) } }
        .onChange(of: lieu) { _, l in if !l.nom.trimmingCharacters(in: .whitespaces).isEmpty { magasin.enregistrer(l) } }
        .sheet(isPresented: $creer) { NouvelEquipement { lieu.materiel.insert($0) } }
    }

    private func section(_ c: CategorieMateriel, _ l: [Equipement]) -> some View {
        let tous = l.allSatisfy { lieu.materiel.contains($0.id) }
        return Section {
            ForEach(l) { e in
                Button { basculer(e.id) } label: {
                    HStack(spacing: 14) {
                        Image(systemName: e.icone).colonneIcone().foregroundStyle(Teinte.encreDouce)
                        Text(e.nom).foregroundStyle(Teinte.encre)
                        Spacer()
                        Image(systemName: lieu.materiel.contains(e.id) ? "checkmark.square.fill" : "square")
                            .font(.title3).foregroundStyle(lieu.materiel.contains(e.id) ? Teinte.lagon : Teinte.encreDouce)
                    }
                    .frame(minHeight: 30).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(lieu.materiel.contains(e.id) ? .isSelected : [])
                .swipeActions {
                    if c == .perso, let p = magasin.equipementsPerso.first(where: { $0.id == e.id }) {
                        Button("Supprimer", systemImage: "trash", role: .destructive) { lieu.materiel.remove(e.id); magasin.supprimer(p) }
                    }
                }
            }
        } header: {
            HStack {
                Text(c.nom)
                Spacer()
                Button(tous ? "Tout décocher" : "Tout cocher") {
                    if tous { lieu.materiel.subtract(l.map(\.id)) } else { lieu.materiel.formUnion(l.map(\.id)) }
                }
                .font(.footnote.weight(.semibold)).textCase(nil).frame(minHeight: 44)
            }
        }
        .listRowBackground(Teinte.surface)
    }
    private func basculer(_ id: String) { if lieu.materiel.contains(id) { lieu.materiel.remove(id) } else { lieu.materiel.insert(id) } }
}

struct NouvelEquipement: View {
    @Environment(Magasin.self) private var magasin
    @Environment(\.dismiss) private var fermer
    var ajoute: (String) -> Void
    @State private var nom = ""
    @State private var icone = "star.fill"
    @State private var charge = TypeCharge.aucune
    private let icones = ["star.fill", "dumbbell.fill", "figure.strengthtraining.functional", "circle.fill", "cube.fill", "link", "bag.fill", "figure.indoor.cycle"]

    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("Nom", text: $nom) }.listRowBackground(Teinte.surface)
                Section("Icône") {
                    Flux { ForEach(icones, id: \.self) { i in
                        Button { icone = i } label: {
                            Image(systemName: i).frame(width: 48, height: 48).foregroundStyle(icone == i ? Teinte.fond : Teinte.encre)
                                .background(icone == i ? Teinte.encre : Teinte.creux, in: .rect(cornerRadius: 12))
                        }
                        .buttonStyle(.plain).accessibilityLabel("Icône \((icones.firstIndex(of: i) ?? 0) + 1)").accessibilityAddTraits(icone == i ? .isSelected : [])
                    } }
                }
                .listRowBackground(Teinte.surface)
                Section {
                    Picker("Charge", selection: $charge) {
                        Text("Sans charge").tag(TypeCharge.aucune)
                        Text("Poids libre").tag(TypeCharge.libre)
                        Text("Machine à plaques").tag(TypeCharge.pile)
                        Text("Barre à disques").tag(TypeCharge.barre)
                    }
                } footer: { Text("Utilisez ensuite cet équipement dans vos exercices personnels.") }
                .listRowBackground(Teinte.surface)
            }
            .fondKaz()
            .navigationTitle("Équipement personnel").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter") {
                        let e = Equipement(id: "perso_\(UUID().uuidString.lowercased())", nom: nom.trimmingCharacters(in: .whitespaces), categorie: .perso, icone: icone, charge: charge, poidsVide: charge == .barre ? 10 : nil)
                        magasin.enregistrer(EquipementPerso(equipement: e))
                        ajoute(e.id)
                        fermer()
                    }
                    .disabled(nom.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
