import ActivityKit
import Foundation

/// Live Activity. Si l'extension manque ou si la signature la refuse, rien ne se passe et les notifications prennent le relais.
enum Direct {
    private static var activite: Activity<ActiviteSeance>?
    static var active = true
    /// Dernière erreur, pour le diagnostic.
    private(set) static var erreur: String?

    static var disponible: Bool { !Signature.lite && Signature.extensionPresente && ActivityAuthorizationInfo().areActivitiesEnabled }

    static func montrer(titre: String, icone: String, _ e: ActiviteSeance.ContentState) {
        guard active, disponible else { return }
        let c = ActivityContent(state: e, staleDate: e.fin?.addingTimeInterval(60))
        if let a = activite, a.attributes.titre == titre, a.activityState == .active || a.activityState == .stale {
            let id = a.id
            Task { await maj(id, c) }
            return
        }
        arreter()
        do { activite = try Activity.request(attributes: ActiviteSeance(titre: titre, icone: icone), content: c); erreur = nil } catch { erreur = error.localizedDescription }
    }
    @concurrent private nonisolated static func maj(_ id: String, _ c: ActivityContent<ActiviteSeance.ContentState>) async {
        for a in Activity<ActiviteSeance>.activities where a.id == id { await a.update(c) }
    }

    /// Termine toutes les activités, y compris celles laissées par une fermeture forcée.
    static func arreter() {
        activite = nil
        let ids = Activity<ActiviteSeance>.activities.map(\.id)
        guard !ids.isEmpty else { return }
        Task { await finir(ids) }
    }
    @concurrent private nonisolated static func finir(_ ids: [String]) async {
        for a in Activity<ActiviteSeance>.activities where ids.contains(a.id) { await a.end(nil, dismissalPolicy: .immediate) }
    }
}
