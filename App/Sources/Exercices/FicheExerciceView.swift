import KazFitCore
import SwiftUI

struct FicheExerciceView: View {
    @Environment(Magasin.self) private var magasin
    let id: String
    @State private var note = ""
    @State private var editer = false
    @State private var supprimer = false
    @Environment(\.dismiss) private var fermer

    var body: some View {
        if let e = magasin.catalogue.parID[id] { fiche(e) } else {
            EtatVide("Exercice introuvable", icone: "questionmark.circle", "Il a peut-être été supprimé. Votre historique est conservé.")
        }
    }

    private func fiche(_ e: Exercice) -> some View {
        let perso = magasin.exercicesPerso.first { $0.id == id }
        return List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text(e.nom).font(.titreEcran).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    if !e.nomEN.isEmpty { Text(e.nomEN).font(.subheadline).foregroundStyle(Teinte.encreDouce) }
                    if let d = perso?.photo, let i = UIImage(data: d) { Image(uiImage: i).resizable().scaledToFit().clipShape(.rect(cornerRadius: 14)).accessibilityLabel("Photo de l’exercice") }
                    if let a = e.animation, AnimationExercice.existe(a) { AnimationExercice(nom: a) }
                    CarteMusculaire(e)
                }
                .padding(.vertical, 6)
            }
            .listRowBackground(Teinte.surface)

            Section {
                ligne("Muscles principaux", e.muscles.map(\.nom).joined(separator: ", "))
                if !e.secondaires.isEmpty { ligne("Muscles secondaires", e.secondaires.map(\.nom).joined(separator: ", ")) }
                ligne("Matériel", materiel(e))
                ligne("Mouvement", e.schema.nom + (e.unilateral ? ", un côté à la fois" : ""))
                ligne("Niveau", e.niveau.nom)
                ligne("Mesure", e.mesure.nom)
                if let l = magasin.lieu {
                    let ok = e.faisable(avec: l.materiel)
                    Label(ok ? "Faisable ici : \(l.nom)" : "Matériel absent ici : \(l.nom)", systemImage: ok ? "checkmark.circle.fill" : "xmark.circle").foregroundStyle(ok ? Teinte.lagon : Teinte.encreDouce)
                }
            }
            .listRowBackground(Teinte.surface)

            if !e.etapes.isEmpty {
                Section("Exécution") {
                    ForEach(Array(e.etapes.enumerated()), id: \.offset) { i, t in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text("\(i + 1)").font(.chiffre(22)).foregroundStyle(Teinte.flamboyant)
                            Text(t)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if !e.respiration.isEmpty { Label(e.respiration, systemImage: "wind") }
                }
                .listRowBackground(Teinte.surface)
            }
            if !e.erreurs.isEmpty {
                Section("Erreurs fréquentes") { ForEach(e.erreurs, id: \.self) { Label($0, systemImage: "xmark").foregroundStyle(Teinte.encre) } }.listRowBackground(Teinte.surface)
            }
            if !e.securite.isEmpty { Section("Sécurité") { Label(e.securite, systemImage: "shield.lefthalf.filled") }.listRowBackground(Teinte.surface) }
            liens("Plus facile", e.plusFacile)
            liens("Plus difficile", e.plusDifficile)
            liens("Équivalents ici", magasin.catalogue.remplacants(de: id, disponible: magasin.disponible, zones: magasin.reglages.zones, limite: 5).map(\.id))

            Section {
                TextField("Réglage du siège, prise, sensation…", text: $note, axis: .vertical).lineLimit(2...6)
                Picker("Repos", selection: Binding { magasin.fiche(id).repos ?? 0 } set: { v in magasin.modifierFiche(id) { $0.repos = v == 0 ? nil : v } }) {
                    Text("Par défaut").tag(0)
                    ForEach([30, 45, 60, 75, 90, 120, 150, 180, 240, 300], id: \.self) { Text(Texte.duree(Double($0))).tag($0) }
                }
                Picker("Progression", selection: Binding { magasin.fiche(id).progression } set: { v in magasin.modifierFiche(id) { $0.progression = v } }) {
                    Text("Par défaut").tag(MethodeProgression?.none)
                    ForEach(MethodeProgression.allCases, id: \.self) { Text($0.nom).tag(MethodeProgression?.some($0)) }
                }
            } header: { Text("Mes réglages") } footer: { Text("Votre note s’affiche pendant la séance.") }
            .listRowBackground(Teinte.surface)

            if perso != nil {
                Section {
                    Button("Modifier l’exercice", systemImage: "pencil") { editer = true }
                    Button("Supprimer l’exercice", systemImage: "trash", role: .destructive) { supprimer = true }
                }
                .listRowBackground(Teinte.surface)
            }
        }
        .fondKaz()
        .navigationTitle(e.nom).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            let f = magasin.fiche(id).favori
            Button(f ? "Retirer des favoris" : "Ajouter aux favoris", systemImage: f ? "heart.fill" : "heart") { magasin.modifierFiche(id) { $0.favori.toggle() } }
        }
        .onAppear { note = magasin.fiche(id).note }
        .onDisappear { if note != magasin.fiche(id).note { magasin.modifierFiche(id) { $0.note = note } } }
        .sheet(isPresented: $editer) { EditeurExercice(existant: perso) }
        .confirmationDialog("Supprimer cet exercice ?", isPresented: $supprimer, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) { if let perso { magasin.supprimer(perso) }; fermer() }
        } message: { Text("Vos séances passées restent enregistrées.") }
    }

    private func ligne(_ t: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t).font(.footnote).foregroundStyle(Teinte.encreDouce)
            Text(v)
        }
        .accessibilityElement(children: .combine)
    }
    private func materiel(_ e: Exercice) -> String {
        guard !e.materiel.isEmpty else { return "Aucun" }
        return e.materiel.map { $0.compactMap { magasin.catalogue.equipementParID[$0]?.nom }.joined(separator: " ou ") }.joined(separator: ", avec ")
    }
    @ViewBuilder private func liens(_ titre: String, _ ids: [String]) -> some View {
        let l = ids.compactMap { magasin.catalogue.parID[$0] }
        if !l.isEmpty {
            Section(titre) { ForEach(l) { x in NavigationLink(value: x.id) { LigneExercice(exercice: x) } } }.listRowBackground(Teinte.surface)
        }
    }
}
