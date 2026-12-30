import KazFitCore
import SwiftUI

/// Recherche d'un exercice à ajouter, en commençant par ceux qui sont faisables ici.
struct ChoixExercice: View {
    @Environment(Magasin.self) private var magasin
    @Environment(\.dismiss) private var fermer
    var titre: String
    var choisi: (Exercice) -> Void
    @State private var filtre: Filtre = { var f = Filtre(); f.lieuActif = true; return f }()
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Flux {
                        Pastille("Faisable ici", choisie: filtre.lieuActif) { filtre.lieuActif.toggle() }
                        Pastille("Favoris", icone: "heart", choisie: filtre.favoris) { filtre.favoris.toggle() }
                        ForEach(GroupeMusculaire.allCases, id: \.self) { g in
                            Pastille(g.nom, choisie: filtre.groupes.contains(g)) { if filtre.groupes.contains(g) { filtre.groupes.remove(g) } else { filtre.groupes.insert(g) } }
                        }
                    }
                    .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                }
                let l = magasin.catalogue.filtrer(filtre, disponible: magasin.disponible, favoris: magasin.favoris).filter { $0.schema != .cardio }
                Section("\(l.count) exercices") {
                    ForEach(l) { x in
                        Button { choisi(x); fermer() } label: { LigneExercice(exercice: x, favori: magasin.favoris.contains(x.id)) }
                    }
                }
                .listRowBackground(Teinte.surface)
            }
            .fondKaz()
            .searchable(text: $filtre.texte, placement: .navigationBarDrawer(displayMode: .always), prompt: "Chercher un exercice")
            .scrollDismissesKeyboard(.immediately)
            .autocorrectionDisabled()
            .navigationTitle(titre).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } } }
        }
    }
}

/// Remplacement selon le matériel réellement libre à cet instant.
struct RemplacerView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    @Environment(\.dismiss) private var fermer
    let index: Int
    @State private var pris: Set<String> = []

    var body: some View {
        NavigationStack {
            List {
                if let s = pilote.seance, s.exercices.indices.contains(index), let x = magasin.catalogue.parID[s.exercices[index].exerciceID] {
                    let ici = magasin.lieu(s.lieuID)?.materiel ?? magasin.disponible
                    let utiles = x.materiel.joined().filter { ici.contains($0) }
                    let mal = s.exercices[index].douleur == true
                    let l = magasin.catalogue.remplacants(de: x.id, disponible: ici.subtracting(pris), zones: magasin.reglages.zones.union(mal ? Set(x.zones) : []), exclus: Set(s.exercices.map(\.exerciceID)))
                    if !utiles.isEmpty {
                        Section {
                            ChoixMultiple(options: Array(utiles), choix: $pris) { magasin.catalogue.equipementParID[$0]?.nom ?? $0 }.padding(.vertical, 4)
                        } header: { Text("Matériel occupé") } footer: { Text("Cochez ce qui n’est pas libre : la liste s’adapte.") }
                        .listRowBackground(Teinte.surface)
                    }
                    if mal { Section { Remarque(texte: "Ces choix évitent les zones que l’exercice arrêté sollicite fortement. Arrêtez-vous si la douleur revient.") }.listRowBackground(Teinte.surface) }
                    Section("Remplacer « \(x.nom) » par") {
                        ForEach(l) { r in Button { remplacer(r, mal: mal) } label: { LigneExercice(exercice: r) } }
                        if l.isEmpty { Text("Aucun équivalent avec le matériel libre. Passez à l’exercice suivant.").foregroundStyle(Teinte.encreDouce) }
                    }
                    .listRowBackground(Teinte.surface)
                }
            }
            .fondKaz()
            .navigationTitle("Remplacer").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } } }
        }
        .presentationDetents([.large])
    }

    private func remplacer(_ r: Exercice, mal: Bool) {
        guard let s = pilote.seance else { return }
        let ancien = s.exercices[index]
        var n = magasin.preparer(exercice: r, avant: s)
        let restantes = max(1, ancien.series.filter { !$0.faite && $0.type != .echauffement }.count)
        n.series = Array(n.series.prefix(restantes)) + (restantes > n.series.count ? (n.series.count..<restantes).map { _ in var x = n.series[0]; x.id = UUID(); return x } : [])
        n.groupe = ancien.groupe
        let commence = ancien.series.contains(where: \.faite) || mal
        pilote.modifier { a in
            if commence {
                a.exercices[index].series.removeAll { !$0.faite }
                a.exercices.insert(n, at: index + 1)
            } else { a.exercices[index] = n }
        }
        pilote.choisir(exercice: commence ? index + 1 : index)
        fermer()
    }
}

