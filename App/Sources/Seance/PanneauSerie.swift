import KazFitCore
import SwiftUI

/// Bas de l'écran : repos en cours, réglage de la série et validation.
struct PanneauSerie: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    @Binding var feuille: SeanceView.Feuille?
    @State private var saisie: Champ?
    @State private var texte = ""
    @State private var effort = false

    enum Champ: Identifiable { case charge, reps, duree, distance; var id: Self { self }
        var titre: String { switch self { case .charge: "Charge, en kg"; case .reps: "Répétitions"; case .duree: "Durée, en secondes"; case .distance: "Distance, en mètres" } }
    }

    var body: some View {
        VStack(spacing: 10) {
            if let r = pilote.repos { BandeRepos(repos: r) }
            if let s = pilote.serie, let e = pilote.exercice, let x = magasin.catalogue.parID[e.exerciceID] {
                reglages(s, x)
                HStack(spacing: 10) {
                    if magasin.reglages.methodeEffort != .aucune {
                        Button { effort.toggle() } label: {
                            Text(s.rpe.map { magasin.reglages.methodeEffort == .rir ? "RIR\n\(Texte.nombre(10 - $0))" : "RPE\n\(Texte.nombre($0))" } ?? (magasin.reglages.methodeEffort == .rir ? "RIR" : "RPE"))
                                .font(.system(.footnote, weight: .bold)).multilineTextAlignment(.center).foregroundStyle(Teinte.encre)
                                .frame(width: 58, height: 56).background(Teinte.creux, in: .rect(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Effort ressenti")
                        .popover(isPresented: $effort) { choixEffort(s).presentationCompactAdaptation(.popover) }
                    }
                    Button(titre(s, e)) { if tout { feuille = .fin } else { pilote.valider() } }
                        .buttonStyle(.principal)
                        .sensoryFeedback(.success, trigger: e.series.filter(\.faite).count)
                        .accessibilityIdentifier("validerSerie")
                }
            }
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 8)
        .background(Teinte.surface)
        .overlay(alignment: .top) { Rectangle().fill(Teinte.trait).frame(height: 1) }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .alert(saisie?.titre ?? "", isPresented: Binding { saisie != nil } set: { if !$0 { saisie = nil } }, presenting: saisie) { c in
            TextField("", text: $texte).keyboardType(c == .charge ? .decimalPad : .numberPad)
            Button("OK") { appliquer(c) }
            Button("Annuler", role: .cancel) {}
        }
    }

    /// Plus aucune série à faire : le bouton propose de terminer.
    private var tout: Bool { pilote.seance.map { Deroulement.courante($0) == nil } ?? false }

    private func titre(_ s: Serie, _ e: ExerciceSeance) -> String {
        if tout { return "Terminer la séance" }
        if s.faite { return "Série suivante" }
        return s.type == .echauffement ? "Valider l’échauffement" : "Valider la série"
    }

    @ViewBuilder private func reglages(_ s: Serie, _ x: Exercice) -> some View {
        let c = magasin.chargeur(x, lieu: magasin.lieu(pilote.seance?.lieuID))
        HStack(spacing: 10) {
            switch x.mesure {
            case .charge, .assistance:
                Reglette(titre: x.mesure == .assistance ? "Aide, kg" : (c.parHaltere ? "kg par haltère" : "kg"), valeur: s.charge.map { Texte.nombre($0) } ?? "–", toucher: { ouvrir(.charge, s.charge.map { Texte.nombre($0) }) }) {
                    pilote.modifierSerie { $0.charge = $0.charge.map(c.precedente) ?? c.valeurs.first }
                } plus: {
                    pilote.modifierSerie { $0.charge = $0.charge.map(c.suivante) ?? c.valeurs.first { $0 > 0 } }
                }
                reps(s)
            case .reps:
                Reglette(titre: "lest, kg", valeur: Texte.nombre(s.charge ?? 0), toucher: { ouvrir(.charge, s.charge.map { Texte.nombre($0) }) }) {
                    pilote.modifierSerie { let v = ($0.charge ?? 0) - 1; $0.charge = v > 0 ? v : nil }
                } plus: { pilote.modifierSerie { $0.charge = ($0.charge ?? 0) + 1 } }
                reps(s)
            case .duree:
                if let d = pilote.chronoSerie { ChronoSerie(debut: d, cible: s.duree) } else {
                    Reglette(titre: "secondes", valeur: "\(s.duree ?? 30)", toucher: { ouvrir(.duree, s.duree.map(String.init)) }) {
                        pilote.modifierSerie { $0.duree = max(5, ($0.duree ?? 30) - 5) }
                    } plus: { pilote.modifierSerie { $0.duree = ($0.duree ?? 30) + 5 } }
                }
                Button { pilote.chronometrer() } label: {
                    Image(systemName: pilote.chronoSerie == nil ? "stopwatch" : "xmark").font(.title3.weight(.bold)).foregroundStyle(Teinte.encre)
                        .frame(width: 58, height: 54).background(Teinte.creux, in: .rect(cornerRadius: 14))
                }
                .buttonStyle(.plain).disabled(s.faite)
                .accessibilityLabel(pilote.chronoSerie == nil ? "Lancer le chronomètre" : "Annuler le chronomètre")
            case .distance:
                Reglette(titre: "kg", valeur: Texte.nombre(s.charge ?? 0), toucher: { ouvrir(.charge, s.charge.map { Texte.nombre($0) }) }) {
                    pilote.modifierSerie { $0.charge = c.precedente($0.charge ?? 0) }
                } plus: { pilote.modifierSerie { $0.charge = c.suivante($0.charge ?? 0) } }
                Reglette(titre: "mètres", valeur: Texte.nombre(s.distance ?? 0, 0), toucher: { ouvrir(.distance, s.distance.map { Texte.nombre($0, 0) }) }) {
                    pilote.modifierSerie { $0.distance = max(5, ($0.distance ?? 20) - 5) }
                } plus: { pilote.modifierSerie { $0.distance = ($0.distance ?? 20) + 5 } }
            }
        }
        if case .disques = c.mode, let v = s.charge {
            Button { feuille = .disques } label: { LigneDisques(charge: v, chargeur: c) }.buttonStyle(.plain).accessibilityHint("Ouvre le calculateur de disques")
        } else if x.mesure == .charge, let v = s.charge, !c.valeurs.contains(v) {
            Text("Charge absente de votre inventaire. La plus proche : \(Texte.kg(c.plusProche(v))).").font(.footnote).foregroundStyle(Teinte.encreDouce)
        }
    }

    private func reps(_ s: Serie) -> some View {
        Reglette(titre: "répétitions", valeur: "\(s.reps ?? 0)", toucher: { ouvrir(.reps, s.reps.map(String.init)) }) {
            pilote.modifierSerie { $0.reps = max(0, ($0.reps ?? 1) - 1) }
        } plus: { pilote.modifierSerie { $0.reps = min(999, ($0.reps ?? 0) + 1) } }
    }

    private func ouvrir(_ c: Champ, _ v: String?) { texte = v ?? ""; saisie = c }
    private func appliquer(_ c: Champ) {
        guard let v = Double(texte.replacingOccurrences(of: ",", with: ".")), v >= 0, v <= 5000 else { return }
        pilote.modifierSerie { s in
            switch c {
            case .charge: s.charge = min(v, 1000)
            case .reps: s.reps = min(999, Int(v))
            case .duree: s.duree = max(1, Int(v))
            case .distance: s.distance = v
            }
        }
    }

    private func choixEffort(_ s: Serie) -> some View {
        let rir = magasin.reglages.methodeEffort == .rir
        return VStack(alignment: .leading, spacing: 10) {
            Text(rir ? "Répétitions qu’il vous restait" : "Effort, de 6 facile à 10 maximal").font(.subheadline.weight(.semibold))
            Flux {
                ForEach(rir ? [10, 9, 8, 7, 6] : [6, 7, 7.5, 8, 8.5, 9, 9.5, 10], id: \.self) { r in
                    Pastille(Texte.nombre(rir ? 10 - r : r), choisie: s.rpe == r) { pilote.modifierSerie { $0.rpe = $0.rpe == r ? nil : r }; effort = false }
                }
            }
        }
        .padding(16).frame(width: 300)
    }
}

/// Réglage compact − valeur +. Toucher la valeur ouvre le clavier.
struct Reglette: View {
    var titre: String
    var valeur: String
    var toucher: () -> Void
    var moins: () -> Void
    var plus: () -> Void
    init(titre: String, valeur: String, toucher: @escaping () -> Void, moins: @escaping () -> Void, plus: @escaping () -> Void) {
        self.titre = titre; self.valeur = valeur; self.toucher = toucher; self.moins = moins; self.plus = plus
    }
    var body: some View {
        HStack(spacing: 0) {
            bouton("minus", moins, "Diminuer")
            Button(action: toucher) {
                VStack(spacing: -2) {
                    Text(valeur).font(.chiffre(32)).foregroundStyle(Teinte.encre).lineLimit(1).minimumScaleFactor(0.45)
                    Text(titre).font(.caption).foregroundStyle(Teinte.encreDouce).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, minHeight: 58).contentShape(.rect)
            }
            .buttonStyle(.plain)
            bouton("plus", plus, "Augmenter")
        }
        .background(Teinte.creux, in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(titre).accessibilityValue(valeur)
        .accessibilityAdjustableAction { $0 == .increment ? plus() : moins() }
        .accessibilityAction { toucher() }
    }
    private func bouton(_ i: String, _ a: @escaping () -> Void, _ nom: String) -> some View {
        Button(action: a) { Image(systemName: i).font(.system(size: 19, weight: .heavy)).foregroundStyle(Teinte.encre).frame(width: 50, height: 58).contentShape(.rect) }
            .buttonStyle(.plain).buttonRepeatBehavior(.enabled).accessibilityLabel(nom)
    }
}

private struct BandeRepos: View {
    @Environment(Pilote.self) private var pilote
    let repos: Repos
    var body: some View {
        TimelineView(.periodic(from: repos.debut, by: 0.5)) { c in
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: -2) {
                    Text(Texte.duree(repos.reste(c.date).rounded(.up))).font(.chiffre(44)).foregroundStyle(Teinte.surLagon).contentTransition(.numericText(countsDown: true))
                    Text("Repos").font(.footnote.weight(.semibold)).foregroundStyle(Teinte.surLagon)
                }
                .accessibilityElement(children: .combine)
                Spacer()
                bouton("−15") { pilote.ajusterRepos(-15) }.accessibilityLabel("Retirer 15 secondes")
                bouton("+15") { pilote.ajusterRepos(15) }.accessibilityLabel("Ajouter 15 secondes").accessibilityIdentifier("ajouter15")
                bouton("Passer") { pilote.arreterRepos() }.accessibilityIdentifier("passerRepos")
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Teinte.lagon
                        Teinte.surLagon.opacity(0.16).frame(width: g.size.width * repos.avancement(c.date))
                    }
                }
                .clipShape(.rect(cornerRadius: 16))
            }
        }
    }
    private func bouton(_ t: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.system(.subheadline, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(Teinte.surLagon)
                .padding(.horizontal, 12).frame(minWidth: 50, minHeight: 46).overlay { RoundedRectangle(cornerRadius: 12).stroke(Teinte.surLagon.opacity(0.6), lineWidth: 1.5) }.contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

private struct ChronoSerie: View {
    let debut: Date
    let cible: Int?
    var body: some View {
        TimelineView(.periodic(from: debut, by: 1)) { c in
            let t = max(0, c.date.timeIntervalSince(debut))
            HStack(alignment: .firstTextBaseline) {
                Text(Texte.duree(t)).font(.chiffre(38))
                if let cible { Text(t >= Double(cible) ? "objectif atteint" : "sur \(Texte.duree(Double(cible)))").font(.footnote).foregroundStyle(Teinte.encreDouce) }
            }
            .frame(maxWidth: .infinity, minHeight: 58).background(Teinte.creux, in: .rect(cornerRadius: 16))
            .onChange(of: Int(t)) { _, v in if v == cible { Sons.commun.bip(.fin) } }
        }
    }
}

// MARK: Disques

extension Color {
    /// Couleurs usuelles des disques. Le poids est toujours écrit à côté.
    static func disque(_ p: Double) -> Color {
        switch p {
        case 25...: Color(uiColor: UIColor(hex: 0xC4281B))
        case 20..<25: Color(uiColor: UIColor(hex: 0x1F5FA8))
        case 15..<20: Color(uiColor: UIColor(hex: 0xD9A400))
        case 10..<15: Color(uiColor: UIColor(hex: 0x2F7D3B))
        default: Color(uiColor: UIColor(hex: 0x6F7A77))
        }
    }
}

struct LigneDisques: View {
    let charge: Double
    let chargeur: Chargeur
    var body: some View {
        HStack(spacing: 6) {
            if let l = chargeur.disques(pour: charge) {
                if case .disques(let vide, _) = chargeur.mode {
                    Text(l.isEmpty ? "À vide, \(Texte.kg(vide))" : "De chaque côté :").font(.footnote).foregroundStyle(Teinte.encreDouce)
                }
                ForEach(Array(l.prefix(7).enumerated()), id: \.offset) { _, p in
                    HStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 2).fill(Color.disque(p)).frame(width: 6, height: p >= 10 ? 22 : 14)
                        Text(Texte.nombre(p)).font(.footnote.weight(.bold).monospacedDigit()).foregroundStyle(Teinte.encre)
                    }
                }
                if l.count > 7 { Text("+\(l.count - 7)").font(.footnote) }
            } else { Text("Impossible avec vos disques. Le plus proche : \(Texte.kg(chargeur.plusProche(charge))).").font(.footnote).foregroundStyle(Teinte.encreDouce) }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(Teinte.encreDouce)
        }
        .frame(minHeight: 30).contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(chargeur.disques(pour: charge).map { $0.isEmpty ? "Barre à vide" : "De chaque côté : " + $0.map { Texte.nombre($0) }.joined(separator: ", ") + " kilos" } ?? "Charge impossible avec vos disques")
    }
}

