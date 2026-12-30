import KazFitCore
import SwiftUI

/// Mesures utiles selon la machine.
enum ChampCardio: CaseIterable {
    case distance, vitesse, inclinaison, watts, resistance, cadence, split, etages
    static func pour(_ m: String) -> [ChampCardio] {
        switch m {
        case "tapis", "tapis_incurve", "tapis_marche": [.distance, .vitesse, .inclinaison]
        case "rameur", "skierg": [.distance, .split, .watts, .cadence]
        case "elliptique": [.distance, .resistance, .inclinaison, .watts]
        case "stepper", "escalier", "escalade_verticale": [.etages, .resistance]
        case "ergometre_bras": [.watts, .resistance, .cadence]
        default: [.distance, .watts, .resistance, .cadence]
        }
    }
    var nom: String {
        switch self {
        case .distance: "Distance"
        case .vitesse: "Vitesse moyenne"
        case .inclinaison: "Inclinaison"
        case .watts: "Puissance moyenne"
        case .resistance: "Résistance"
        case .cadence: "Cadence"
        case .split: "Temps aux 500 m"
        case .etages: "Étages"
        }
    }
    var unite: String {
        switch self {
        case .distance: "km"
        case .vitesse: "km/h"
        case .inclinaison: "%"
        case .watts: "W"
        case .resistance: "niveau"
        case .cadence: "/min"
        case .split: "min:s"
        case .etages: ""
        }
    }
    func lire(_ r: ResumeCardio) -> String {
        func n(_ v: Double?, _ d: Int = 1) -> String { v.map { Texte.nombre($0, d) } ?? "" }
        switch self {
        case .distance: return n(r.distance.map { $0 / 1000 }, 3)
        case .vitesse: return n(r.vitesse)
        case .inclinaison: return n(r.inclinaison)
        case .watts: return n(r.watts, 0)
        case .resistance: return n(r.resistance)
        case .cadence: return n(r.cadence, 0)
        case .split: return r.distance.map { $0 > 0 && r.dureeActive > 0 ? Texte.duree(r.dureeActive / $0 * 500) : "" } ?? ""
        case .etages: return r.etages.map(String.init) ?? ""
        }
    }
    func ecrire(_ t: String, _ r: inout ResumeCardio) {
        let v = Double(t.replacingOccurrences(of: ",", with: ".")).flatMap { $0 >= 0 && $0 < 100_000 ? $0 : nil }
        switch self {
        case .distance: r.distance = v.map { min($0, 1000) * 1000 }
        case .vitesse:
            r.vitesse = v
            if r.distance == nil, let v { r.distance = (v / 3.6 * r.dureeActive).rounded() }
        case .inclinaison: r.inclinaison = v
        case .watts: r.watts = v
        case .resistance: r.resistance = v
        case .cadence: r.cadence = v
        case .split:
            let p = t.split(separator: ":").compactMap { Double($0) }
            if p.count == 2, p[0] * 60 + p[1] > 30 { r.distance = (r.dureeActive / (p[0] * 60 + p[1]) * 500).rounded() }
        case .etages: r.etages = v.map { Int($0) }
        }
    }
}

struct ChampsCardio: View {
    let machine: String
    @Binding var resume: ResumeCardio
    @State private var textes: [ChampCardio: String] = [:]
    var body: some View {
        ForEach(ChampCardio.pour(machine), id: \.self) { c in
            HStack {
                Text(c.nom)
                Spacer()
                TextField("–", text: Binding { textes[c] ?? c.lire(resume) } set: { textes[c] = $0; c.ecrire($0, &resume) })
                    .keyboardType(c == .split ? .numbersAndPunctuation : .decimalPad).multilineTextAlignment(.trailing).font(.headline.monospacedDigit()).frame(maxWidth: 110, minHeight: 44)
                    .accessibilityLabel(c.nom)
                if !c.unite.isEmpty { Text(c.unite).foregroundStyle(Teinte.encreDouce) }
            }
        }
    }
}

struct FinEffort: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Meneur.self) private var meneur
    @Environment(\.dismiss) private var fermer
    var fini: (Seance?) -> Void
    @State private var ressenti = 6
    @State private var note = ""
    @State private var resume = ResumeCardio()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Durée", value: Texte.duree(resume.dureeActive))
                    if let d = resume.distance, resume.machineID == nil { LabeledContent("Distance", value: "\(Texte.km(d)) km") }
                    if let f = resume.fcMoyenne { LabeledContent("Fréquence moyenne", value: "\(f) bpm") }
                    if let r = resume.rounds { LabeledContent("Tours", value: "\(r)") }
                }
                .listRowBackground(Teinte.surface)
                if let m = resume.machineID { Section { ChampsCardio(machine: m, resume: $resume) } header: { Text(magasin.catalogue.equipementParID[m]?.nom ?? "Machine") } footer: { Text("Recopiez l’écran de la machine. Tout est facultatif.") }.listRowBackground(Teinte.surface) }
                Section("Comment c’était ?") { ChoixRessenti(valeur: $ressenti) }.listRowBackground(Teinte.surface)
                Section("Note") { TextField("Facultatif", text: $note, axis: .vertical).lineLimit(2...5) }.listRowBackground(Teinte.surface)
            }
            .scrollDismissesKeyboard(.interactively)
            .fondKaz()
            .navigationTitle("Terminer").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Continuer") { fermer() } } }
            .actionEnBas { Button("Enregistrer la séance") { let s = meneur.terminer(resume, ressenti: ressenti, note: note); fermer(); fini(s) }.buttonStyle(.principal).accessibilityIdentifier("enregistrerSeance") }
            .onAppear { resume = meneur.resume() }
        }
    }
}

/// Séance de cardio déjà faite, saisie en quelques secondes.
struct SaisieCardio: View {
    @Environment(Magasin.self) private var magasin
    @Environment(\.dismiss) private var fermer
    @State var machine: String
    @State private var date = Date.now
    @State private var minutes = 30
    @State private var resume = ResumeCardio(dureeActive: 1800)
    @State private var ressenti = 6
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Machine", selection: $machine) { ForEach(magasin.catalogue.equipements.filter { $0.categorie == .cardio }) { Text($0.nom).tag($0.id) } }
                    DatePicker("Début", selection: $date, in: ...Date.now)
                    Stepper("\(minutes) minutes", value: $minutes, in: 1...600)
                }
                .listRowBackground(Teinte.surface)
                Section("Mesures") { ChampsCardio(machine: machine, resume: $resume).id(machine) }.listRowBackground(Teinte.surface)
                Section("Comment c’était ?") { ChoixRessenti(valeur: $ressenti) }.listRowBackground(Teinte.surface)
                Section("Note") { TextField("Facultatif", text: $note, axis: .vertical) }.listRowBackground(Teinte.surface)
            }
            .scrollDismissesKeyboard(.interactively)
            .fondKaz()
            .navigationTitle("Cardio déjà fait").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } }
                ToolbarItem(placement: .confirmationAction) { Button("Enregistrer", action: enregistrer) }
            }
            .onChange(of: minutes) { _, m in resume.dureeActive = Double(m) * 60 }
        }
    }
    private func enregistrer() {
        resume.machineID = machine
        var s = Seance(genre: .machine, titre: magasin.catalogue.equipementParID[machine]?.nom ?? "Cardio", debut: date, fin: date.addingTimeInterval(resume.dureeActive), lieuID: magasin.lieu?.id, note: note, ressenti: ressenti, cardio: resume)
        s.kcal = Calories.estimer(s, poids: magasin.poids).rounded()
        magasin.enregistrer(s)
        publier(s, magasin)
        fermer()
    }
}
