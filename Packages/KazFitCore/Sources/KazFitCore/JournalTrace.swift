import Foundation

/// Journal d'une sortie en cours : une ligne par événement, ajoutée à la fin d'un fichier.
/// Tous les points reçus sont gardés, même rejetés : relire le journal redonne exactement le même suivi.
public enum JournalTrace {
    public static let pause = "P\n", reprise = "R\n", tour = "T\n"
    public static func ligne(_ p: PointGPS) -> String {
        "\(p.t.timeIntervalSinceReferenceDate);\(p.lat);\(p.lon);\(p.alt.map { "\($0)" } ?? "");\(p.precision)\n"
    }
    /// Une dernière ligne coupée par une fermeture brutale est ignorée.
    public static func relire(_ texte: String, dans depart: Suivi) -> Suivi {
        var s = depart
        var lignes = texte.split(separator: "\n", omittingEmptySubsequences: false)
        if !lignes.isEmpty { lignes.removeLast() }
        for l in lignes {
            switch l {
            case "P": s.pause()
            case "R": s.reprendre()
            case "T": s.tourManuel()
            default:
                let c = l.split(separator: ";", omittingEmptySubsequences: false)
                guard c.count == 5, let t = Double(c[0]), let la = Double(c[1]), let lo = Double(c[2]), let pr = Double(c[4]) else { continue }
                s.ajouter(PointGPS(t: Date(timeIntervalSinceReferenceDate: t), lat: la, lon: lo, alt: Double(c[3]), precision: pr))
            }
        }
        return s
    }
}