struct OrdreView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    @Environment(\.dismiss) private var fermer
    var body: some View {
        NavigationStack {
            List {
                ForEach(pilote.seance?.exercices ?? []) { e in
                    HStack { Text(magasin.nom(e.exerciceID)); Spacer(); Text("\(e.series.filter(\.faite).count)/\(e.series.count)").monospacedDigit().foregroundStyle(Teinte.encreDouce) }
                }
                .onMove { a, b in deplacer { $0.move(fromOffsets: a, toOffset: b) } }
                .onDelete { d in deplacer { $0.remove(atOffsets: d) } }
                .listRowBackground(Teinte.surface)
            }
            .environment(\.editMode, .constant(.active))
            .fondKaz()
            .navigationTitle("Réorganiser").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { fermer() } } }
        }
    }
    /// L'exercice en cours reste choisi, même s'il change de place.
    private func deplacer(_ f: (inout [ExerciceSeance]) -> Void) {
        let id = pilote.exercice?.id
        pilote.modifier { f(&$0.exercices) }
        if let i = pilote.seance?.exercices.firstIndex(where: { $0.id == id }) { pilote.choisir(exercice: i) }
        else if let s = pilote.seance, let p = Deroulement.courante(s) { pilote.choisir(p) }
    }
}

struct ChoixRessenti: View {
    @Binding var valeur: Int
    static let mots = ["Très facile", "Facile", "Léger", "Modéré", "Soutenu", "Assez dur", "Dur", "Très dur", "Extrême", "Maximal"]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(valeur)").chiffreAdaptable(40)
                Text(Self.mots[valeur - 1]).font(.headline)
            }
            Slider(value: Binding { Double(valeur) } set: { valeur = Int($0.rounded()) }, in: 1...10, step: 1) { Text("Ressenti") } minimumValueLabel: { Text("1") } maximumValueLabel: { Text("10") }
                .accessibilityValue("\(valeur) sur 10, \(Self.mots[valeur - 1])")
        }
    }
}

struct FinView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    @Environment(\.dismiss) private var fermer
    var fini: (Seance?) -> Void
    @State private var ressenti = 6
    @State private var note = ""
    var body: some View {
        NavigationStack {
            Form {
                if let s = pilote.seance {
                    let restantes = s.exercices.reduce(0) { $0 + $1.series.filter { !$0.faite }.count }
                    if s.seriesFaites == 0 { Section { Remarque(texte: "Aucune série de travail validée : la séance ne sera pas enregistrée.", genre: .alerte) }.listRowBackground(Teinte.surface) }
                    else if restantes > 0 { Section { Remarque(texte: "\(restantes) série\(restantes > 1 ? "s" : "") non faite\(restantes > 1 ? "s" : "") ne \(restantes > 1 ? "seront" : "sera") pas comptée\(restantes > 1 ? "s" : "").") }.listRowBackground(Teinte.surface) }
                }
                Section("Comment c’était ?") { ChoixRessenti(valeur: $ressenti) }.listRowBackground(Teinte.surface)
                Section("Note") { TextField("Facultatif", text: $note, axis: .vertical).lineLimit(2...5) }.listRowBackground(Teinte.surface)
            }
            .fondKaz()
            .navigationTitle("Terminer").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Continuer") { fermer() } } }
            .actionEnBas {
                Button("Enregistrer la séance") { let r = pilote.terminer(ressenti: ressenti, note: note); fermer(); fini(r) }.buttonStyle(.principal).accessibilityIdentifier("enregistrerSeance")
            }
            .onAppear { note = pilote.seance?.note ?? "" }
        }
        .presentationDetents([.large])
    }
}

/// Bilan d'une séance qui vient de finir.
struct BilanView: View {
    @Environment(Magasin.self) private var magasin
    let seance: Seance
    var fermer: () -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Séance enregistrée").font(.titreEcran).accessibilityAddTraits(.isHeader)
                ResumeSeance(seance: seance)
                Lambrequin(jours: magasin.joursSemaine)
            }
            .padding(16)
        }
        .background(Teinte.fond)
        .navigationTitle("Bilan").navigationBarTitleDisplayMode(.inline)
        .actionEnBas { Button("Fermer", action: fermer).buttonStyle(.principal).accessibilityIdentifier("fermerBilan") }
        .onAppear { if !Records.battus(par: seance, avant: magasin.seances, magasin.catalogue).isEmpty { Sons.commun.bip(.fin) } }
    }
}

