import CoreLocation
import CoreMotion
import Foundation
import KazFitCore
import Observation

/// Position GPS, y compris écran verrouillé, avec la seule autorisation « Lorsque l'app est active ».
@Observable final class Localisation: NSObject {
    enum Etat { case inconnu, autorise, approximatif, refuse }
    private(set) var etat = Etat.inconnu
    private(set) var active = false
    /// Précision du dernier point, en mètres.
    private(set) var precision: Double?
    /// Pas par minute.
    private(set) var cadence: Double?
    private(set) var pas = 0

    @ObservationIgnored var recevoir: ((PointGPS) -> Void)?
    @ObservationIgnored private let g = CLLocationManager()
    /// Créé au premier départ à pied : le toucher plus tôt ferait demander l'accès aux mouvements sans raison.
    @ObservationIgnored private var podometre: CMPedometer?
    @ObservationIgnored private var unique: CheckedContinuation<(Double, Double)?, Never>?
    @ObservationIgnored private var simulation: Task<Void, Never>?

    override init() {
        super.init()
        g.delegate = self
        lireEtat()
    }
    private func lireEtat() {
        #if DEBUG
        if Essai.mode != nil { etat = .autorise; return }
        #endif
        switch g.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse: etat = g.accuracyAuthorization == .fullAccuracy ? .autorise : .approximatif
        case .denied, .restricted: etat = .refuse
        default: etat = .inconnu
        }
    }
    func demander() { if etat == .inconnu { g.requestWhenInUseAuthorization() } }

    func demarrer(_ a: Activite, pasDepuis debut: Date?) {
        active = true
        #if DEBUG
        if Essai.mode != nil { simuler(); return }
        #endif
        g.activityType = a == .velo ? .otherNavigation : .fitness
        g.desiredAccuracy = kCLLocationAccuracyBest
        g.distanceFilter = kCLDistanceFilterNone
        g.pausesLocationUpdatesAutomatically = false
        // Sans ce mode dans l'app signée, activer l'arrière-plan ferait planter : on vérifie avant.
        if (Bundle.main.infoDictionary?["UIBackgroundModes"] as? [String])?.contains("location") == true {
            g.allowsBackgroundLocationUpdates = true
            g.showsBackgroundLocationIndicator = true
        }
        demander()
        g.startUpdatingLocation()
        if let debut, a != .velo, CMPedometer.isStepCountingAvailable() { compterPas(debut) }
    }
    func arreter() {
        active = false
        simulation?.cancel()
        g.stopUpdatingLocation()
        podometre?.stopUpdates()
        precision = nil
        cadence = nil
    }

    private func compterPas(_ debut: Date) {
        let p = podometre ?? CMPedometer()
        podometre = p
        p.startUpdates(from: debut) { @Sendable [weak self] d, _ in
            guard let d, let self else { return }
            let n = d.numberOfSteps.intValue, c = d.currentCadence?.doubleValue
            Task { @MainActor in self.pas = n; self.cadence = c.map { $0 * 60 } }
        }
    }

    /// Une seule position, pour la météo.
    func position() async -> (Double, Double)? {
        guard etat == .autorise || etat == .approximatif, unique == nil else { return nil }
        #if DEBUG
        if Essai.mode != nil { return nil }
        #endif
        if let l = g.location, Date.now.timeIntervalSince(l.timestamp) < 1800 { return (l.coordinate.latitude, l.coordinate.longitude) }
        return await withCheckedContinuation { unique = $0; g.requestLocation() }
    }
    private func rendre(_ v: (Double, Double)?) { unique?.resume(returning: v); unique = nil }

    #if DEBUG
    /// Boucle inventée au milieu de l'océan Indien, pour les tests d'interface.
    private func simuler() {
        simulation = Task { [weak self] in
            var i = 900
            while !Task.isCancelled {
                self?.recevoir?(Self.pointSimule(i, .now))
                self?.precision = 5
                self?.cadence = 168
                i += 1
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
    static func pointSimule(_ i: Int, _ t: Date) -> PointGPS {
        let a = Double(i) / 900 * .pi, r = 430.0 / 111_195
        return PointGPS(t: t, lat: -30 + r * sin(a) * (1 + 0.2 * cos(2 * a)), lon: 70 + r * 1.3 * (1 - cos(a)), alt: 20 + 10 * sin(3 * a), precision: 5)
    }
    #endif
}

extension Localisation: CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) { lireEtat() }
    func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) {
        if let d = l.last { rendre((d.coordinate.latitude, d.coordinate.longitude)) }
        guard active else { return }
        for x in l {
            precision = x.horizontalAccuracy >= 0 ? x.horizontalAccuracy : nil
            recevoir?(PointGPS(t: x.timestamp, lat: x.coordinate.latitude, lon: x.coordinate.longitude, alt: x.verticalAccuracy > 0 ? x.altitude : nil, precision: x.horizontalAccuracy))
        }
    }
    func locationManager(_ m: CLLocationManager, didFailWithError e: any Error) { rendre(nil); lireEtat() }
}
