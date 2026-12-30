import KazFitCore
import SwiftUI

/// Charges réellement possédées dans un lieu.
struct InventaireView: View {
    @Environment(Magasin.self) private var magasin
    @Binding var lieu: Lieu
    @State private var ajoutHaltere = false
    @State private var saisie = ""

    private static let halteres: [Double] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30, 32, 34, 36, 38, 40, 42, 44, 46, 48, 50]
    private static let kettlebells: [Double] = [4, 6, 8, 10, 12, 14, 16, 18, 20, 24, 28, 32, 36, 40, 48]
    private static let disques: [Double] = [25, 20, 15, 10, 5, 2.5, 2, 1.25, 1, 0.5]

    private var barres: [Equipement] { magasin.catalogue.equipements.filter { ($0.charge == .barre || $0.charge == .disques) && lieu.materiel.contains($0.id) } }
    private var machines: [Equipement] { magasin.catalogue.equipements.filter { $0.charge == .pile && lieu.materiel.contains($0.id) } }

    var body: some View {
        List {
            Section {
                poids(Self.halteres, $lieu.inventaire.halteres)
                Button("Ajouter un autre poids", systemImage: "plus") { saisie = ""; ajoutHaltere = true }
            } header: { Text("Haltères fixes, par paire") } footer: { Text("Cochez le poids d’un haltère.") }
            .listRowBackground(Teinte.surface)
            Section("Haltères réglables") { pile($lieu.inventaire.reglables, max: 60) }.listRowBackground(Teinte.surface)
            Section("Kettlebells") { poids(Self.kettlebells, $lieu.inventaire.kettlebells) }.listRowBackground(Teinte.surface)
            Section {
                ForEach(Self.disques, id: \.self) { p in
                    Stepper(value: nombre(p), in: 0...30, step: 2) {
                        LabeledContent("\(Texte.nombre(p)) kg") { Text("\(nombre(p).wrappedValue)").monospacedDigit() }
                    }
                }
            } header: { Text("Disques, nombre total") } footer: { Text("Comptez les deux côtés de la barre.") }
            .listRowBackground(Teinte.surface)
            if !barres.isEmpty {
                Section {
                    ForEach(barres) { b in
                        Stepper(value: barre(b), in: 0...80, step: 0.5) { LabeledContent(b.nom) { Text(Texte.kg(barre(b).wrappedValue)).monospacedDigit() } }
                    }
                } header: { Text("Poids à vide") } footer: { Text("Barres, et chariots des machines à disques.") }
                .listRowBackground(Teinte.surface)
            }
            Section("Machines à plaques, par défaut") { pile($lieu.inventaire.pileDefaut, max: 250) }.listRowBackground(Teinte.surface)
            if !machines.isEmpty {
                Section {
                    ForEach(machines) { m in
                        NavigationLink {
                            List { Section { pile(machine(m), max: 300) } footer: {
                                Button("Reprendre les valeurs par défaut") { lieu.inventaire.machines[m.id] = nil }.frame(minHeight: 44)
                            }.listRowBackground(Teinte.surface) }
                            .fondKaz().navigationTitle(m.nom).navigationBarTitleDisplayMode(.inline)
                        } label: {
                            LabeledContent(m.nom, value: lieu.inventaire.machines[m.id].map { "\(Texte.nombre($0.min)) à \(Texte.kg($0.max))" } ?? "Défaut")
                        }
                    }
                } header: { Text("Paliers propres à une machine") }
                .listRowBackground(Teinte.surface)
            }
        }
        .fondKaz()
        .navigationTitle("Charges").navigationBarTitleDisplayMode(.inline)
        .alert("Poids d’un haltère", isPresented: $ajoutHaltere) {
            TextField("kg", text: $saisie).keyboardType(.decimalPad)
            Button("Ajouter") {
                if let v = Double(saisie.replacingOccurrences(of: ",", with: ".")), v > 0, v <= 100, !lieu.inventaire.halteres.contains(v) {
                    lieu.inventaire.halteres = (lieu.inventaire.halteres + [v]).sorted()
                }
            }
            Button("Annuler", role: .cancel) {}
        }
    }

    private func poids(_ l: [Double], _ choix: Binding<[Double]>) -> some View {
        Flux(espace: 6) {
            ForEach(Array(Set(l + choix.wrappedValue)).sorted(), id: \.self) { p in
                Pastille(Texte.nombre(p), choisie: choix.wrappedValue.contains(p)) {
                    if choix.wrappedValue.contains(p) { choix.wrappedValue.removeAll { $0 == p } } else { choix.wrappedValue = (choix.wrappedValue + [p]).sorted() }
                }
                .accessibilityLabel(Texte.kg(p))
            }
        }
        .padding(.vertical, 4)
    }
    @ViewBuilder private func pile(_ p: Binding<Pile>, max: Double) -> some View {
        Stepper(value: p.min, in: 0...p.wrappedValue.max, step: 0.5) { LabeledContent("Minimum") { Text(Texte.kg(p.wrappedValue.min)).monospacedDigit() } }
        Stepper(value: p.pas, in: 0.5...20, step: 0.5) { LabeledContent("Palier") { Text(Texte.kg(p.wrappedValue.pas)).monospacedDigit() } }
        Stepper(value: p.max, in: p.wrappedValue.min...max, step: p.wrappedValue.pas) { LabeledContent("Maximum") { Text(Texte.kg(p.wrappedValue.max)).monospacedDigit() } }
    }
    private func nombre(_ p: Double) -> Binding<Int> {
        Binding { lieu.inventaire.disques.first { $0.poids == p }?.nombre ?? 0 } set: { n in
            lieu.inventaire.disques.removeAll { $0.poids == p }
            if n > 0 { lieu.inventaire.disques.append(LotDisques(p, n)) }
            lieu.inventaire.disques.sort { $0.poids > $1.poids }
        }
    }
    private func barre(_ e: Equipement) -> Binding<Double> {
        Binding { lieu.inventaire.barres[e.id] ?? e.poidsVide ?? 20 } set: { lieu.inventaire.barres[e.id] = $0 }
    }
    private func machine(_ e: Equipement) -> Binding<Pile> {
        Binding { lieu.inventaire.machines[e.id] ?? lieu.inventaire.pileDefaut } set: { lieu.inventaire.machines[e.id] = $0 }
    }
}