/// Chiffres, records et comparaison. Sert au bilan et à l'historique.
struct ResumeSeance: View {
    @Environment(Magasin.self) private var magasin
    let seance: Seance
    var body: some View {
        let volume = Force.volume(seance, magasin.catalogue)
        let records = Records.battus(par: seance, avant: magasin.seances, magasin.catalogue)
        let pareille = magasin.seances.first { $0.id != seance.id && $0.debut < seance.debut && $0.genre == seance.genre && $0.titre == seance.titre }
        VStack(alignment: .leading, spacing: 18) {
            RangeeValeurs {
                Valeur(Texte.dureeLongue(seance.duree), "Durée")
                if let d = seance.cardio?.distance, d > 0 { Valeur(Texte.km(d), "Distance", unite: "km") }
                if volume > 0 { Valeur(Texte.nombre(volume, 0), "Volume", unite: "kg") }
                if seance.seriesFaites > 0 { Valeur("\(seance.seriesFaites)", seance.seriesFaites > 1 ? "Séries" : "Série") }
            }
            if let c = seance.cardio { DetailCardio(cardio: c) }
            RangeeValeurs {
                if let k = seance.kcal, k > 0 { Valeur("≈ \(Int(k))", "Calories, estimation", unite: "kcal", taille: 24) }
                if let r = seance.ressenti { Valeur("\(r)/10", "Ressenti", taille: 24) }
            }
            if !records.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label(records.count > 1 ? "\(records.count) records" : "Record", systemImage: "trophy.fill").font(.titreBloc).foregroundStyle(Teinte.soleil)
                    ForEach(records) { r in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(magasin.catalogue.nom(r.exerciceID)).font(.subheadline)
                            Text("\(r.genre.nom) : \(r.texte)").font(.headline)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Teinte.fondSoleil, in: .rect(cornerRadius: 18))
            }
            if let p = pareille, volume > 0 {
                let v = Force.volume(p, magasin.catalogue), d = v > 0 ? (volume - v) / v * 100 : 0
                Remarque(texte: "Par rapport au \(p.debut.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "fr_FR")))) : volume \(d >= 0 ? "+" : "−")\(Texte.nombre(abs(d), 0)) %, durée \(Texte.dureeLongue(p.duree)) → \(Texte.dureeLongue(seance.duree)).")
            }
        }
    }
}

/// Mesures d'une sortie ou d'une machine, sans celles qui manquent.
private struct DetailCardio: View {
    @Environment(Magasin.self) private var magasin
    let cardio: ResumeCardio
    private var lignes: [(String, String)] {
        var l: [(String, String)] = []
        if let m = cardio.machineID { l.append(("Machine", magasin.catalogue.equipementParID[m]?.nom ?? m)) }
        if let a = cardio.allure {
            if ["rameur", "skierg"].contains(cardio.machineID ?? "") { l.append(("Temps aux 500 m", Texte.duree(a / 2))) }
            else if cardio.activite == .velo || cardio.machineID != nil { l.append(("Vitesse moyenne", "\(Texte.nombre(3600 / a, 1)) km/h")) }
            else { l.append(("Allure moyenne", "\(Texte.allure(a)) /km")) }
        }
        if let v = cardio.denivelePlus, cardio.activite != nil { l.append(("Dénivelé", "+\(Int(v)) m, −\(Int(cardio.deniveleMoins ?? 0)) m")) }
        if let v = cardio.inclinaison { l.append(("Inclinaison", "\(Texte.nombre(v, 1)) %")) }
        if let v = cardio.watts { l.append(("Puissance moyenne", "\(Int(v)) W")) }
        if let v = cardio.resistance { l.append(("Résistance", Texte.nombre(v, 1))) }
        if let v = cardio.cadence { l.append(("Cadence", "\(Int(v)) /min")) }
        if let v = cardio.etages { l.append(("Étages", "\(v)")) }
        if let v = cardio.rounds { l.append(("Tours", "\(v)")) }
        if let v = cardio.fcMoyenne { l.append(("Fréquence moyenne", "\(v) bpm, zone \(magasin.reglages.zonesFC.zone(v))")) }
        if let v = cardio.fcMax { l.append(("Fréquence maximale", "\(v) bpm")) }
        if let v = cardio.signalPerdu { l.append(("Sans signal GPS", Texte.dureeLongue(v))) }
        return l
    }
    var body: some View {
        if !lignes.isEmpty {
            VStack(spacing: 0) {
                ForEach(lignes, id: \.0) { t, v in
                    LabeledContent(t) { Text(v).font(.headline.monospacedDigit()).foregroundStyle(Teinte.encre) }.frame(minHeight: 38)
                    if t != lignes.last?.0 { Divider() }
                }
            }
            .bloc(14)
        }
    }
}
