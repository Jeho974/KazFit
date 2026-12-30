import Foundation

/// Données montrées par le widget d'accueil. L'App Group est facultatif : tout peut être absent.
nonisolated struct ApercuWidget: Codable, Equatable, Sendable {
    var titre: String
    var detail: String
    var date: Date
    var seancesSemaine: Int
    var objectifSemaine: Int
}

nonisolated enum Partage {
    static let groupe = "group.fr.jeho974.kazfit"

    /// `nil` si la signature n'accorde pas l'App Group. Ne jamais forcer cette URL.
    static var dossier: URL? {
        #if LITE
        nil
        #else
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupe)
        #endif
    }

    static func lire() -> ApercuWidget? {
        guard let url = dossier?.appendingPathComponent("widget.json"), let d = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(ApercuWidget.self, from: d)
    }

    @discardableResult
    static func ecrire(_ apercu: ApercuWidget) -> Bool {
        guard let url = dossier?.appendingPathComponent("widget.json"), let d = try? JSONEncoder().encode(apercu) else { return false }
        return (try? d.write(to: url, options: .atomic)) != nil
    }
}
