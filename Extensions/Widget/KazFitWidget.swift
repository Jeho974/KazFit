import ActivityKit
import SwiftUI
import WidgetKit

@main
struct KazFitWidgets: WidgetBundle {
    var body: some Widget {
        WidgetAccueil()
        WidgetActivite()
    }
}

nonisolated struct Entree: TimelineEntry {
    let date: Date
    let apercu: ApercuWidget?
}

nonisolated struct Fournisseur: TimelineProvider {
    func placeholder(in context: Context) -> Entree { Entree(date: .now, apercu: nil) }
    func getSnapshot(in context: Context, completion: @escaping (Entree) -> Void) {
        completion(Entree(date: .now, apercu: Partage.lire()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entree>) -> Void) {
        let demain = Calendar.current.startOfDay(for: .now).addingTimeInterval(86_400)
        completion(Timeline(entries: [Entree(date: .now, apercu: Partage.lire())], policy: .after(demain)))
    }
}

struct WidgetAccueil: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "accueil", provider: Fournisseur()) { VueAccueil(entree: $0) }
            .configurationDisplayName("Séance du jour")
            .description("La prochaine séance et la semaine en cours.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

struct VueAccueil: View {
    let entree: Entree
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let a = entree.apercu {
                Text(a.titre).font(.titreBloc).foregroundStyle(Teinte.encre).lineLimit(2)
                Text(a.detail).font(.caption).foregroundStyle(Teinte.encreDouce).lineLimit(2)
                Spacer(minLength: 0)
                Text("\(a.seancesSemaine)/\(a.objectifSemaine) cette semaine")
                    .font(.system(.footnote, weight: .bold)).foregroundStyle(Teinte.lagon)
            } else {
                Image(systemName: "figure.strengthtraining.traditional").font(.title2).foregroundStyle(Teinte.flamboyant)
                Spacer(minLength: 0)
                Text("KazFit").font(.titreBloc).foregroundStyle(Teinte.encre)
                Text("Touchez pour ouvrir votre séance").font(.caption).foregroundStyle(Teinte.encreDouce)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(Teinte.fond, for: .widget)
        .widgetURL(URL(string: "kazfit://seance"))
    }
}

struct WidgetActivite: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ActiviteSeance.self) { c in
            HStack(spacing: 16) {
                Image(systemName: c.attributes.icone).font(.title).foregroundStyle(teinte(c.state))
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.state.phase).font(.titreBloc)
                    Text(c.state.detail).font(.subheadline).foregroundStyle(Teinte.encreDouce).lineLimit(2)
                }
                Spacer()
                Compteur(etat: c.state).font(.chiffre(40)).foregroundStyle(teinte(c.state))
                    .frame(maxWidth: 130, alignment: .trailing)
            }
            .padding()
            .foregroundStyle(Teinte.encre)
            .activityBackgroundTint(Teinte.fond)
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(c.state.phase, systemImage: c.attributes.icone).font(.headline).foregroundStyle(ile(c.state))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Compteur(etat: c.state).font(.chiffre(32)).foregroundStyle(ile(c.state)).frame(maxWidth: 110, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(c.state.detail).font(.subheadline).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                Image(systemName: c.attributes.icone).foregroundStyle(ile(c.state))
            } compactTrailing: {
                Compteur(etat: c.state).font(.system(.body, weight: .bold).monospacedDigit()).foregroundStyle(ile(c.state)).frame(maxWidth: 56)
            } minimal: {
                Image(systemName: c.attributes.icone).foregroundStyle(ile(c.state))
            }
            .widgetURL(URL(string: "kazfit://seance"))
        }
    }
    private func teinte(_ e: ActiviteSeance.ContentState) -> Color { e.calme ? Teinte.lagon : Teinte.flamboyant }
    /// La Dynamic Island est toujours sur fond noir : teintes claires fixes.
    private func ile(_ e: ActiviteSeance.ContentState) -> Color { Color(uiColor: UIColor(hex: e.calme ? 0x4FD0C4 : 0xFF6B4A)) }
}

struct Compteur: View {
    let etat: ActiviteSeance.ContentState
    var body: some View {
        Group {
            if let v = etat.valeur {
                Text(v)
            } else if let fin = etat.fin {
                Text(timerInterval: min(Date.now, fin)...fin, countsDown: true)
            } else if let debut = etat.debut {
                Text(debut, style: .timer)
            }
        }
        .multilineTextAlignment(.trailing)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}
