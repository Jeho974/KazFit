import Foundation

public enum Texte {
    /// Minuscules sans accents ni ponctuation, pour comparer et chercher.
    public static func normaliser(_ s: String) -> String {
        let plat = s.replacingOccurrences(of: "œ", with: "oe").replacingOccurrences(of: "Œ", with: "oe")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr_FR"))
        return String(plat.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : " " })
            .split(separator: " ").joined(separator: " ")
    }

    private static let vides: Set<String> = ["de", "du", "des", "la", "le", "les", "a", "au", "aux", "en", "et", "l", "d", "sur", "un", "une", "avec"]

    public static func mots(_ s: String) -> [String] {
        let tous = normaliser(s).split(separator: " ").map(String.init)
        let utiles = tous.filter { !vides.contains($0) }
        return utiles.isEmpty ? tous : utiles
    }

    /// 0 si absent, 1 si le mot est exact.
    static func pertinence(_ mot: String, dans liste: [String]) -> Double {
        var mieux = 0.0
        for m in liste {
            if m == mot { return 1 }
            if m.hasPrefix(mot) { mieux = max(mieux, m == mot + "s" ? 1 : 0.9) } else if mot.count >= 4, m.contains(mot) { mieux = max(mieux, 0.6) }
            if mieux < 0.55, mot.count >= 4 {
                let tolerance = mot.count >= 8 ? 2 : 1
                // Compare aussi au début du mot, pour trouver pendant la frappe.
                let cible = m.count > mot.count + tolerance ? String(m.prefix(mot.count)) : m
                if abs(cible.count - mot.count) <= tolerance, distance(mot, cible, max: tolerance) <= tolerance { mieux = max(mieux, cible.count == mot.count ? 0.53 : 0.5) }
            }
        }
        return mieux
    }

    /// Distance d'édition avec inversion de deux lettres voisines.
    public static func distance(_ a: String, _ b: String, max limite: Int = .max) -> Int {
        let x = Array(a.unicodeScalars), y = Array(b.unicodeScalars)
        if x.isEmpty || y.isEmpty { return Swift.max(x.count, y.count) }
        var avant2 = [Int](), avant = Array(0...y.count)
        for i in 1...x.count {
            var ligne = [i] + Array(repeating: 0, count: y.count)
            for j in 1...y.count {
                let c = x[i - 1] == y[j - 1] ? 0 : 1
                ligne[j] = Swift.min(avant[j] + 1, ligne[j - 1] + 1, avant[j - 1] + c)
                if i > 1, j > 1, x[i - 1] == y[j - 2], x[i - 2] == y[j - 1] { ligne[j] = Swift.min(ligne[j], avant2[j - 2] + 1) }
            }
            if ligne.min()! > limite { return limite + 1 }
            avant2 = avant
            avant = ligne
        }
        return avant[y.count]
    }

    // MARK: Affichage

    public static func nombre(_ v: Double, _ decimales: Int = 2) -> String {
        let p = pow(10, Double(decimales))
        let r = (v * p).rounded() / p
        var s = String(format: "%.\(decimales)f", r)
        if decimales > 0 {
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
        }
        guard s != "-0" else { return "0" }
        // Milliers séparés par une espace fine insécable.
        var entier = String(s.prefix { $0 != "." })
        let reste = s.dropFirst(entier.count).replacingOccurrences(of: ".", with: ",")
        let bord = entier.hasPrefix("-") ? 1 : 0
        var i = entier.count - 3
        while i > bord { entier.insert("\u{202F}", at: entier.index(entier.startIndex, offsetBy: i)); i -= 3 }
        return entier + reste
    }
    public static func kg(_ v: Double) -> String { nombre(v) + " kg" }
    public static func km(_ metres: Double) -> String { String(format: "%.2f", metres / 1000).replacingOccurrences(of: ".", with: ",") }

    /// 4:05 ou 1:04:05.
    public static func duree(_ secondes: Double) -> String {
        let s = Int(secondes.rounded(.down))
        guard s >= 0 else { return "0:00" }
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
    /// « 1 h 05 », « 42 min », « 30 s ».
    public static func dureeLongue(_ secondes: Double) -> String {
        let s = Int(secondes.rounded())
        if s == 0 { return "0 min" }
        if s < 60 { return "\(s) s" }
        let m = Int((Double(s) / 60).rounded())
        return m < 60 ? "\(m) min" : (m % 60 == 0 ? "\(m / 60) h" : String(format: "%d h %02d", m / 60, m % 60))
    }
    /// Allure en minutes par kilomètre, ou tiret si la vitesse n'est pas exploitable.
    public static func allure(_ secondesParKm: Double?) -> String {
        guard let a = secondesParKm, a.isFinite, a > 0, a < 3600 else { return "–:––" }
        let s = Int(a.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
