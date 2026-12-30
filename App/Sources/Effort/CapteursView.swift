import KazFitCore
import SwiftUI

struct CapteursView: View {
    @Environment(Capteurs.self) private var capteurs
    @Environment(Magasin.self) private var magasin
    var body: some View {
        List {
            Section {
                switch capteurs.etat {
                case .refuse:
                    Remarque(texte: "Bluetooth refusé. L’app reste entièrement utilisable, en saisie manuelle.", genre: .alerte)
                    if let u = URL(string: UIApplication.openSettingsURLString) { Link("Autoriser dans Réglages", destination: u) }
                case .eteint: Remarque(texte: "Le Bluetooth est éteint. Activez-le dans le centre de contrôle.", genre: .alerte)
                case .absent: Remarque(texte: "Cet appareil n’a pas de Bluetooth basse consommation.", genre: .alerte)
                default: Remarque(texte: "Mettez votre ceinture ou réveillez la machine. KazFit lit les mesures et ne commande jamais une machine.")
                }
            }
            .listRowBackground(Teinte.surface)
            if !capteurs.connectes.isEmpty {
                Section("Connectés") {
                    ForEach(capteurs.connectes.sorted { $0.value < $1.value }, id: \.key) { id, nom in
                        HStack { Label(nom, systemImage: "checkmark.circle.fill"); Spacer(); Button("Oublier", role: .destructive) { capteurs.oublier(id) }.buttonStyle(.borderless).frame(minHeight: 44) }
                    }
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        VStack(alignment: .leading, spacing: 12) {
                            if let f = capteurs.fc { Valeur("\(f)", "Zone \(magasin.reglages.zonesFC.zone(f))", unite: "bpm", taille: 44) }
                            if let m = capteurs.machineActive {
                                RangeeValeurs {
                                    if let v = m.vitesse { Valeur(Texte.nombre(v, 1), "Vitesse", unite: "km/h") }
                                    if let w = m.watts { Valeur("\(Int(w))", "Puissance", unite: "W") }
                                    if let c = m.cadence { Valeur("\(Int(c))", "Cadence", unite: "/min") }
                                }
                            }
                            if capteurs.fc == nil, capteurs.machineActive == nil { Text("Connecté, en attente de mesures.").foregroundStyle(Teinte.encreDouce) }
                        }
                    }
                }
                .listRowBackground(Teinte.surface)
            }
            Section {
                ForEach(capteurs.trouves.filter { capteurs.connectes[$0.id] == nil }.sorted { $0.signal > $1.signal }) { a in
                    Button { capteurs.connecter(a) } label: {
                        HStack {
                            Label(a.nom, systemImage: a.cardio ? "heart.fill" : "figure.run.treadmill")
                            Spacer()
                            if capteurs.enConnexion.contains(a.id) { ProgressView() } else { Text("Connecter").foregroundStyle(Teinte.flamboyant) }
                        }
                        .frame(minHeight: 44)
                    }
                    .foregroundStyle(Teinte.encre)
                }
                if capteurs.recherche, capteurs.etat == .pret { HStack(spacing: 12) { ProgressView(); Text("Recherche des appareils proches").foregroundStyle(Teinte.encreDouce) } }
            } header: { Text("À proximité") } footer: { Text("Compatibles : ceintures au standard Heart Rate, tapis, vélos, rameurs et elliptiques au standard FTMS.") }
            .listRowBackground(Teinte.surface)
        }
        .fondKaz()
        .navigationTitle("Capteurs").navigationBarTitleDisplayMode(.inline)
        .onAppear { capteurs.chercher(true) }
        .onDisappear { capteurs.chercher(false) }
    }
}

/// Météo du lieu, facultative. La position envoyée est arrondie à environ 11 km.
struct MeteoVue: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Meneur.self) private var meneur
    @State private var meteo: Meteo?
    @State private var erreur: String?
    var body: some View {
        if magasin.reglages.meteo {
            VStack(alignment: .leading, spacing: 10) {
                if let m = meteo {
                    RangeeValeurs {
                        Valeur("\(Int(m.ressenti.rounded()))°", "Ressenti")
                        Valeur("\(Int(m.humidite))", "Humidité", unite: "%")
                        Valeur("\(Int(m.vent.rounded()))", "Vent", unite: "km/h")
                    }
                    Remarque(texte: m.conseil, genre: m.vigilance >= .forte ? .alerte : .info)
                    Link("Données Open-Meteo", destination: URL(string: "https://open-meteo.com")!).font(.footnote).frame(minHeight: 44)
                } else if let erreur { Remarque(texte: erreur) } else { HStack(spacing: 10) { ProgressView(); Text("Météo du lieu").foregroundStyle(Teinte.encreDouce) } }
            }
            .task { await charger() }
        }
    }
    private func charger() async {
        guard meteo == nil else { return }
        meneur.localisation.demander()
        guard let p = await meneur.localisation.position(), let u = Meteo.url(lat: p.0, lon: p.1) else { erreur = "Météo indisponible sans votre position. La séance fonctionne quand même."; return }
        do {
            var r = URLRequest(url: u)
            r.timeoutInterval = 12
            let (d, _) = try await URLSession.shared.data(for: r)
            meteo = try Meteo.lire(d, date: .now)
        } catch { erreur = "Météo indisponible hors connexion." }
    }
}
