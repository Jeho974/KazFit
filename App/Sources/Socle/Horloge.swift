import Foundation
import KazFitCore

/// Détecte un changement manuel de l'heure de l'iPhone, pour décaler les chronomètres en cours.
enum Horloge {
    /// Secondes depuis le démarrage, veille comprise. Ne dépend pas de l'heure affichée.
    static var monotone: Double {
        var t = timespec()
        clock_gettime(CLOCK_MONOTONIC, &t)
        return Double(t.tv_sec) + Double(t.tv_nsec) / 1e9
    }
    static var ancre: Ancre { Ancre(date: .now, monotone: monotone) }
}

extension Ancre {
    /// Décalage constaté depuis la prise du repère. Le repère est ensuite actualisé.
    mutating func derive() -> Double {
        let d = derive(date: .now, monotone: Horloge.monotone)
        self = Horloge.ancre
        return d
    }
}
