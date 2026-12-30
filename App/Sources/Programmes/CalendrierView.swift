import KazFitCore
import SwiftUI

/// Mois complet, séances faites et prévues, déplacement d'une séance.
struct CalendrierView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Pilote.self) private var pilote
    @Environment(Meneur.self) private var meneur
    @Environment(Routeur.self) private var routeur
    @State private var mois = Date.now
    @State private var jour = Calendar.current.startOfDay(for: .now)
    @State private var deplacer: SeancePrevue?

    private var c: Calendar { magasin.calendrier }
    private var fr: Locale { Locale(identifier: "fr_FR") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Button("Mois précédent", systemImage: "chevron.left") { changer(-1) }.labelStyle(.iconOnly).frame(width: 48, height: 48)
                    Spacer()
                    Text(mois.formatted(.dateTime.month(.wide).year().locale(fr))).font(.titreBloc)
                    Spacer()
                    Button("Mois suivant", systemImage: "chevron.right") { changer(1) }.labelStyle(.iconOnly).frame(width: 48, height: 48)
                }
                grille
                detail
            }
            .padding(16)
        }
        .background(Teinte.fond)
        .navigationTitle("Calendrier").navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Aujourd’hui") { mois = .now; jour = c.startOfDay(for: .now) } }
        .sheet(item: $deplacer) { DeplacerView(seance: $0) }
    }
    private func changer(_ n: Int) { mois = c.date(byAdding: .month, value: n, to: mois) ?? mois }

    private var cases: [Date?] {
        guard let i = c.dateInterval(of: .month, for: mois), let n = c.range(of: .day, in: .month, for: mois)?.count else { return [] }
        let vide = (c.component(.weekday, from: i.start) - c.firstWeekday + 7) % 7
        return Array(repeating: nil, count: vide) + (0..<n).map { c.date(byAdding: .day, value: $0, to: i.start) }
    }
    private func faites(_ d: Date) -> [Seance] { magasin.seances.filter { c.isDate($0.debut, inSameDayAs: d) } }
    private func prevues(_ d: Date) -> [SeancePrevue] { magasin.planning.filter { $0.statut != .faite && c.isDate($0.date, inSameDayAs: d) } }

    private var grille: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
            ForEach(Array(["L", "M", "M", "J", "V", "S", "D"].enumerated()), id: \.offset) { Text($1).font(.footnote.weight(.bold)).foregroundStyle(Teinte.encreDouce).accessibilityHidden(true) }
            ForEach(Array(cases.enumerated()), id: \.offset) { _, d in
                if let d {
                    let f = faites(d).count, p = prevues(d).filter { $0.statut == .prevue }.count, choisi = c.isDate(d, inSameDayAs: jour)
                    Button { jour = c.startOfDay(for: d) } label: {
                        VStack(spacing: 2) {
                            Text("\(c.component(.day, from: d))").font(.system(size: 17, weight: c.isDateInToday(d) ? .heavy : .medium)).monospacedDigit()
                            if f > 0 { Image(systemName: "checkmark").font(.system(size: 12, weight: .heavy)) }
                            else if p > 0 { Circle().stroke(lineWidth: 2).frame(width: 8, height: 8).padding(2) }
                            else { Color.clear.frame(height: 12) }
                        }
                        .foregroundStyle(f > 0 ? Teinte.surFlamboyant : Teinte.encre)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(f > 0 ? Teinte.flamboyant : (c.isDateInToday(d) ? Teinte.creux : .clear), in: .rect(cornerRadius: 10))
                        .overlay { if choisi { RoundedRectangle(cornerRadius: 10).stroke(Teinte.encre, lineWidth: 2.5) } }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(d.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(fr)))
                    .accessibilityValue(f > 0 ? "\(f) séance faite" : (p > 0 ? "Séance prévue" : "Repos"))
                    .accessibilityAddTraits(choisi ? .isSelected : [])
                } else { Color.clear.frame(height: 50) }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private var detail: some View {
        let f = faites(jour), p = prevues(jour)
        return VStack(alignment: .leading, spacing: 12) {
            Text(jour.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(fr))).font(.titreBloc)
            ForEach(f) { s in NavigationLink { DetailSeance(id: s.id) } label: { LigneSeance(seance: s).bloc(14) }.buttonStyle(.plain) }
            ForEach(p) { s in
                VStack(alignment: .leading, spacing: 10) {
                    Text(s.titre).font(.headline)
                    Text(s.statut == .sautee ? "Passée" : "Prévue à \(s.date.formatted(.dateTime.hour().minute().locale(fr)))").font(.subheadline).foregroundStyle(Teinte.encreDouce)
                    if s.statut == .prevue {
                        if let j = magasin.jour(s.ref) { Button("Commencer") { Lanceur.lancer(j, ref: s.ref, magasin, pilote, meneur, routeur) }.buttonStyle(.secondaire) }
                        HStack { Button("Déplacer") { deplacer = s }; Button("Passer") { statut(s, .sautee) } }.buttonStyle(.secondaire)
                    } else { Button("Remettre au programme") { statut(s, .prevue) }.buttonStyle(.secondaire) }
                }
                .bloc(14)
            }
            if f.isEmpty, p.isEmpty { Text("Jour de repos. Il fait partie de l’entraînement.").foregroundStyle(Teinte.encreDouce) }
        }
    }
    private func statut(_ s: SeancePrevue, _ v: StatutPrevu) {
        var n = s
        n.statut = v
        magasin.enregistrer([n])
        Task { await Rappels.actualiser(magasin) }
    }
}

private struct DeplacerView: View {
    @Environment(Magasin.self) private var magasin
    @Environment(\.dismiss) private var fermer
    let seance: SeancePrevue
    @State private var date = Date.now
    @State private var suite = false
    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Nouvelle date", selection: $date).datePickerStyle(.graphical).listRowBackground(Teinte.surface)
                Toggle("Décaler aussi les séances suivantes", isOn: $suite).listRowBackground(Teinte.surface)
            }
            .fondKaz()
            .navigationTitle(seance.titre).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { fermer() } }
                ToolbarItem(placement: .confirmationAction) { Button("Déplacer", action: deplacer) }
            }
            .onAppear { date = seance.date }
        }
    }
    private func deplacer() {
        let c = magasin.calendrier
        let jours = c.dateComponents([.day], from: c.startOfDay(for: seance.date), to: c.startOfDay(for: date)).day ?? 0
        var l = [seance]
        l[0].date = date
        if suite {
            l += magasin.planning.filter { $0.statut == .prevue && $0.ref.programmeID == seance.ref.programmeID && $0.date > seance.date }
                .map { var n = $0; n.date = c.date(byAdding: .day, value: jours, to: $0.date) ?? $0.date; return n }
        }
        magasin.enregistrer(l)
        Task { await Rappels.actualiser(magasin) }
        fermer()
    }
}
