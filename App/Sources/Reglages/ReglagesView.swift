import KazFitCore
import SwiftUI

extension Magasin {
    func lier<V>(_ k: WritableKeyPath<Reglages, V>) -> Binding<V> {
        Binding { self.reglages[keyPath: k] } set: { v in self.regler { $0[keyPath: k] = v } }
    }
}

struct ReglagesView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(\.dismiss) private var fermer

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink { ProfilView() } label: { Label("Profil et objectif", systemImage: "person.fill") }
                    NavigationLink { LieuxView() } label: {
                        LabeledContent { Text(magasin.lieu?.nom ?? "Aucun") } label: { Label("Lieux et matériel", systemImage: "mappin.and.ellipse") }
                    }
                    NavigationLink { SauvegardeView() } label: { Label("Sauvegarde et exports", systemImage: "externaldrive.fill") }
                }
                .listRowBackground(Teinte.surface)
                Section {
                    NavigationLink { ReglagesSeance() } label: { Label("Séance et repos", systemImage: "dumbbell.fill") }
                    NavigationLink { ReglagesSortie() } label: { Label("Course et extérieur", systemImage: "figure.run") }
                    NavigationLink { ReglagesCoeur() } label: { Label("Zones cardiaques", systemImage: "heart.fill") }
                    NavigationLink { CapteursView() } label: { Label("Capteurs Bluetooth", systemImage: "sensor.tag.radiowaves.forward.fill") }
                    NavigationLink { ReglagesRappels() } label: { Label("Rappels", systemImage: "bell.fill") }
                    NavigationLink { ReglagesConfidentialite() } label: { Label("Suivi du corps et Santé", systemImage: "lock.fill") }
                }
                .listRowBackground(Teinte.surface)
                Section {
                    Picker(selection: magasin.lier(\.theme)) {
                        ForEach(Reglages.Theme.allCases, id: \.self) { Text($0.nom).tag($0) }
                    } label: { Label("Apparence", systemImage: "circle.lefthalf.filled") }
                }
                .listRowBackground(Teinte.surface)
                Section {
                    NavigationLink { SecuriteView() } label: { Label("Sécurité et santé", systemImage: "cross.case.fill") }
                    NavigationLink { DiagnosticView() } label: { Label("Diagnostic", systemImage: "stethoscope") }
                    NavigationLink { AProposView() } label: { Label("À propos", systemImage: "info.circle.fill") }
                }
                .listRowBackground(Teinte.surface)
            }
            .fondKaz()
            .navigationTitle("Réglages")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fermer") { fermer() } } }
        }
        .preferredColorScheme(magasin.reglages.theme.schema)
    }
}

