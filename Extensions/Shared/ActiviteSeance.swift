import ActivityKit
import Foundation

/// Live Activity unique pour le repos, le HIIT et la course.
/// Toutes les données passent par ActivityKit, jamais par l'App Group.
nonisolated struct ActiviteSeance: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        /// Ligne principale : « Repos », « Effort », « Course ».
        var phase: String
        /// Exercice suivant, allure, tour…
        var detail: String
        /// Compte à rebours jusqu'à cette date.
        var fin: Date?
        /// Chronomètre depuis cette date (utilisé si `fin` est nul).
        var debut: Date?
        /// Valeur figée (pause, distance).
        var valeur: String?
        /// Repos ou récupération : teinte lagon plutôt que flamboyant.
        var calme: Bool
    }
    var titre: String
    var icone: String
}