struct CalculateurDisques: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    @Environment(\.dismiss) private var fermer
    var body: some View {
        NavigationStack {
            Group {
                if let e = pilote.exercice, let s = pilote.serie, let x = magasin.catalogue.parID[e.exerciceID] {
                    let c = magasin.chargeur(x, lieu: magasin.lieu(pilote.seance?.lieuID)), v = s.charge ?? c.valeurs.first ?? 0
                    VStack(spacing: 24) {
                        BarreChargee(disques: c.disques(pour: v) ?? [])
                        Compteur(titre: "kg au total", valeur: Texte.nombre(v)) { pilote.modifierSerie { $0.charge = c.precedente(v) } } plus: { pilote.modifierSerie { $0.charge = c.suivante(v) } }
                        LigneDisques(charge: v, chargeur: c)
                        if let l = c.disques(pour: v) {
                            Flux { ForEach(Array(Dictionary(grouping: l, by: { $0 }).sorted { $0.key > $1.key }), id: \.key) { p, n in Text("\(n.count) × \(Texte.kg(p))").font(.headline).padding(.horizontal, 12).frame(minHeight: 40).background(Teinte.creux, in: .capsule) } }
                        }
                        Text("Seules les charges possibles avec les disques de ce lieu sont proposées.").font(.footnote).foregroundStyle(Teinte.encreDouce).multilineTextAlignment(.center)
                        Spacer()
                    }
                    .padding(20)
                }
            }
            .background(Teinte.fond)
            .navigationTitle("Disques").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { fermer() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct BarreChargee: View {
    let disques: [Double]
    var body: some View {
        HStack(spacing: 3) {
            Rectangle().fill(Teinte.encreDouce).frame(width: 26, height: 8)
            ForEach(Array(disques.reversed().enumerated()), id: \.offset) { _, p in plaque(p) }
            Rectangle().fill(Teinte.encre).frame(height: 8)
            ForEach(Array(disques.enumerated()), id: \.offset) { _, p in plaque(p) }
            Rectangle().fill(Teinte.encreDouce).frame(width: 26, height: 8)
        }
        .frame(height: 120)
        .accessibilityHidden(true)
    }
    private func plaque(_ p: Double) -> some View {
        RoundedRectangle(cornerRadius: 4).fill(Color.disque(p)).frame(width: p >= 10 ? 15 : 9, height: 36 + min(25, p) * 3.2)
    }
}