struct ProfilView: View {
    @Environment(Magasin.self) private var magasin
    var body: some View {
        Form {
            Section {
                Picker("Objectif", selection: magasin.lier(\.objectif)) { ForEach(Objectif.allCases, id: \.self) { Text($0.nom).tag($0) } }
                Picker("Niveau", selection: magasin.lier(\.niveau)) { ForEach(Niveau.allCases, id: \.self) { Text($0.nom).tag($0) } }
                Stepper("\(magasin.reglages.jours) séance\(magasin.reglages.jours > 1 ? "s" : "") par semaine", value: magasin.lier(\.jours), in: 1...6)
                Stepper("\(magasin.reglages.minutes) minutes par séance", value: magasin.lier(\.minutes), in: 10...120, step: 5)
            } footer: { Text("Ces choix guident le générateur de séances. Vos programmes existants ne changent pas.") }
            .listRowBackground(Teinte.surface)
            Section {
                ChoixMultiple(options: Zone.allCases, choix: magasin.lier(\.zones), nom: \.nom).padding(.vertical, 4)
            } header: { Text("Zones à ménager") } footer: { Text("Les exercices qui les sollicitent fortement ne vous seront pas proposés. Ce réglage ne remplace pas un avis médical.") }
            .listRowBackground(Teinte.surface)
            Section {
                Stepper(value: magasin.lier(\.poidsDefaut), in: 30...250, step: 0.5) { LabeledContent("Poids") { Text(Texte.kg(magasin.poids)).monospacedDigit() } }
                    .disabled(magasin.mesures.contains { $0.genre == .poids })
            } footer: {
                Text(magasin.mesures.contains { $0.genre == .poids } ? "Votre dernière pesée est utilisée." : "Sert seulement à estimer les calories.")
            }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz().navigationTitle("Profil").navigationBarTitleDisplayMode(.inline)
    }
}

struct ReglagesSeance: View {
    @Environment(Magasin.self) private var magasin
    var body: some View {
        Form {
            Section("Repos") {
                Stepper(value: magasin.lier(\.reposDefaut), in: 15...300, step: 15) { LabeledContent("Repos par défaut") { Text(Texte.duree(Double(magasin.reglages.reposDefaut))).monospacedDigit() } }
            }
            .listRowBackground(Teinte.surface)
            Section {
                Picker("Progression", selection: magasin.lier(\.progression)) { ForEach(MethodeProgression.allCases, id: \.self) { Text($0.nom).tag($0) } }
                Picker("Effort ressenti", selection: magasin.lier(\.methodeEffort)) { ForEach(Reglages.MethodeEffort.allCases, id: \.self) { Text($0.nom).tag($0) } }
            } footer: {
                Text(magasin.reglages.progression.aide + "\n\nRPE : effort de 1 à 10. RIR : répétitions qu’il vous restait. La saisie est toujours facultative.")
            }
            .listRowBackground(Teinte.surface)
            Section {
                Toggle("Garder l’écran allumé", isOn: magasin.lier(\.ecranAllume))
                Toggle("Sons", isOn: magasin.lier(\.sons))
                Toggle("Annonces vocales", isOn: magasin.lier(\.voix))
                Toggle("Vibrations", isOn: magasin.lier(\.vibrations))
                #if !LITE
                Toggle("Live Activity", isOn: magasin.lier(\.liveActivity))
                #endif
            } footer: { Text("Votre musique n’est jamais coupée : son volume baisse seulement pendant une annonce.") }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz().navigationTitle("Séance").navigationBarTitleDisplayMode(.inline)
    }
}

struct ReglagesSortie: View {
    @Environment(Magasin.self) private var magasin
    var body: some View {
        Form {
            Section {
                Toggle("Pause automatique", isOn: magasin.lier(\.pauseAuto))
                Picker("Tour automatique", selection: magasin.lier(\.tourAuto)) {
                    Text("Aucun").tag(0.0); Text("500 m").tag(500.0); Text("1 km").tag(1000.0); Text("5 km").tag(5000.0)
                }
                Toggle("Annoncer chaque tour", isOn: magasin.lier(\.annonceKm))
            }
            .listRowBackground(Teinte.surface)
            Section {
                Picker("Masquer départ et arrivée", selection: magasin.lier(\.masquage)) {
                    Text("Non").tag(0.0); Text("200 m").tag(200.0); Text("500 m").tag(500.0); Text("1 km").tag(1000.0)
                }
            } footer: { Text("S’applique aux fichiers GPX et aux images que vous partagez. Le tracé complet reste dans l’app.") }
            .listRowBackground(Teinte.surface)
            Section {
                Toggle("Météo avant une sortie", isOn: magasin.lier(\.meteo))
            } footer: { Text("Facultatif. Envoie à Open-Meteo une position arrondie à 11 km environ, sans identifiant.") }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz().navigationTitle("Course et extérieur").navigationBarTitleDisplayMode(.inline)
    }
}

struct ReglagesCoeur: View {
    @Environment(Magasin.self) private var magasin
    @State private var age = 35
    var body: some View {
        let z = magasin.reglages.zonesFC
        Form {
            Section {
                Stepper(value: magasin.lier(\.zonesFC.fcMax), in: 120...220) { LabeledContent("Fréquence maximale") { Text("\(z.fcMax) bpm").monospacedDigit() } }
                Stepper(value: $age, in: 12...95) { LabeledContent("Âge") { Text("\(age) ans").monospacedDigit() } }
                Button("Estimer : \(ZonesFC.fcMax(age: age)) bpm") { magasin.regler { $0.zonesFC.fcMax = ZonesFC.fcMax(age: age) } }
            } footer: { Text("Formule de Tanaka : 208 − 0,7 × âge. C’est une moyenne, votre maximum réel peut s’en écarter de 10 bpm. L’âge n’est pas enregistré.") }
            .listRowBackground(Teinte.surface)
            Section {
                ForEach(1...5, id: \.self) { i in
                    Stepper(value: borne(i - 1), in: plage(i - 1), step: 1) {
                        VStack(alignment: .leading) {
                            Text("Zone \(i), \(ZonesFC.noms[i - 1].lowercased())").font(.headline)
                            Text("\(z.plage(i).lowerBound) à \(z.plage(i).upperBound) bpm, dès \(Int((z.bornes[i - 1] * 100).rounded())) %").font(.subheadline).foregroundStyle(Teinte.encreDouce)
                        }
                    }
                }
                Button("Valeurs par défaut") { magasin.regler { $0.zonesFC.bornes = ZonesFC().bornes } }
            } header: { Text("Zones") }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz().navigationTitle("Zones cardiaques").navigationBarTitleDisplayMode(.inline)
    }
    private func borne(_ i: Int) -> Binding<Double> {
        Binding { magasin.reglages.zonesFC.bornes[i] * 100 } set: { v in magasin.regler { $0.zonesFC.bornes[i] = (v / 100 * 100).rounded() / 100 } }
    }
    private func plage(_ i: Int) -> ClosedRange<Double> {
        let b = magasin.reglages.zonesFC.bornes.map { ($0 * 100).rounded() }
        return (i == 0 ? 30 : b[i - 1] + 2)...(i == 4 ? 98 : b[i + 1] - 2)
    }
}

struct ReglagesRappels: View {
    @Environment(Magasin.self) private var magasin
    @State private var refuse = false
    private static let jours = Calendar.current.weekdaySymbols
    var body: some View {
        Form {
            if refuse {
                Section {
                    Remarque(texte: "Les notifications sont refusées pour KazFit. L’app fonctionne sans, mais ne peut pas vous prévenir.", genre: .alerte)
                    Button("Ouvrir les réglages iOS") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }
                }
                .listRowBackground(Teinte.surface)
            }
            Section {
                Toggle("Rappel des séances", isOn: magasin.lier(\.rappels))
                if magasin.reglages.rappels {
                    Picker("Prévenir", selection: magasin.lier(\.rappelMinutes)) {
                        ForEach([0, 10, 30, 60, 120], id: \.self) { m in Text(m == 0 ? "À l’heure" : "\(Texte.dureeLongue(Double(m) * 60)) avant").tag(m) }
                    }
                }
                Picker("Heure des séances", selection: magasin.lier(\.heure)) { ForEach(5...22, id: \.self) { Text("\($0) h").tag($0) } }
            }
            .listRowBackground(Teinte.surface)
            Section {
                Toggle("Rappel de sauvegarde", isOn: magasin.lier(\.rappelSauvegarde))
                if magasin.reglages.rappelSauvegarde {
                    Picker("Jour", selection: magasin.lier(\.jourSauvegarde)) { ForEach(1...7, id: \.self) { Text(Self.jours[$0 - 1].capitalized).tag($0) } }
                }
            } footer: { Text("Une fois par semaine, à 19 h.") }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz().navigationTitle("Rappels").navigationBarTitleDisplayMode(.inline)
        .task { await verifier(demander: false) }
        .onChange(of: magasin.reglages) { a, b in
            Task { await verifier(demander: (b.rappels && !a.rappels) || (b.rappelSauvegarde && !a.rappelSauvegarde)) }
        }
    }
    private func verifier(demander: Bool) async {
        if demander { _ = await Rappels.autoriser() }
        let s = await Rappels.centre.notificationSettings().authorizationStatus
        refuse = s == .denied
        await Rappels.actualiser(magasin)
    }
}

struct ReglagesConfidentialite: View {
    @Environment(Magasin.self) private var magasin
    var body: some View {
        Form {
            Section {
                Toggle("Poids, mensurations et photos", isOn: magasin.lier(\.suiviCorps))
                if magasin.reglages.suiviCorps { Toggle("Protéger les photos par Face ID", isOn: magasin.lier(\.verrouPhotos)) }
            } footer: { Text("Facultatif et masqué par défaut. Les photos restent dans l’app et ne sont exportées que sur votre demande.") }
            .listRowBackground(Teinte.surface)
            #if !LITE
            SectionSante()
            #endif
        }
        .fondKaz().navigationTitle("Suivi du corps").navigationBarTitleDisplayMode(.inline)
    }
}

struct SecuriteView: View {
    static let avertissement = "KazFit ne remplace pas un avis médical. En cas de maladie, de grossesse, de blessure ou de longue pause, parlez-en à un professionnel de santé avant de commencer."
    var body: some View {
        List {
            Section { Text(Self.avertissement) }.listRowBackground(Teinte.surface)
            Section("Arrêtez-vous tout de suite") {
                Text("Douleur dans la poitrine, malaise, essoufflement anormal, vertige : arrêtez l’effort et appelez les secours.")
                appel("15", "SAMU")
                appel("112", "Urgences, partout en Europe")
            }
            .listRowBackground(Teinte.surface)
            Section("Charges lourdes, seul") {
                Label("Réglez les barres de sécurité du rack juste sous la position basse.", systemImage: "square.grid.3x3.topleft.filled")
                Label("Au développé couché sans rack, ne verrouillez pas les disques : vous pourrez les laisser glisser.", systemImage: "circle.circle.fill")
                Label("Gardez une ou deux répétitions de réserve.", systemImage: "gauge.with.needle")
            }
            .listRowBackground(Teinte.surface)
            Section("Chaleur") {
                Text("Par temps chaud et humide, sortez tôt ou tard, buvez régulièrement et ralentissez. Maux de tête, frissons ou confusion : arrêtez-vous à l’ombre et appelez les secours.")
            }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz().navigationTitle("Sécurité et santé").navigationBarTitleDisplayMode(.inline)
    }
    @ViewBuilder private func appel(_ n: String, _ t: String) -> some View {
        if let u = URL(string: "tel:\(n)") { Link(destination: u) { LabeledContent { Text(n).chiffreAdaptable(24) } label: { Label(t, systemImage: "phone.fill") } } }
    }
}

struct AProposView: View {
    @Environment(Magasin.self) private var magasin
    var body: some View {
        List {
            Section {
                LabeledContent("Exercices", value: "\(magasin.catalogue.exercices.count)")
                LabeledContent("Programmes fournis", value: "\(magasin.fournis.count)")
                if magasin.illisibles > 0 {
                    Remarque(texte: "\(magasin.illisibles) élément(s) enregistré(s) par une autre version ne peuvent pas être lus. Ils sont conservés.", genre: .alerte)
                }
            }
            .listRowBackground(Teinte.surface)
            Section("Vie privée") {
                Text("Aucun compte, aucun serveur, aucune publicité, aucune mesure d’audience. Vos données restent sur cet iPhone et dans vos sauvegardes.")
                Text("Deux fonctions utilisent internet : les fonds de carte d’Apple et la météo, si vous l’activez.")
            }
            .listRowBackground(Teinte.surface)
            Section("Calculs") {
                Text("1RM estimé. " + Force.formule + ".")
                Text("Calories. " + Calories.methode)
            }
            .listRowBackground(Teinte.surface)
            Section("Licence") {
                Text("KazFit est un logiciel libre sous licence MIT. Textes, icône et illustrations sont originaux.")
                if let u = URL(string: "https://github.com/jeho974/kazfit") { Link("Code source", destination: u) }
            }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz().navigationTitle("À propos").navigationBarTitleDisplayMode(.inline)
    }
}
