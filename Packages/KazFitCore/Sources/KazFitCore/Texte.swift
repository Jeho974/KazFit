import Foundation

public enum Texte {
    /// Minuscules sans accents ni ponctuation, pour comparer et chercher.
    public static func normaliser(_ s: String) -> String {
        let plat = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr_FR"))
            .replacingOccurrences(of: "œ", with: "oe").replacingOccurrences(of: "æ", with: "ae")
        return String(plat.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : " " })
            .split(separator: " ").joined(separator: " ")
    }
}
