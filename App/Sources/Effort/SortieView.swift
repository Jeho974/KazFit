import KazFitCore
import MapKit
import SwiftUI

extension View {
    /// Écran allumé pendant l'effort, si l'option est active.
    func ecranAllume(_ actif: Bool) -> some View {
        onAppear { UIApplication.shared.isIdleTimerDisabled = actif }.onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

/// Sortie en cours : trois chiffres lisibles en courant, la carte et une pause facile à toucher.
struct SortieView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Meneur.self) private var meneur
    @Environment(\.dismiss) private var fermer
    @State private var fin = false
    @State private var abandon = false
    @State private var bilan: Seance?
    @State private var carte = true

    var body: some View {
        NavigationStack {
            Group {
                if let bilan { BilanView(seance: bilan) { fermer() } } else if meneur.etat != nil { contenu } else { Color.clear.onAppear { fermer() } }
            }
            .background(Teinte.fond)
        }
        .ecranAllume(magasin.reglages.ecranAllume)
        .interactiveDismissDisabled()
    }

    private var contenu: some View {
        TimelineView(.periodic(from: .now, by: 1)) { c in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    etatSignal(c.date)
                    if let s = meneur.segment { BandeSegment(segment: s) }
                    principal(c.date)
                    if carte, let points = meneur.suivi?.points, points.count > 1 {
                        CarteParcours(points: points, suivre: true).frame(height: 240).clipShape(.rect(cornerRadius: 18))
                    }
                    if let t = meneur.suivi?.tours, !t.isEmpty { ToursView(tours: t.reversed(), total: t.count) }
                }
                .padding(16)
            }
        }
        .navigationTitle(meneur.seance?.titre ?? "").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { Button("Réduire", systemImage: "chevron.down") { fermer() } }
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Actions", systemImage: "ellipsis") {
                    if meneur.segment != nil { Button("Passer l’étape", systemImage: "forward.end") { meneur.passer() } }
                    Toggle("Afficher la carte", isOn: $carte)
                    Button("Abandonner", systemImage: "trash", role: .destructive) { abandon = true }
                }
            }
        }
        .actionEnBas {
            if meneur.enPause {
                HStack(spacing: 10) {
                    Button("Terminer", systemImage: "flag.checkered") { fin = true }.buttonStyle(.secondaire).accessibilityIdentifier("terminerEffort")
                    Button("Reprendre", systemImage: "play.fill") { meneur.relancer() }.buttonStyle(.principal)
                }
                .lineLimit(1).minimumScaleFactor(0.6)
            } else {
                HStack(spacing: 10) {
                    Button("Tour", systemImage: "flag") { meneur.tour() }.buttonStyle(.secondaire)
                    Button("Pause", systemImage: "pause.fill") { meneur.pauser() }.buttonStyle(.principal).accessibilityIdentifier("pause")
                }
            }
        }
        .sheet(isPresented: $fin) { FinEffort { bilan = $0 } }
        .confirmationDialog("Abandonner la sortie ?", isPresented: $abandon, titleVisibility: .visible) {
            Button("Abandonner et effacer", role: .destructive) { meneur.abandonner(); fermer() }
        } message: { Text("Le parcours enregistré sera supprimé.") }
    }

    @ViewBuilder private func etatSignal(_ t: Date) -> some View {
        switch meneur.localisation.etat {
        case .refuse:
            VStack(alignment: .leading, spacing: 10) {
                Remarque(texte: "Position refusée : le temps est compté, mais pas la distance.", genre: .alerte)
                if let u = URL(string: UIApplication.openSettingsURLString) { Link("Autoriser dans Réglages", destination: u).frame(minHeight: 44) }
            }
        case .approximatif: Remarque(texte: "Position approximative : activez « Position exacte » dans Réglages pour mesurer la distance.", genre: .alerte)
        default:
            if meneur.enPause { Label("En pause", systemImage: "pause.circle.fill").font(.headline) }
            else if meneur.suivi?.points.isEmpty ?? true { Label("Recherche du GPS, restez à découvert", systemImage: "location.magnifyingglass").font(.headline) }
            else if meneur.suivi?.signalFaible(t) ?? false { Remarque(texte: "Signal GPS perdu. Le trou ne sera pas inventé dans la distance.", genre: .alerte) }
            else if meneur.suivi?.arretAuto ?? false { Label("Pause automatique, repartez quand vous voulez", systemImage: "pause.circle").font(.headline) }
        }
    }

    private func principal(_ t: Date) -> some View {
        let s = meneur.suivi
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Texte.km(s?.distance ?? 0)).font(.chiffre(92)).lineLimit(1).minimumScaleFactor(0.5)
                Text("km").font(.title2.weight(.bold)).foregroundStyle(Teinte.encreDouce)
            }
            .accessibilityElement(children: .combine)
            RangeeValeurs {
                Valeur(Texte.duree(meneur.temps(t)), "Durée", taille: 44)
                if meneur.etat?.activite == .velo {
                    Valeur(s?.allureInstantanee(t).map { Texte.nombre(3600 / $0, 1) } ?? "–", "Vitesse", unite: "km/h", taille: 44)
                } else { Valeur(Texte.allure(s?.allureInstantanee(t)), "Allure", unite: "/km", taille: 44) }
            }
            RangeeValeurs {
                if meneur.etat?.activite == .velo { Valeur(s?.allureMoyenne.map { Texte.nombre(3600 / $0, 1) } ?? "–", "Moyenne", unite: "km/h", taille: 26) }
                else { Valeur(Texte.allure(s?.allureMoyenne), "Moyenne", unite: "/km", taille: 26) }
                Valeur("\(Int(s?.denivele.plus ?? 0))", "Dénivelé +", unite: "m", taille: 26)
                if let f = meneur.capteurs.fc { Valeur("\(f)", "Zone \(magasin.reglages.zonesFC.zone(f))", unite: "bpm", taille: 26) }
                else if let k = meneur.localisation.cadence { Valeur("\(Int(k))", "Cadence", unite: "pas/min", taille: 26) }
            }
        }
    }

    /// Étape en cours d'une séance guidée.
    private struct BandeSegment: View {
        @Environment(Meneur.self) private var meneur
        let segment: Segment
        var body: some View {
            TimelineView(.periodic(from: .now, by: 0.5)) { c in
                let a = meneur.etat?.avancement, p = meneur.etat?.plan ?? PlanIntervalles(nom: "", segments: [])
                let calme = segment.genre.calme, texte = calme ? Teinte.surLagon : Teinte.surFlamboyant
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(segment.libelle).font(.titreBloc)
                        Text(meneur.suivant.map { "Ensuite : \($0.libelle), \($0.texteBut)" } ?? segment.consigne).font(.footnote)
                    }
                    Spacer()
                    if let r = a?.reste(p, temps: meneur.temps(c.date)) { Text(Texte.duree(r.rounded(.up))).font(.chiffre(46)) }
                    else if let d = a?.resteDistance(p, distance: meneur.distance) { Text("\(Int(d)) m").font(.chiffre(46)) }
                }
                .foregroundStyle(texte).padding(14)
                .background(calme ? Teinte.lagon : Teinte.flamboyant, in: .rect(cornerRadius: 18))
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// Parcours sur la carte. Un trou de signal reste un trou : les tronçons ne sont pas reliés.
struct CarteParcours: View {
    let points: [PointGPS]
    var suivre = false
    @State private var camera = MapCameraPosition.automatic
    var body: some View {
        let t = Trace.alleger(points)
        Map(position: $camera, interactionModes: suivre ? [] : [.pan, .zoom]) {
            ForEach(Array(t.enumerated()), id: \.offset) { _, l in
                if l.count > 1 { MapPolyline(coordinates: l.map(\.coordonnee)).stroke(Teinte.flamboyant, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)) }
            }
            if let a = points.first { Marker("Départ", systemImage: "flag", coordinate: a.coordonnee).tint(Teinte.lagon) }
            if let z = points.last {
                if suivre { Annotation("Vous", coordinate: z.coordonnee) { Circle().fill(Teinte.flamboyant).stroke(.white, lineWidth: 3).frame(width: 20, height: 20) } }
                else { Marker("Arrivée", systemImage: "flag.checkered", coordinate: z.coordonnee).tint(Teinte.flamboyant) }
            }
        }
        .mapStyle(.standard(elevation: .flat))
        .accessibilityLabel("Carte du parcours")
    }
}
extension PointGPS { var coordonnee: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) } }

