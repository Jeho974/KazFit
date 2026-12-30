import CoreBluetooth
import Foundation
import KazFitCore
import Observation

/// Ceintures cardio et machines FTMS, en lecture seule : l'app ne fait que s'abonner aux mesures et n'écrit jamais rien.
@Observable final class Capteurs: NSObject {
    struct Appareil: Identifiable, Hashable { var id: UUID; var nom: String; var cardio: Bool; var signal: Int }
    enum Etat { case arrete, attente, pret, eteint, refuse, absent }

    private(set) var etat = Etat.arrete
    private(set) var recherche = false
    private(set) var trouves: [Appareil] = []
    private(set) var connectes: [UUID: String] = [:]
    private(set) var enConnexion: Set<UUID> = []
    private(set) var machine: MesureMachine?
    private var derniereFC: (bpm: Int, date: Date)?
    private var derniereMachine: Date?

    /// Fréquence cardiaque récente, ou `nil` si le capteur s'est tu.
    var fc: Int? {
        if let f = derniereFC, Date.now.timeIntervalSince(f.date) < 8, f.bpm > 0 { return f.bpm }
        return machineActive?.fc
    }
    var machineActive: MesureMachine? { derniereMachine.map { Date.now.timeIntervalSince($0) < 10 } == true ? machine : nil }

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var peripheriques: [UUID: CBPeripheral] = [:]
    @ObservationIgnored private let prefs: UserDefaults
    @ObservationIgnored private static let services = [CBUUID(string: Bluetooth.serviceFC), CBUUID(string: Bluetooth.serviceFTMS)]
    @ObservationIgnored private static let mesures = [Bluetooth.mesureFC, Bluetooth.tapis, Bluetooth.velo, Bluetooth.rameur, Bluetooth.elliptique].map { CBUUID(string: $0) }

    init(_ p: UserDefaults) { prefs = p; super.init() }

    private var retenus: [UUID] {
        get { (prefs.stringArray(forKey: "capteurs") ?? []).compactMap(UUID.init) }
        set { prefs.set(newValue.map(\.uuidString), forKey: "capteurs") }
    }

    /// La demande d'autorisation n'apparaît qu'au premier usage.
    func preparer() {
        guard central == nil else { return }
        etat = .attente
        central = CBCentralManager(delegate: self, queue: nil, options: [CBCentralManagerOptionShowPowerAlertKey: false])
    }
    /// Au départ d'une séance : retrouve les capteurs déjà utilisés, sans rien demander aux autres personnes.
    func reconnecter() { if !retenus.isEmpty { preparer(); rappeler() } }

    func chercher(_ actif: Bool) {
        preparer()
        recherche = actif
        guard etat == .pret, let central else { return }
        if actif { trouves = []; central.scanForPeripherals(withServices: Self.services) } else { central.stopScan() }
    }
    func connecter(_ a: Appareil) {
        guard let p = peripheriques[a.id] else { return }
        enConnexion.insert(a.id)
        if !retenus.contains(a.id) { retenus.append(a.id) }
        central?.connect(p)
    }
    func oublier(_ id: UUID) {
        retenus.removeAll { $0 == id }
        enConnexion.remove(id)
        if let p = peripheriques[id] { central?.cancelPeripheralConnection(p) }
        connectes[id] = nil
    }
    private func rappeler() {
        guard etat == .pret, let central else { return }
        for p in central.retrievePeripherals(withIdentifiers: retenus) where p.state == .disconnected {
            peripheriques[p.identifier] = p
            central.connect(p)
        }
    }
}

extension Capteurs: CBCentralManagerDelegate, CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ c: CBCentralManager) {
        switch c.state {
        case .poweredOn: etat = .pret; rappeler(); if recherche { chercher(true) }
        case .poweredOff: etat = .eteint; connectes = [:]
        case .unauthorized: etat = .refuse
        case .unsupported: etat = .absent
        default: etat = .attente
        }
    }
    func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral, advertisementData d: [String: Any], rssi: NSNumber) {
        peripheriques[p.identifier] = p
        let s = d[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let a = Appareil(id: p.identifier, nom: p.name ?? d[CBAdvertisementDataLocalNameKey] as? String ?? "Appareil sans nom", cardio: s.contains(Self.services[0]), signal: rssi.intValue)
        if let i = trouves.firstIndex(where: { $0.id == a.id }) { trouves[i] = a } else { trouves.append(a) }
    }
    func centralManager(_ c: CBCentralManager, didConnect p: CBPeripheral) {
        enConnexion.remove(p.identifier)
        connectes[p.identifier] = p.name ?? "Capteur"
        p.delegate = self
        p.discoverServices(Self.services)
    }
    func centralManager(_ c: CBCentralManager, didFailToConnect p: CBPeripheral, error: (any Error)?) { enConnexion.remove(p.identifier) }
    func centralManager(_ c: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: (any Error)?) {
        connectes[p.identifier] = nil
        // Coupure subie : iOS se reconnecte seul dès que le capteur réapparaît.
        if retenus.contains(p.identifier) { c.connect(p) }
    }
    func peripheral(_ p: CBPeripheral, didDiscoverServices error: (any Error)?) {
        for s in p.services ?? [] { p.discoverCharacteristics(Self.mesures, for: s) }
    }
    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: (any Error)?) {
        for c in s.characteristics ?? [] where c.properties.contains(.notify) { p.setNotifyValue(true, for: c) }
    }
    func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: (any Error)?) {
        guard let d = c.value else { return }
        let id = c.uuid.uuidString.uppercased()
        if id == Bluetooth.mesureFC {
            if let m = Bluetooth.frequence(d), m.contact != false { derniereFC = (m.bpm, .now) }
        } else if let m = Bluetooth.machine(id, d) {
            var n = machineActive ?? MesureMachine()
            n.fusionner(m)
            machine = n
            derniereMachine = .now
        }
    }
}
