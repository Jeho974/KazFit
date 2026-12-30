import KazFitCore
import PhotosUI
import SwiftUI

/// Création ou modification d'un exercice personnel, avec une photo facultative gardée dans l'app.
struct EditeurExercice: View {
    @Environment(Magasin.self) private var magasin
    @Environment(\.dismiss) private var fermer
    var existant: ExercicePerso?
    @State private var e = Exercice(id: "perso_\(UUID().uuidString.lowercased())", nom: "", muscles: [], schema: .isolationHaut, mesure: .reps, perso: true)
    @State private var principaux: Set<Muscle> = []
    @State private var secondaires: Set<Muscle> = []
    @State private var materiel: Set<String> = []
    @State private var etapes = ""
    @State private var photo: Data?
    @State private var choix: PhotosPickerItem?
    @State private var appareil = false

    private var valide: Bool { !e.nom.trimmingCharacters(in: .whitespaces).isEmpty && !principaux.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("Nom de l’exercice", text: $e.nom).accessibilityIdentifier("nomExercice") }.listRowBackground(Teinte.surface)
                Section {
                    if let photo, let i = UIImage(data: photo) {
                        Image(uiImage: i).resizable().scaledToFit().frame(maxHeight: 220).clipShape(.rect(cornerRadius: 12)).accessibilityLabel("Photo choisie")
                        Button("Retirer la photo", systemImage: "trash", role: .destructive) { self.photo = nil }
                    }
                    PhotosPicker(selection: $choix, matching: .images) { Label("Choisir une photo", systemImage: "photo") }
                    if UIImagePickerController.isSourceTypeAvailable(.camera) { Button("Prendre une photo", systemImage: "camera") { appareil = true } }
                } header: { Text("Photo") } footer: { Text("La photo reste dans l’app et dans vos sauvegardes.") }
                .listRowBackground(Teinte.surface)
                Section("Muscles principaux") { ChoixMultiple(options: Muscle.allCases, choix: $principaux, nom: \.nom).padding(.vertical, 4) }.listRowBackground(Teinte.surface)
                Section("Muscles secondaires") { ChoixMultiple(options: Muscle.allCases.filter { !principaux.contains($0) }, choix: $secondaires, nom: \.nom).padding(.vertical, 4) }.listRowBackground(Teinte.surface)
                Section {
                    Picker("Mesure", selection: $e.mesure) { ForEach(Mesure.allCases, id: \.self) { Text($0.nom).tag($0) } }
                    Picker("Mouvement", selection: $e.schema) { ForEach(Schema.allCases, id: \.self) { Text($0.nom).tag($0) } }
                    Picker("Niveau", selection: $e.niveau) { ForEach(Niveau.allCases, id: \.self) { Text($0.nom).tag($0) } }
                    Toggle("Un côté à la fois", isOn: $e.unilateral)
                    NavigationLink { ChoixMateriel(choix: $materiel) } label: { LabeledContent("Matériel", value: materiel.isEmpty ? "Aucun" : "\(materiel.count)") }
                } footer: { Text("Si vous cochez plusieurs équipements, ils seront tous nécessaires.") }
                .listRowBackground(Teinte.surface)
                Section { TextField("Une étape par ligne", text: $etapes, axis: .vertical).lineLimit(3...10) } header: { Text("Exécution") }.listRowBackground(Teinte.surface)
                Section("À éviter si vous ménagez") { ChoixMultiple(options: Zone.allCases, choix: Binding { Set(e.zones) } set: { e.zones = Zone.allCases.filter($0.contains) }, nom: \.nom).padding(.vertical, 4) }.listRowBackground(Teinte.surface)
            }
            .fondKaz()
            .navigationTitle(existant == nil ? "Nouvel exercice" : "Modifier").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer") { enregistrer() }.disabled(!valide) }
            }
            .onAppear(perform: charger)
            .onChange(of: choix) { _, c in Task { if let d = try? await c?.loadTransferable(type: Data.self) { photo = Photo.reduire(d) } } }
            .fullScreenCover(isPresented: $appareil) { PriseDeVue { photo = Photo.reduire($0) }.ignoresSafeArea() }
        }
        .interactiveDismissDisabled(valide)
    }

    private func charger() {
        guard let x = existant, e.id != x.id else { return }
        e = x.exercice
        principaux = Set(e.muscles); secondaires = Set(e.secondaires); materiel = Set(e.materiel.joined())
        etapes = e.etapes.joined(separator: "\n"); photo = x.photo
    }
    private func enregistrer() {
        e.nom = e.nom.trimmingCharacters(in: .whitespaces)
        e.muscles = Muscle.allCases.filter(principaux.contains)
        e.secondaires = Muscle.allCases.filter { secondaires.contains($0) && !principaux.contains($0) }
        e.materiel = materiel.sorted().map { [$0] }
        e.etapes = etapes.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        magasin.enregistrer(ExercicePerso(exercice: e, photo: photo))
        fermer()
    }
}

enum Photo {
    /// Réduit une photo à 1 400 points et retire ses métadonnées, dont la position.
    static func reduire(_ d: Data, max cote: CGFloat = 1400) -> Data? {
        guard let i = UIImage(data: d) else { return nil }
        let k = min(1, cote / Swift.max(i.size.width, i.size.height))
        let t = CGSize(width: i.size.width * k, height: i.size.height * k)
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        return UIGraphicsImageRenderer(size: t, format: f).image { _ in i.draw(in: CGRect(origin: .zero, size: t)) }.jpegData(compressionQuality: 0.8)
    }
}

struct PriseDeVue: UIViewControllerRepresentable {
    var fini: (Data) -> Void
    @Environment(\.dismiss) private var fermer
    func makeCoordinator() -> Delegue { Delegue(self) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let c = UIImagePickerController()
        c.sourceType = .camera
        c.delegate = context.coordinator
        return c
    }
    func updateUIViewController(_ v: UIImagePickerController, context: Context) {}
    final class Delegue: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let vue: PriseDeVue
        init(_ v: PriseDeVue) { vue = v }
        func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let i = info[.originalImage] as? UIImage, let d = i.jpegData(compressionQuality: 0.9) { vue.fini(d) }
            vue.fermer()
        }
        func imagePickerControllerDidCancel(_ p: UIImagePickerController) { vue.fermer() }
    }
}