struct ToursView: View {
    let tours: [Tour]
    let total: Int
    var velo = false
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Tours").font(.titreBloc).padding(.bottom, 6)
            let mieux = tours.compactMap(\.allure).min() ?? 1
            ForEach(Array(tours.enumerated()), id: \.offset) { i, t in
                let n = tours.count > 1 && tours.first != nil && total == tours.count && inverse ? total - i : i + 1
                HStack(spacing: 10) {
                    Text("\(n)").font(.headline.monospacedDigit()).frame(width: 30, alignment: .leading)
                    Text(t.allure.map { velo ? "\(Texte.nombre(3600 / $0, 1)) km/h" : "\(Texte.allure($0)) /km" } ?? "–").chiffreAdaptable(20).lineLimit(1).minimumScaleFactor(0.7).frame(minWidth: 104, alignment: .leading)
                    GeometryReader { g in
                        Capsule().fill(Teinte.lagon).frame(width: max(6, g.size.width * min(1, mieux / max(1, t.allure ?? .infinity))), height: 8).frame(maxHeight: .infinity)
                    }
                    Text(t.distance >= 999 ? "\(Texte.km(t.distance)) km" : "\(Int(t.distance)) m").font(.footnote.monospacedDigit()).foregroundStyle(Teinte.encreDouce)
                }
                .frame(minHeight: 34)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Tour \(n), \(Int(t.distance)) mètres en \(Texte.duree(t.duree))")
            }
        }
    }
    /// Pendant la sortie, le dernier tour est montré en premier.
    var inverse = false
    init(tours: [Tour], total: Int, velo: Bool = false) { self.tours = tours; self.total = total; self.velo = velo }
    init(tours: ReversedCollection<[Tour]>, total: Int) { self.tours = Array(tours); self.total = total; inverse = true }
}
