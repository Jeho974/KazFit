import Foundation
import KazFitCore
import Observation
import SwiftData

/// Toutes les données de l'app. Chaque modification est écrite tout de suite dans SwiftData.
@Observable final class Magasin {
    enum Genre: String, CaseIterable { case seance, trace, programme, prevue, lieu, fiche, exercice, equipement, mesure, photo, reglages }

    /// Séances terminées, de la plus récente à la plus ancienne.
    private(set) var seances: [Seance] = []
    /// Séance en cours, retrouvée après un plantage ou une fermeture forcée.
    private(set) var active: Seance?
    private(set) var programmes: [Programme] = []
    private(set) var planning: [SeancePrevue] = []
    private(set) var lieux: [Lieu] = []
    private(set) var fiches: [String: FicheExercice] = [:]
    private(set) var exercicesPerso: [ExercicePerso] = []
    private(set) var equipementsPerso: [EquipementPerso] = []
    private(set) var mesures: [MesureCorps] = []
    private(set) var reglages = Reglages()
    private(set) var catalogue: Catalogue
    /// Éléments que cette version ne sait pas lire. Ils restent dans la base.
    private(set) var illisibles = 0
    var erreurEcriture: String?

    let fournis: [Programme]
    let routines: [Routine]
    let emplacement: Emplacement
    @ObservationIgnored private let contenant: ModelContainer
    @ObservationIgnored private var contexte: ModelContext { contenant.mainContext }
    @ObservationIgnored private var documents: [String: Document] = [:]
    @ObservationIgnored private let catalogueFourni: Catalogue
    @ObservationIgnored private let encodeur = Sauvegarde.encodeur()

    // MARK: Chargement

    private struct Brut: Sendable { var genre: String; var data: Data }
    private struct Charge: Sendable {
        var contenu = Contenu()
        var illisibles = 0
        var catalogue: Catalogue
        var fournis: [Programme]
        var routines: [Routine]
    }

