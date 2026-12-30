import KazFitCore
import SwiftUI

/// Minuteur plein écran, lisible à trois mètres. La couleur double toujours un mot écrit en grand.
struct MinuteurView: View {
    @Environment(\.colorScheme) private var apparence
    @Environment(Magasin.self) private var magasin
    @Environment(Meneur.self) private var meneur
    @Environment(\.dismiss) private var fermer
    @State private var fin = false
    @State private var abandon = false
    @State private var bilan: Seance?
    @State private var fiche: String?

    var body: some View {
        NavigationStack {
            Group {
                if let bilan { BilanView(seance: bilan) { fermer() }.background(Teinte.fond) } else if meneur.etat != nil { contenu } else { Color.clear.onAppear { fermer() } }
            }
        }
        .ecranAllume(magasin.reglages.ecranAllume)
        .interactiveDismissDisabled()
    }

    private var calme: Bool { meneur.segment?.genre.calme ?? (meneur.planFini || meneur.enPause) }
    private var fond: Color { meneur.enPause ? Teinte.fond : (calme ? Teinte.lagon : Teinte.flamboyant) }
    private var texte: Color { meneur.enPause ? Teinte.encre : (calme ? Teinte.surLagon : Teinte.surFlamboyant) }

    private var encreBarre: Color { meneur.enPause ? Teinte.flamboyant : .primary }

