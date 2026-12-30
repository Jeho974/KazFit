import Foundation
import KazFitCore
import UserNotifications

/// Notifications locales. Tout échec est silencieux pour la séance : l'app reste utilisable sans autorisation.
enum Rappels {
    static var centre: UNUserNotificationCenter { .current() }

    static func autoriser() async -> Bool { (try? await centre.requestAuthorization(options: [.alert, .sound, .badge])) ?? false }
    static func autorisees() async -> Bool { await centre.notificationSettings().authorizationStatus == .authorized }

    static func retirer(prefixe: String) async {
        let ids = await centre.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefixe) }
        centre.removePendingNotificationRequests(withIdentifiers: ids)
    }

    static func poser(_ id: String, titre: String, texte: String, a date: Date, son: Bool = true, urgente: Bool = false) {
        let d = date.timeIntervalSinceNow
        guard d > 0.5 else { return }
        let c = UNMutableNotificationContent()
        c.title = titre
        c.body = texte
        if son { c.sound = .default }
        if urgente { c.interruptionLevel = .active }
        centre.add(UNNotificationRequest(identifier: id, content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: d, repeats: false)))
    }

    /// Reprogramme les rappels de séances et de sauvegarde à partir des réglages.
    static func actualiser(_ m: Magasin) async {
        await retirer(prefixe: "seance-")
        await retirer(prefixe: "sauvegarde")
        guard await autorisees() else { return }
        let r = m.reglages
        if r.rappels {
            // iOS garde au plus 64 notifications : les 20 prochaines séances suffisent.
            for s in m.planning.filter({ $0.statut == .prevue && $0.date > .now }).prefix(20) {
                poser("seance-\(s.id)", titre: "Séance à venir", texte: "\(s.titre), à \(s.date.formatted(date: .omitted, time: .shortened))", a: s.date.addingTimeInterval(-Double(r.rappelMinutes) * 60))
            }
        }
        if r.rappelSauvegarde {
            let c = UNMutableNotificationContent()
            c.title = "Sauvegarde de la semaine"
            c.body = "Exportez vos données KazFit vers Fichiers pour les garder en lieu sûr."
            c.sound = .default
            let t = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 19, weekday: r.jourSauvegarde), repeats: true)
            try? await centre.add(UNNotificationRequest(identifier: "sauvegarde", content: c, trigger: t))
        }
    }
}