    static func ouvrir(_ emplacement: Emplacement) async throws -> Magasin {
        let contenant = try emplacement.ouvrir()
        let trace = Genre.trace.rawValue, photo = Genre.photo.rawValue
        let docs = try contenant.mainContext.fetch(FetchDescriptor<Document>(predicate: #Predicate { $0.genre != trace && $0.genre != photo }))
        let bruts = docs.map { Brut(genre: $0.genre, data: $0.contenu) }
        let charge = try await Task.detached(priority: .userInitiated) { try Self.decoder(bruts) }.value
        return Magasin(emplacement, contenant, docs, charge)
    }

    private nonisolated static func decoder(_ l: [Brut]) throws -> Charge {
        var r = Charge(catalogue: try Catalogue.charger(), fournis: Fournis.programmes(), routines: Fournis.routines())
        let d = Sauvegarde.decodeur()
        var mauvais = 0
        func lire<T: Decodable>(_ x: Brut, _ cible: inout [T]) {
            if let v = try? d.decode(T.self, from: x.data) { cible.append(v) } else { mauvais += 1 }
        }
        for x in l {
            switch x.genre {
            case "seance": lire(x, &r.contenu.seances)
            case "programme": lire(x, &r.contenu.programmes)
            case "prevue": lire(x, &r.contenu.planning)
            case "lieu": lire(x, &r.contenu.lieux)
            case "fiche": lire(x, &r.contenu.fiches)
            case "exercice": lire(x, &r.contenu.exercicesPerso)
            case "equipement": lire(x, &r.contenu.equipementsPerso)
            case "mesure": lire(x, &r.contenu.mesures)
            case "reglages": r.contenu.reglages = try? d.decode(Reglages.self, from: x.data)
            default: mauvais += 1
            }
        }
        r.illisibles = mauvais
        return r
    }

    private init(_ e: Emplacement, _ contenant: ModelContainer, _ docs: [Document], _ c: Charge) {
        emplacement = e
        self.contenant = contenant
        contenant.mainContext.autosaveEnabled = false
        catalogueFourni = c.catalogue
        catalogue = c.catalogue
        fournis = c.fournis
        routines = c.routines
        illisibles = c.illisibles
        documents = Dictionary(docs.map { ($0.cle, $0) }, uniquingKeysWith: { a, _ in a })
        installer(c.contenu)
    }

    private func installer(_ c: Contenu) {
        seances = c.seances.filter { $0.fin != nil }.sorted { $0.debut > $1.debut }
        active = c.seances.filter { $0.fin == nil }.max { $0.debut < $1.debut }
        programmes = c.programmes.sorted { $0.nom.localizedCompare($1.nom) == .orderedAscending }
        planning = c.planning.sorted { $0.date < $1.date }
        lieux = c.lieux.sorted { $0.nom.localizedCompare($1.nom) == .orderedAscending }
        fiches = Dictionary(c.fiches.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        exercicesPerso = c.exercicesPerso
        equipementsPerso = c.equipementsPerso
        mesures = c.mesures.sorted { $0.date < $1.date }
        reglages = c.reglages ?? Reglages()
        actualiserCatalogue()
    }

    private func actualiserCatalogue() {
        catalogue = catalogueFourni.avec(exercices: exercicesPerso.map(\.exercice), equipements: equipementsPerso.map(\.equipement))
    }

    // MARK: Écriture

    private func poser<T: Encodable>(_ g: Genre, _ id: String, date: Date, modifieLe: Date = .now, _ valeur: T) {
        guard let d = try? encodeur.encode(valeur) else { erreurEcriture = "Une donnée n’a pas pu être préparée."; return }
        let cle = g.rawValue + ":" + id
        if let doc = trouver(cle) {
            doc.contenu = d; doc.date = date; doc.modifieLe = modifieLe
        } else {
            let doc = Document(cle: cle, genre: g.rawValue, date: date, modifieLe: modifieLe, contenu: d)
            contexte.insert(doc)
            if g != .trace, g != .photo { documents[cle] = doc }
        }
    }
    private func trouver(_ cle: String) -> Document? {
        if let d = documents[cle] { return d }
        var f = FetchDescriptor<Document>(predicate: #Predicate { $0.cle == cle })
        f.fetchLimit = 1
        return try? contexte.fetch(f).first
    }
    private func oter(_ g: Genre, _ id: String) {
        let cle = g.rawValue + ":" + id
        if let d = trouver(cle) { contexte.delete(d) }
        documents[cle] = nil
    }
    private func valider() {
        do { try contexte.save(); erreurEcriture = nil } catch { erreurEcriture = "Enregistrement impossible : \(error.localizedDescription)" }
    }

    // MARK: Séances

    func enregistrer(_ s: Seance) {
        var s = s
        s.modifieLe = .now
        if s.fin == nil { active = s } else {
            if active?.id == s.id { active = nil }
            seances.removeAll { $0.id == s.id }
            seances.insert(s, at: seances.firstIndex { $0.debut < s.debut } ?? seances.endIndex)
        }
        poser(.seance, s.id.uuidString, date: s.debut, modifieLe: s.modifieLe, s)
        valider()
    }
    func supprimer(_ s: Seance) {
        if active?.id == s.id { active = nil }
        seances.removeAll { $0.id == s.id }
        oter(.seance, s.id.uuidString)
        oter(.trace, s.id.uuidString)
        for var p in planning where p.seanceID == s.id {
            p.seanceID = nil; p.statut = .prevue
            remplacer(p)
        }
        valider()
    }
    func trace(_ id: UUID) -> [PointGPS]? {
        guard let d = trouver("trace:" + id.uuidString) else { return nil }
        return try? Sauvegarde.decodeur().decode(TraceSauvee.self, from: d.contenu).points
    }
    func enregistrer(trace points: [PointGPS], pour id: UUID, date: Date) {
        poser(.trace, id.uuidString, date: date, TraceSauvee(id: id, points: points))
        valider()
    }

    // MARK: Programmes et calendrier

    func enregistrer(_ p: Programme) {
        var p = p
        p.modifieLe = .now
        programmes.removeAll { $0.id == p.id }
        programmes.append(p)
        programmes.sort { $0.nom.localizedCompare($1.nom) == .orderedAscending }
        poser(.programme, p.id.uuidString, date: p.modifieLe, p)
        valider()
    }
    func supprimer(_ p: Programme) {
        programmes.removeAll { $0.id == p.id }
        oter(.programme, p.id.uuidString)
        for s in planning where s.ref.programmeID == p.id && s.statut == .prevue { oter(.prevue, s.id.uuidString) }
        planning.removeAll { $0.ref.programmeID == p.id && $0.statut == .prevue }
        if reglages.programmeActif == p.id { regler { $0.programmeActif = nil } }
        valider()
    }
    private func remplacer(_ s: SeancePrevue) {
        planning.removeAll { $0.id == s.id }
        planning.insert(s, at: planning.firstIndex { $0.date > s.date } ?? planning.endIndex)
        poser(.prevue, s.id.uuidString, date: s.date, modifieLe: s.modifieLe, s)
    }
    func enregistrer(_ l: [SeancePrevue]) {
        for var s in l where planning.first(where: { $0.id == s.id }) != s { s.modifieLe = .now; remplacer(s) }
        valider()
    }
    func supprimer(prevues l: [SeancePrevue]) {
        let ids = Set(l.map(\.id))
        planning.removeAll { ids.contains($0.id) }
        for i in ids { oter(.prevue, i.uuidString) }
        valider()
    }

    // MARK: Lieux et matériel

    func enregistrer(_ l: Lieu) {
        var l = l
        l.modifieLe = .now
        lieux.removeAll { $0.id == l.id }
        lieux.append(l)
        lieux.sort { $0.nom.localizedCompare($1.nom) == .orderedAscending }
        poser(.lieu, l.id.uuidString, date: l.modifieLe, l)
        if reglages.lieuActif == nil { regler { $0.lieuActif = l.id } }
        valider()
    }
    func supprimer(_ l: Lieu) {
        lieux.removeAll { $0.id == l.id }
        oter(.lieu, l.id.uuidString)
        if reglages.lieuActif == l.id { regler { $0.lieuActif = lieux.first?.id } }
        valider()
    }
    var lieu: Lieu? { lieux.first { $0.id == reglages.lieuActif } ?? lieux.first }
    /// Matériel du lieu actif. Sans lieu enregistré, tout est considéré disponible.
    var disponible: Set<String> { lieu?.materiel ?? Set(catalogue.equipements.map(\.id)) }
    /// Nom d'un exercice, adapté au matériel du lieu de la séance.
    func nom(_ id: String, lieu l: Lieu? = nil) -> String { catalogue.nom(id, avec: (l ?? lieu)?.materiel ?? disponible) }
    var inventaire: Inventaire { lieu?.inventaire ?? .salle }
    func lieu(_ id: UUID?) -> Lieu? { lieux.first { $0.id == id } }
    func chargeur(_ e: Exercice, lieu l: Lieu? = nil) -> Chargeur {
        let l = l ?? lieu
        return Chargeur(exercice: e, inventaire: l?.inventaire ?? .salle, disponible: l?.materiel ?? disponible, equipements: catalogue.equipementParID)
    }

    func enregistrer(_ e: EquipementPerso) {
        equipementsPerso.removeAll { $0.id == e.id }
        equipementsPerso.append(e)
        poser(.equipement, e.id, date: .now, e)
        actualiserCatalogue()
        valider()
    }
    func supprimer(_ e: EquipementPerso) {
        equipementsPerso.removeAll { $0.id == e.id }
        oter(.equipement, e.id)
        actualiserCatalogue()
        valider()
    }

    // MARK: Exercices

    func fiche(_ id: String) -> FicheExercice { fiches[id] ?? FicheExercice(id: id) }
    var favoris: Set<String> { Set(fiches.values.filter(\.favori).map(\.id)) }
    func modifierFiche(_ id: String, _ f: (inout FicheExercice) -> Void) {
        var x = fiche(id)
        f(&x)
        x.modifieLe = .now
        fiches[id] = x
        poser(.fiche, id, date: x.modifieLe, x)
        valider()
    }
    func enregistrer(_ e: ExercicePerso) {
        var e = e
        e.modifieLe = .now
        exercicesPerso.removeAll { $0.id == e.id }
        exercicesPerso.append(e)
        poser(.exercice, e.id, date: e.modifieLe, e)
        actualiserCatalogue()
        valider()
    }
    func supprimer(_ e: ExercicePerso) {
        exercicesPerso.removeAll { $0.id == e.id }
        oter(.exercice, e.id)
        actualiserCatalogue()
        valider()
    }

    // MARK: Suivi du corps

    func enregistrer(_ m: MesureCorps) {
        mesures.removeAll { $0.id == m.id }
        mesures.append(m)
        mesures.sort { $0.date < $1.date }
        poser(.mesure, m.id.uuidString, date: m.date, m)
        valider()
    }
    func supprimer(_ m: MesureCorps) {
        mesures.removeAll { $0.id == m.id }
        oter(.mesure, m.id.uuidString)
        valider()
    }
    var poids: Double { mesures.last { $0.genre == .poids }?.valeur ?? reglages.poidsDefaut }

    func photos() -> [PhotoSuivi] {
        let g = Genre.photo.rawValue
        let l = (try? contexte.fetch(FetchDescriptor<Document>(predicate: #Predicate { $0.genre == g }, sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []
        return l.compactMap { try? Sauvegarde.decodeur().decode(PhotoSuivi.self, from: $0.contenu) }
    }
    func enregistrer(_ p: PhotoSuivi) { poser(.photo, p.id.uuidString, date: p.date, p); valider() }
    func supprimer(_ p: PhotoSuivi) { oter(.photo, p.id.uuidString); valider() }

    // MARK: Réglages

    func regler(_ f: (inout Reglages) -> Void) {
        var r = reglages
        f(&r)
        guard r != reglages else { return }
        reglages = r
        poser(.reglages, "app", date: .now, r)
        valider()
    }

    // MARK: Sauvegarde

    /// Tout le contenu. Les photos n'y sont que sur demande explicite.
    func contenu(photos avecPhotos: Bool) -> Contenu {
        var c = Contenu()
        c.seances = seances + (active.map { [$0] } ?? [])
        c.programmes = programmes
        c.planning = planning
        c.lieux = lieux
        c.fiches = fiches.values.sorted { $0.id < $1.id }
        c.exercicesPerso = exercicesPerso
        c.equipementsPerso = equipementsPerso
        c.mesures = mesures
        c.reglages = reglages
        let g = Genre.trace.rawValue
        c.traces = ((try? contexte.fetch(FetchDescriptor<Document>(predicate: #Predicate { $0.genre == g }))) ?? [])
            .compactMap { try? Sauvegarde.decodeur().decode(TraceSauvee.self, from: $0.contenu) }.sorted { $0.id.uuidString < $1.id.uuidString }
        if avecPhotos { c.photos = photos() }
        return c
    }

    /// Remplace tout le contenu. Les photos locales sont gardées si la sauvegarde n'en contient pas.
    func remplacer(par c: Contenu) {
        let garde = c.photos.isEmpty ? Genre.photo.rawValue : "aucun"
        for d in (try? contexte.fetch(FetchDescriptor<Document>(predicate: #Predicate { $0.genre != garde }))) ?? [] { contexte.delete(d) }
        documents = [:]
        valider()
        ecrireTout(c)
    }
    func fusionner(avec c: Contenu) { ecrireTout(Sauvegarde.fusionner(contenu(photos: true), c).contenu) }

    private func ecrireTout(_ c: Contenu) {
        for s in c.seances { poser(.seance, s.id.uuidString, date: s.debut, modifieLe: s.modifieLe, s) }
        for t in c.traces { poser(.trace, t.id.uuidString, date: t.points.first?.t ?? .now, t) }
        for p in c.programmes { poser(.programme, p.id.uuidString, date: p.modifieLe, modifieLe: p.modifieLe, p) }
        for p in c.planning { poser(.prevue, p.id.uuidString, date: p.date, modifieLe: p.modifieLe, p) }
        for l in c.lieux { poser(.lieu, l.id.uuidString, date: l.modifieLe, modifieLe: l.modifieLe, l) }
        for f in c.fiches { poser(.fiche, f.id, date: f.modifieLe, modifieLe: f.modifieLe, f) }
        for e in c.exercicesPerso { poser(.exercice, e.id, date: e.modifieLe, modifieLe: e.modifieLe, e) }
        for e in c.equipementsPerso { poser(.equipement, e.id, date: e.modifieLe, modifieLe: e.modifieLe, e) }
        for m in c.mesures { poser(.mesure, m.id.uuidString, date: m.date, modifieLe: m.modifieLe, m) }
        for p in c.photos { poser(.photo, p.id.uuidString, date: p.date, modifieLe: p.modifieLe, p) }
        poser(.reglages, "app", date: .now, c.reglages ?? Reglages())
        valider()
        installer(c)
    }
}
