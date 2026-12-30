#if !LITE
import HealthKit
import KazFitCore
import SwiftUI

/// Apple Santé, facultatif. Toute erreur, y compris un droit absent de la signature, laisse l'app utilisable.
enum Sante {
    static let indisponible = "Apple Santé indisponible avec cette signature."
    private static let magasin = HKHealthStore()

    static var disponible: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Renvoie un message d'erreur, ou `nil` si l'autorisation a pu être demandée.
    static func autoriser() async -> String? {
        guard disponible else { return indisponible }
        do {
            try await magasin.requestAuthorization(toShare: [HKWorkoutType.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling)],
                                                   read: [HKQuantityType(.bodyMass)])
        } catch { return indisponible }
        return magasin.authorizationStatus(for: .workoutType()) == .sharingAuthorized ? nil : "Autorisation refusée. Vous pouvez la modifier dans l’app Santé."
    }

    static func enregistrer(_ s: Seance) async {
        guard disponible, magasin.authorizationStatus(for: .workoutType()) == .sharingAuthorized, let fin = s.fin, fin > s.debut else { return }
        let c = HKWorkoutConfiguration()
        c.activityType = genre(s)
        c.locationType = s.genre == .exterieur ? .outdoor : .indoor
        let b = HKWorkoutBuilder(healthStore: magasin, configuration: c, device: .local())
        do {
            try await b.beginCollection(at: s.debut)
            var l: [HKSample] = []
            if let k = s.kcal, k > 0, magasin.authorizationStatus(for: HKQuantityType(.activeEnergyBurned)) == .sharingAuthorized {
                l.append(HKQuantitySample(type: HKQuantityType(.activeEnergyBurned), quantity: HKQuantity(unit: .kilocalorie(), doubleValue: k), start: s.debut, end: fin))
            }
            if let d = s.cardio?.distance, d > 0, s.genre == .exterieur {
                let t = HKQuantityType(s.cardio?.activite == .velo ? .distanceCycling : .distanceWalkingRunning)
                if magasin.authorizationStatus(for: t) == .sharingAuthorized { l.append(HKQuantitySample(type: t, quantity: HKQuantity(unit: .meter(), doubleValue: d), start: s.debut, end: fin)) }
            }
            if !l.isEmpty { try await b.addSamples(l) }
            try await b.endCollection(at: fin)
            _ = try await b.finishWorkout()
        } catch { b.discardWorkout() }
    }

    /// Dernier poids connu de l'app Santé.
    static func poids() async -> Double? {
        guard disponible else { return nil }
        let q = HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(.bodyMass))], sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1)
        return try? await q.result(for: magasin).first?.quantity.doubleValue(for: .gramUnit(with: .kilo))
    }

    private static func genre(_ s: Seance) -> HKWorkoutActivityType {
        switch s.genre {
        case .musculation: return .traditionalStrengthTraining
        case .intervalles: return .highIntensityIntervalTraining
        case .mobilite: return .flexibility
        case .exterieur:
            switch s.cardio?.activite { case .marche: return .walking; case .randonnee: return .hiking; case .velo: return .cycling; default: return .running }
        case .machine:
            switch s.cardio?.machineID ?? "" {
            case "tapis", "tapis_incurve": return .running
            case "tapis_marche": return .walking
            case "velo_droit", "velo_allonge", "spinning", "air_bike", "home_trainer": return .cycling
            case "rameur": return .rowing
            case "elliptique": return .elliptical
            case "stepper": return .stairClimbing
            case "escalier": return .stairs
            default: return .mixedCardio
            }
        }
    }
}

struct SectionSante: View {
    @Environment(Magasin.self) private var magasin
    @State private var message: String?
    var body: some View {
        Section {
            if Sante.disponible {
                Toggle("Enregistrer mes séances dans Santé", isOn: Binding { magasin.reglages.sante } set: { actif in
                    if !actif { magasin.regler { $0.sante = false }; message = nil; return }
                    Task {
                        message = await Sante.autoriser()
                        magasin.regler { $0.sante = message == nil }
                    }
                })
                if magasin.reglages.sante {
                    Button("Reprendre mon poids depuis Santé") {
                        Task {
                            if let p = await Sante.poids() {
                                magasin.regler { $0.poidsDefaut = (p * 10).rounded() / 10 }
                                if magasin.reglages.suiviCorps { magasin.enregistrer(MesureCorps(genre: .poids, valeur: (p * 10).rounded() / 10)) }
                                message = "Poids repris : \(Texte.kg((p * 10).rounded() / 10))."
                            } else { message = "Aucun poids lisible dans Santé." }
                        }
                    }
                }
            } else { Text(Sante.indisponible) }
            if let message { Remarque(texte: message) }
        } header: { Text("Apple Santé") } footer: { Text("Facultatif, désactivé par défaut. L’app fonctionne entièrement sans.") }
        .listRowBackground(Teinte.surface)
    }
}
#endif
