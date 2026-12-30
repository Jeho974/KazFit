import AppIntents
import KazFitCore
import Observation

/// Demande venue de Siri, d'un raccourci ou du widget. Traitée dès que l'app est prête.
@Observable final class Demandes {
    enum Action: Equatable { case seanceDuJour, reprendre, minuteur(GenreMinuteur), course }
    static let commun = Demandes()
    var action: Action?
}

nonisolated struct DemarrerSeance: AppIntent {
    static let title: LocalizedStringResource = "Démarrer la séance du jour"
    static let description = IntentDescription("Ouvre KazFit et lance la séance prévue, ou reprend celle en cours.")
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult { Demandes.commun.action = .seanceDuJour; return .result() }
}

nonisolated struct DemarrerCourse: AppIntent {
    static let title: LocalizedStringResource = "Démarrer une course"
    static let description = IntentDescription("Ouvre KazFit et commence une course avec GPS.")
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult { Demandes.commun.action = .course; return .result() }
}

nonisolated enum MinuteurRaccourci: String, AppEnum {
    case tabata, emom, amrap, intervalles, boxe
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Minuteur"
    static let caseDisplayRepresentations: [MinuteurRaccourci: DisplayRepresentation] = [
        .tabata: "Tabata", .emom: "EMOM", .amrap: "AMRAP", .intervalles: "Intervalles", .boxe: "Rounds de boxe",
    ]
}

nonisolated struct DemarrerMinuteur: AppIntent {
    static let title: LocalizedStringResource = "Démarrer un minuteur"
    static let description = IntentDescription("Ouvre KazFit et lance un minuteur d’intervalles.")
    static let openAppWhenRun = true
    @Parameter(title: "Minuteur", default: .tabata) var minuteur: MinuteurRaccourci
    init() {}
    @MainActor func perform() async throws -> some IntentResult {
        Demandes.commun.action = .minuteur(GenreMinuteur(rawValue: minuteur.rawValue) ?? .tabata)
        return .result()
    }
}

nonisolated struct RaccourcisKazFit: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: DemarrerSeance(), phrases: ["Démarrer ma séance avec \(.applicationName)", "Lancer ma séance \(.applicationName)"], shortTitle: "Séance du jour", systemImageName: "dumbbell.fill")
        AppShortcut(intent: DemarrerCourse(), phrases: ["Démarrer une course avec \(.applicationName)", "Courir avec \(.applicationName)"], shortTitle: "Course", systemImageName: "figure.run")
        AppShortcut(intent: DemarrerMinuteur(), phrases: ["Démarrer un minuteur avec \(.applicationName)", "Lancer un \(\.$minuteur) avec \(.applicationName)"], shortTitle: "Minuteur", systemImageName: "timer")
    }
}
