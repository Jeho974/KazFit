import Foundation
import KazFitCore

/// Fichiers de sauvegarde du dossier Documents, visible dans l'app Fichiers.
struct Sauvegardes {
    var documents: URL
    static let nombreGarde = 8

    struct Fichier: Identifiable, Hashable {
        var url: URL
        var date: Date
        var taille: Int
        var id: URL { url }
    }

    var dossier: URL { documents.appending(path: "Sauvegardes", directoryHint: .isDirectory) }

    func liste() -> [Fichier] {
        let l = (try? FileManager.default.contentsOfDirectory(at: dossier, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey])) ?? []
        return l.filter { $0.pathExtension == "json" }.compactMap { u in
            guard let v = try? u.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]) else { return nil }
            return Fichier(url: u, date: v.contentModificationDate ?? .distantPast, taille: v.fileSize ?? 0)
        }.sorted { $0.date > $1.date }
    }

    static func nom(_ prefixe: String, _ d: Date = .now) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd-HHmmss"
        return "\(prefixe)-\(f.string(from: d)).json"
    }

    /// Écrit une sauvegarde automatique puis ne garde que les plus récentes. Les copies d'avant restauration ne sont pas comptées.
    @discardableResult
    func ecrire(_ c: Contenu, prefixe: String = "KazFit-auto") async throws -> URL {
        let cible = dossier.appending(path: Self.nom(prefixe)), d = dossier
        try await Task.detached(priority: .utility) {
            try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
            try Sauvegarde(contenu: c).encoder().write(to: cible, options: .atomic)
        }.value
        if prefixe == "KazFit-auto" {
            for f in liste().filter({ $0.url.lastPathComponent.hasPrefix("KazFit-auto-") }).dropFirst(Self.nombreGarde) { try? FileManager.default.removeItem(at: f.url) }
        }
        return cible
    }

    /// Prépare un fichier à partager, dans le dossier temporaire.
    static func exporter(_ c: Contenu) async throws -> URL {
        let u = URL.temporaryDirectory.appending(path: nom("KazFit"))
        try await Task.detached(priority: .userInitiated) { try Sauvegarde(contenu: c).encoder().write(to: u, options: .atomic) }.value
        return u
    }

    static func lire(_ u: URL) async throws -> Sauvegarde {
        let acces = u.startAccessingSecurityScopedResource()
        defer { if acces { u.stopAccessingSecurityScopedResource() } }
        return try await Task.detached(priority: .userInitiated) { try Sauvegarde.lire(Data(contentsOf: u)) }.value
    }
}

extension Magasin {
    var sauvegardes: Sauvegardes { Sauvegardes(documents: emplacement.documents) }

    /// Sauvegarde automatique au plus une fois par jour, seulement s'il y a quelque chose à garder.
    func sauvegardeAutomatique(maintenant: Date = .now) async {
        guard !seances.isEmpty || !lieux.isEmpty || !programmes.isEmpty else { return }
        if let d = sauvegardes.liste().first(where: { $0.url.lastPathComponent.hasPrefix("KazFit-auto-") })?.date, maintenant.timeIntervalSince(d) < 20 * 3600 { return }
        _ = try? await sauvegardes.ecrire(contenu(photos: false))
    }
}
