import ActivityKit
import SwiftUI
import UserNotifications

/// Montre ce que la signature de l'app autorise réellement. Sert à vérifier FlareStore.
struct DiagnosticView: View {
    @State private var message: String?
    @State private var active = false

    private var infos: [String: Any] { Bundle.main.infoDictionary ?? [:] }

    var body: some View {
        List {
            Section("Application") {
                LabeledContent("Version", value: "\(infos["CFBundleShortVersionString"] as? String ?? "?") (\(infos["CFBundleVersion"] as? String ?? "?"))")
                LabeledContent("Édition", value: Signature.lite ? "Lite" : "Complète")
                LabeledContent("Identifiant", value: Bundle.main.bundleIdentifier ?? "inconnu")
            }
            Section {
                ligne("Données de l’app", Signature.ecritureLocale)
                ligne("Widget : partage de données", Signature.appGroup)
                ligne("Extension présente", Signature.extensionPresente)
                ligne("Live Activity autorisée", ActivityAuthorizationInfo().areActivitiesEnabled)
            } header: { Text("Signature") } footer: {
                Text("Seule la première ligne est indispensable. Les autres fonctions sont facultatives : sans elles, l’app marche normalement.")
            }
            Section("Essais") {
                Button("Tester une notification", systemImage: "bell") { Task { await testerNotification() } }
                Button("Tester la Live Activity", systemImage: "timer") { Task { await testerActivite() } }
                    .disabled(Signature.lite)
                if let message { Text(message).foregroundStyle(Teinte.encreDouce) }
            }
        }
        .navigationTitle("Diagnostic")
    }

    private func ligne(_ titre: String, _ ok: Bool) -> some View {
        LabeledContent(titre) {
            Label(ok ? "Oui" : "Non", systemImage: ok ? "checkmark.circle.fill" : "minus.circle")
                .foregroundStyle(ok ? Teinte.lagon : Teinte.encreDouce)
        }
    }

    private func testerNotification() async {
        let centre = UNUserNotificationCenter.current()
        guard (try? await centre.requestAuthorization(options: [.alert, .sound])) == true else {
            message = "Notifications refusées. Vous pouvez les autoriser dans Réglages."
            return
        }
        let c = UNMutableNotificationContent()
        c.title = "KazFit"
        c.body = "Les notifications fonctionnent."
        c.sound = .default
        do {
            try await centre.add(UNNotificationRequest(identifier: "essai", content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)))
            message = "Verrouillez l’iPhone : la notification arrive dans 5 secondes."
        } catch { message = "Échec : \(error.localizedDescription)" }
    }

    private func testerActivite() async {
        if active {
            await Self.arreter()
            active = false
            message = "Live Activity arrêtée."
            return
        }
        do {
            let fin = Date.now.addingTimeInterval(90)
            _ = try Activity.request(
                attributes: ActiviteSeance(titre: "Essai", icone: "timer"),
                content: .init(state: .init(phase: "Repos", detail: "Essai de la Live Activity", fin: fin, calme: true), staleDate: fin))
            active = true
            message = "Compte à rebours de 90 secondes lancé. Verrouillez l’iPhone pour le voir. Touchez à nouveau pour l’arrêter."
        } catch { message = "Live Activity indisponible avec cette signature." }
    }

    @concurrent private nonisolated static func arreter() async {
        for a in Activity<ActiviteSeance>.activities { await a.end(nil, dismissalPolicy: .immediate) }
    }
}