    private var contenu: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { c in
            VStack(spacing: 8) {
                avancement(c.date)
                Spacer(minLength: 4)
                Text(meneur.planFini ? "Terminé" : (meneur.enPause ? "Pause" : (meneur.segment?.libelle ?? meneur.seance?.titre ?? "")))
                    .font(.system(size: 46, weight: .heavy)).fontWidth(.condensed).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.5)
                Text(chiffre(c.date)).font(.chiffre(190)).lineLimit(1).minimumScaleFactor(0.3)
                    .accessibilityLabel(meneur.segment?.duree == nil ? "Temps écoulé" : "Temps restant").accessibilityValue(chiffre(c.date))
                if let s = meneur.segment, !s.consigne.isEmpty { Text(s.consigne).font(.title3.weight(.semibold)).multilineTextAlignment(.center) }
                if let s = meneur.suivant { Text("Ensuite : \(s.libelle)\(s.consigne.isEmpty || s.genre != .preparation ? "" : ", \(s.consigne)")").font(.headline).multilineTextAlignment(.center) }
                Spacer(minLength: 4)
                bas
            }
            .foregroundStyle(texte)
            .padding(.horizontal, 20).padding(.bottom, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .background(fond.ignoresSafeArea())
        .navigationTitle(meneur.seance?.titre ?? "").navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        // Sur fond coloré, la barre change d'apparence : ses textes se résolvent dans la sienne, pas dans celle de l'écran.
        .toolbarColorScheme(meneur.enPause ? nil : (apparence == .dark ? .light : .dark), for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) { Text(meneur.seance?.titre ?? "").font(.headline).foregroundStyle(.primary).lineLimit(1) }
            ToolbarItem(placement: .topBarLeading) { Button("Réduire", systemImage: "chevron.down") { fermer() }.tint(encreBarre) }
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Actions", systemImage: "ellipsis") {
                    if let id = exercice { Button("Voir l’exercice", systemImage: "info.circle") { fiche = id } }
                    if !meneur.enPause { Button("Terminer", systemImage: "flag.checkered") { meneur.pauser(); fin = true } }
                    Button("Abandonner", systemImage: "trash", role: .destructive) { abandon = true }
                }
                .tint(encreBarre)
            }
        }
        .sheet(isPresented: $fin) { FinEffort { bilan = $0 } }
        .sheet(item: Binding { fiche.map { Identifiant(id: $0) } } set: { fiche = $0?.id }) { i in
            NavigationStack { FicheExerciceView(id: i.id).navigationDestination(for: String.self) { FicheExerciceView(id: $0) } }
        }
        .confirmationDialog("Abandonner la séance ?", isPresented: $abandon, titleVisibility: .visible) { Button("Abandonner et effacer", role: .destructive) { meneur.abandonner(); fermer() } }
    }
    private struct Identifiant: Identifiable { var id: String }

    /// Exercice montré par une routine de mobilité.
    private var exercice: String? {
        guard let s = meneur.segment, magasin.active?.genre == .mobilite else { return nil }
        let nom = s.genre == .preparation ? s.consigne : s.libelle
        return magasin.catalogue.exercices.first { $0.nom == nom }?.id
    }

    private func chiffre(_ t: Date) -> String {
        guard let e = meneur.etat else { return "" }
        if let p = e.plan, let r = e.avancement.reste(p, temps: meneur.temps(t)) {
            let s = r.rounded(.up)
            // Un For Time compte le temps passé, pas le temps restant.
            if p.genre == .forTime, e.avancement.segment(p)?.genre == .effort { return Texte.duree(e.avancement.ecoule(temps: meneur.temps(t))) }
            return s < 60 ? "\(Int(s))" : Texte.duree(s)
        }
        return Texte.duree(meneur.temps(t))
    }

    @ViewBuilder private func avancement(_ t: Date) -> some View {
        if let e = meneur.etat {
            VStack(spacing: 6) {
                if let p = e.plan, let f = Optional(p.duree), f > 0 {
                    let fait = min(1, (p.segments.prefix(e.avancement.index).reduce(0) { $0 + ($1.duree ?? 0) } + min(e.avancement.ecoule(temps: meneur.temps(t)), meneur.segment?.duree ?? 0)) / f)
                    GeometryReader { g in
                        Capsule().fill(texte.opacity(0.25)).overlay(alignment: .leading) { Capsule().fill(texte).frame(width: max(8, g.size.width * fait)) }
                    }
                    .frame(height: 8).accessibilityHidden(true)
                    HStack {
                        let n = p.segments.compactMap(\.tour).max() ?? 0
                        if n > 1, let k = meneur.segment?.tour { Text("Tour \(k) sur \(n)") }
                        Spacer()
                        Text("Reste \(Texte.duree(f * (1 - fait)))").monospacedDigit()
                    }
                    .font(.headline)
                }
                HStack(spacing: 16) {
                    if let f = meneur.capteurs.fc { Label("\(f) bpm, zone \(magasin.reglages.zonesFC.zone(f))", systemImage: "heart.fill") }
                    if let m = meneur.capteurs.machineActive {
                        if let v = m.vitesse { Text("\(Texte.nombre(v, 1)) km/h") }
                        if let w = m.watts { Text("\(Int(w)) W") }
                        if let d = m.distance { Text("\(Texte.km(d)) km") }
                    }
                }
                .font(.headline.monospacedDigit())
            }
        }
    }

    @ViewBuilder private var bas: some View {
        let genre = meneur.etat?.plan?.genre
        VStack(spacing: 12) {
            if genre == .amrap || genre == .forTime {
                HStack(spacing: 14) {
                    rond("minus", "Retirer un tour") { meneur.corrigerTour(-1) }
                    VStack(spacing: -2) { Text("\(meneur.etat?.rounds ?? 0)").font(.chiffre(44)); Text("tours").font(.footnote.weight(.semibold)) }.frame(minWidth: 80).accessibilityElement(children: .combine)
                    rond("plus", "Ajouter un tour") { meneur.tour() }
                }
            }
            if meneur.enPause {
                HStack(spacing: 10) {
                    Button("Terminer", systemImage: "flag.checkered") { fin = true }.buttonStyle(meneur.planFini ? StylePrincipal() : StylePrincipal(teinte: Teinte.creux, texte: Teinte.encre)).accessibilityIdentifier("terminerEffort")
                    if !meneur.planFini { Button("Reprendre", systemImage: "play.fill") { meneur.relancer() }.buttonStyle(.principal) }
                }
                .lineLimit(1).minimumScaleFactor(0.6)
            } else {
                HStack(spacing: 14) {
                    if meneur.etat?.plan != nil { rond("backward.end.fill", "Étape précédente") { meneur.revenir() } }
                    Button { meneur.pauser() } label: {
                        Label("Pause", systemImage: "pause.fill").font(.title2.weight(.bold)).foregroundStyle(fond).frame(maxWidth: .infinity, minHeight: 72).background(texte, in: .rect(cornerRadius: 20))
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("pause")
                    if meneur.etat?.plan != nil { rond("forward.end.fill", "Étape suivante") { meneur.passer() } }
                }
            }
        }
    }
    private func rond(_ i: String, _ nom: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Image(systemName: i).font(.title2.weight(.bold)).frame(width: 72, height: 72).background(texte.opacity(0.18), in: .rect(cornerRadius: 20)).contentShape(.rect) }
            .buttonStyle(.plain).accessibilityLabel(nom)
    }
}
