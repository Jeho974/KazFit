import Foundation

/// Ce que la signature permet, constaté à l'exécution.
enum Signature {
    static var lite: Bool {
        #if LITE
        true
        #else
        false
        #endif
    }
    static var appGroup: Bool { Partage.dossier != nil }
    static var extensionPresente: Bool {
        guard let d = Bundle.main.builtInPlugInsURL else { return false }
        return ((try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: nil)) ?? []).contains { $0.pathExtension == "appex" }
    }
    static var ecritureLocale: Bool {
        let u = URL.documentsDirectory.appending(path: ".essai")
        defer { try? FileManager.default.removeItem(at: u) }
        return (try? Data("ok".utf8).write(to: u)) != nil
    }
}
