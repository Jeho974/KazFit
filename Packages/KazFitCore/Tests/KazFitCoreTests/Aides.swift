import Foundation
@testable import KazFitCore

let catalogue = try! Catalogue.charger()
let t0 = Date(timeIntervalSince1970: 1_800_000_000)
var utc: Calendar { var c = Calendar(identifier: .iso8601); c.timeZone = TimeZone(identifier: "Indian/Reunion")!; return c }
let salle = Set(catalogue.equipements.map(\.id))
let maisonHalteres: Set<String> = ["halteres", "tapis_sol", "chaise", "mur"]

func chargeur(_ id: String, _ inv: Inventaire = .salle, _ dispo: Set<String> = salle) -> Chargeur {
    Chargeur(exercice: catalogue.parID[id]!, inventaire: inv, disponible: dispo, equipements: catalogue.equipementParID)
}
func seance(_ id: String, _ jours: Double, _ series: [(Double?, Int)], rpe: Double? = nil, ressenti: Int? = 7) -> Seance {
    let d = t0.addingTimeInterval(-jours * 86_400)
    return Seance(titre: "Essai", debut: d, fin: d.addingTimeInterval(3600),
                  exercices: [ExerciceSeance(exerciceID: id, series: series.map { Serie(charge: $0.0, reps: $0.1, rpe: rpe, valideeA: d) })], ressenti: ressenti, modifieLe: d)
}
/// Trace synthétique en plein océan Indien, loin de toute habitation.
func trace(_ n: Int, pas: Double = 1, vitesse: Double = 3, debut: Date = t0, depart: Double = 0, alt: (Int) -> Double = { _ in 10 }) -> [PointGPS] {
    (0..<n).map { i in
        PointGPS(t: debut.addingTimeInterval(Double(i) * pas), lat: -30 + (depart + Double(i) * pas * vitesse) / 111_195, lon: 70, alt: alt(i), precision: 5)
    }
}
