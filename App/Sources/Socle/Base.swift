import Foundation
import SwiftData

// Ce fichier n'importe pas KazFitCore : les deux modules définissent un type `Schema`.

/// Première version de la base. Conservée pour migrer les anciennes installations.
enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [Document.self] }

    @Model final class Document {
        @Attribute(.unique) var cle: String
        var genre: String
        var date: Date
        @Attribute(.externalStorage) var contenu: Data
        init(cle: String, genre: String, date: Date, contenu: Data) {
            self.cle = cle; self.genre = genre; self.date = date; self.contenu = contenu
        }
    }
}

extension SchemaV1 {
    /// Ouvre une base au premier format. Sert à fabriquer une ancienne base pour tester la migration.
    static func conteneur(_ u: URL) throws -> ModelContainer {
        let s = Schema(versionedSchema: SchemaV1.self)
        return try ModelContainer(for: s, configurations: ModelConfiguration(schema: s, url: u, cloudKitDatabase: .none))
    }
}

/// Version actuelle : ajoute la date de modification et le format du contenu.
enum SchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
    static var models: [any PersistentModel.Type] { [Document.self] }

    @Model final class Document {
        @Attribute(.unique) var cle: String
        var genre: String
        var date: Date
        var modifieLe: Date = Date.distantPast
        var format: Int = 1
        /// Structure de KazFitCore encodée en JSON : la même que dans les sauvegardes.
        @Attribute(.externalStorage) var contenu: Data
        init(cle: String, genre: String, date: Date, modifieLe: Date, contenu: Data) {
            self.cle = cle; self.genre = genre; self.date = date; self.modifieLe = modifieLe; self.contenu = contenu
        }
    }
}

typealias Document = SchemaV2.Document

enum PlanMigration: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self] }
    static var stages: [MigrationStage] {
        [.custom(fromVersion: SchemaV1.self, toVersion: SchemaV2.self, willMigrate: nil) { contexte in
            for d in try contexte.fetch(FetchDescriptor<SchemaV2.Document>()) where d.modifieLe == .distantPast { d.modifieLe = d.date }
            try contexte.save()
        }]
    }
}

/// Emplacement et ouverture de la base. Une base illisible n'est jamais écrasée ni supprimée.
struct Emplacement {
    var dossier: URL
    var documents: URL
    var preferences: UserDefaults

    static var normal: Emplacement {
        Emplacement(dossier: .applicationSupportDirectory.appending(path: "KazFit", directoryHint: .isDirectory), documents: .documentsDirectory, preferences: .standard)
    }

    private static let cleNom = "baseActive"
    var fichier: URL { dossier.appending(path: preferences.string(forKey: Self.cleNom) ?? "base.store") }

    enum Probleme: Error { case illisible(copie: URL?, detail: String) }

    func ouvrir() throws -> ModelContainer {
        try? FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        do {
            try verifierEntete()
            let c = try ModelContainer(for: Schema(versionedSchema: SchemaV2.self), migrationPlan: PlanMigration.self,
                                       configurations: ModelConfiguration(schema: Schema(versionedSchema: SchemaV2.self), url: fichier, cloudKitDatabase: .none))
            // Une lecture suffit à révéler une base abîmée.
            _ = try c.mainContext.fetchCount(FetchDescriptor<Document>())
            return c
        } catch {
            throw Probleme.illisible(copie: copier(), detail: error.localizedDescription)
        }
    }

    private struct EnteteInvalide: LocalizedError { var errorDescription: String? { "Le fichier de données est abîmé." } }

    /// SQLite commence toujours par ce texte. Le vérifier avant d'ouvrir évite toute écriture dans un fichier abîmé.
    private func verifierEntete() throws {
        guard FileManager.default.fileExists(atPath: fichier.path) else { return }
        let f = try FileHandle(forReadingFrom: fichier)
        defer { try? f.close() }
        let debut = try f.read(upToCount: 16) ?? Data()
        guard debut.isEmpty || debut == Data("SQLite format 3\0".utf8) else { throw EnteteInvalide() }
    }

    /// Copie la base illisible dans Documents, visible dans l'app Fichiers.
    private func copier() -> URL? {
        let nom = fichier.deletingPathExtension().lastPathComponent
        let cible = documents.appending(path: "Base illisible \(nom)", directoryHint: .isDirectory)
        let fm = FileManager.default
        if fm.fileExists(atPath: cible.path) { return cible }
        guard let l = try? fm.contentsOfDirectory(at: dossier, includingPropertiesForKeys: nil),
              (try? fm.createDirectory(at: cible, withIntermediateDirectories: true)) != nil else { return nil }
        for f in l where f.lastPathComponent.hasPrefix(nom + ".") || f.lastPathComponent.hasPrefix("." + nom) {
            try? fm.copyItem(at: f, to: cible.appending(path: f.lastPathComponent.trimmingPrefix(".")))
        }
        return cible
    }

    /// Prépare une base neuve à côté de l'ancienne, qui reste en place.
    func nouvelleBase() { preferences.set("base-\(Int(Date.now.timeIntervalSince1970)).store", forKey: Self.cleNom) }
}
