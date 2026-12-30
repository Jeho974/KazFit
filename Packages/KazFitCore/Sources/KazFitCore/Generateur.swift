import Foundation

struct Hasard: RandomNumberGenerator {
    var etat: UInt64
    init(_ g: UInt64) { etat = g &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        etat &+= 0x9E37_79B9_7F4A_7C15
        var z = etat
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Générateur de séances par règles, sans réseau. Mêmes demandes, même graine : même séance.
public enum Generateur {
    public enum Accent: String, Codable, CaseIterable, Sendable {
        case complet, haut, bas, poussee, tirage, jambes, tronc
        public var nom: String {
            switch self {
            case .complet: "Corps entier"
            case .haut: "Haut du corps"
            case .bas: "Bas du corps"
            case .poussee: "Poussée"
            case .tirage: "Tirage"
            case .jambes: "Jambes"
            case .tronc: "Tronc"
            }
        }
        /// Familles de mouvements, dans l'ordre de priorité.
        var plan: [[Schema]] {
            switch self {
            case .complet: [[.genou], [.pousseeH, .pousseeV], [.tirageH, .tirageV], [.hanche], [.tronc], [.pousseeV, .pousseeH], [.tirageV, .tirageH], [.fente], [.isolationHaut], [.isolationBas]]
            case .haut: [[.pousseeH], [.tirageH, .tirageV], [.pousseeV], [.tirageV, .tirageH], [.isolationHaut], [.isolationHaut], [.tronc], [.isolationHaut]]
            case .bas, .jambes: [[.genou], [.hanche], [.fente], [.isolationBas], [.tronc], [.isolationBas], [.hanche], [.isolationBas]]
            case .poussee: [[.pousseeH], [.pousseeV], [.pousseeH, .pousseeV], [.isolationHaut], [.isolationHaut], [.isolationHaut], [.tronc]]
            case .tirage: [[.tirageV, .tirageH], [.tirageH, .tirageV], [.isolationHaut], [.tirageH, .tirageV], [.isolationHaut], [.isolationHaut], [.tronc]]
            case .tronc: [[.tronc], [.tronc], [.tronc], [.porte, .tronc], [.tronc], [.hanche], [.tronc]]
            }
        }
        /// Muscles admis pour les exercices d'isolation.
        var isolation: Set<Muscle>? {
            switch self {
            case .poussee: [.pectoraux, .deltAvant, .deltLateral, .triceps]
            case .tirage: [.biceps, .deltArriere, .trapezes, .avantBras, .dorsaux, .milieuDos]
            default: nil
            }
        }
    }

    public struct Demande: Hashable, Sendable {
        public var objectif: Objectif
        public var minutes: Int
        public var niveau: Niveau
        public var materiel: Set<String>
        public var accent: Accent
        public var muscles: Set<Muscle>
        public var zones: Set<Zone>
        /// Récupération par muscle, de 0 (épuisé) à 1 (frais).
        public var recuperation: [Muscle: Double]
        /// Exercices faits récemment, à varier.
        public var recents: Set<String>
        public var favoris: Set<String>
        public var graine: UInt64
        public init(objectif: Objectif = .forme, minutes: Int = 45, niveau: Niveau = .debutant, materiel: Set<String> = [], accent: Accent = .complet,
                    muscles: Set<Muscle> = [], zones: Set<Zone> = [], recuperation: [Muscle: Double] = [:], recents: Set<String> = [],
                    favoris: Set<String> = [], graine: UInt64 = 1) {
            self.objectif = objectif; self.minutes = minutes; self.niveau = niveau; self.materiel = materiel; self.accent = accent; self.muscles = muscles
            self.zones = zones; self.recuperation = recuperation; self.recents = recents; self.favoris = favoris; self.graine = graine
        }
    }

    public struct Resultat: Sendable {
        public var jour: JourProgramme
        public var explication: String
        public var secondes: Double
    }

    static func dosage(_ o: Objectif, _ e: Exercice, _ n: Niveau) -> (series: Int, cible: Cible, repos: Int) {
        let base = e.schema.principal
        switch e.mesure {
        case .duree: return (3, Cible(duree: e.schema == .mobilite ? 40 : (n == .debutant ? 25 : (n == .intermediaire ? 40 : 50))), 45)
        case .distance: return (3, Cible(distance: 30), 75)
        default: break
        }
        switch o {
        case .force:
            // Pas de séries très lourdes pour un débutant.
            if base { return n == .debutant ? (3, Cible(repsMin: 6, repsMax: 8, rpe: 7), 120) : (4, Cible(repsMin: 4, repsMax: 6, rpe: 8), 165) }
            return (3, Cible(repsMin: 8, repsMax: 10), 90)
        case .muscle: return base ? (n == .debutant ? 3 : 4, Cible(repsMin: 8, repsMax: 12), 100) : (3, Cible(repsMin: 10, repsMax: 15), 60)
        case .endurance: return (3, Cible(repsMin: 15, repsMax: 20), 40)
        case .forme: return (3, Cible(repsMin: 10, repsMax: 15), 60)
        case .mobilite: return (2, Cible(repsMin: 8, repsMax: 12), 40)
        }
    }

    public static func generer(_ d: Demande, _ c: Catalogue) -> Resultat? {
        var h = Hasard(d.graine)
        let cible = Double(max(8, d.minutes)) * 60
        let possibles = c.exercices.filter {
            $0.faisable(avec: d.materiel) && $0.niveau <= d.niveau && d.zones.isDisjoint(with: $0.zones) && $0.schema != .cardio && $0.schema != .mobilite
                && (d.niveau == .confirme || $0.schema != .explosif)
        }
        guard !possibles.isEmpty else { return nil }

        func note(_ e: Exercice) -> Double {
            var n = 0.0
            // Préfère les charges aux exercices au poids du corps quand il y en a, sauf en endurance.
            if e.mesure == .charge { n += d.objectif == .force || d.objectif == .muscle ? 2.2 : 0.8 }
            if d.objectif == .force, e.materiel.joined().contains(where: { c.equipementParID[$0]?.charge == .barre }), d.niveau > .debutant { n += 1 }
            if d.niveau == .debutant { n += e.niveau == .debutant ? 1 : 0 } else { n += e.niveau == .debutant ? 0 : 0.6 }
            if !d.muscles.isEmpty { n += d.muscles.isDisjoint(with: e.muscles) ? -2.5 : 3 }
            let r = e.muscles.compactMap { d.recuperation[$0] }
            if let m = r.min() { n += (m - 1) * 4 }
            if d.recents.contains(e.id) { n -= 1.2 }
            if d.favoris.contains(e.id) { n += 1.5 }
            return n + Double.random(in: 0..<1.4, using: &h)
        }

        // 1. Choisit un exercice par famille, en évitant de répéter un muscle isolé.
        var ordre: [Exercice] = []
        var pris = Set<String>()
        var isoles: [Muscle: Int] = [:]
        func ajouter(_ schemas: [Schema]) {
            let l = possibles.filter { e in
                guard !pris.contains(e.id), schemas.contains(e.schema) else { return false }
                if e.schema == .isolationHaut || e.schema == .isolationBas {
                    if let m = d.accent.isolation, m.isDisjoint(with: e.muscles) { return false }
                }
                return true
            }
            var mieux: (Exercice, Double)?
            for e in l {
                let dejaVu = ordre.filter { !Set($0.muscles).isDisjoint(with: e.muscles) }.count
                let n = note(e) - (e.muscles.first.map { Double(isoles[$0] ?? 0) } ?? 0) * 1.5 - Double(dejaVu) * 0.5
                if n > (mieux?.1 ?? -.infinity) { mieux = (e, n) }
            }
            guard let e = mieux?.0 else { return }
            ordre.append(e)
            pris.insert(e.id)
            if let m = e.muscles.first { isoles[m, default: 0] += 1 }
        }
        for s in d.accent.plan { ajouter(s) }
        let familles = Set(d.accent.plan.flatMap { $0 })
        while ordre.count < 14 {
            let n = ordre.count
            ajouter(Array(familles))
            if ordre.count == n { break }
        }
        if ordre.isEmpty { ajouter(Schema.allCases) }
        guard !ordre.isEmpty else { return nil }

        // 2. Retient autant d'exercices que la durée le permet.
        func prescription(_ e: Exercice) -> Prescription {
            let x = dosage(d.objectif, e, d.niveau)
            return Prescription(exerciceID: e.id, series: x.series, cible: x.cible, repos: x.repos)
        }
        var echauffement = min(8, max(3, Int((cible / 60 * 0.1).rounded())))
        var blocs: [Bloc] = []
        func total() -> Double { Double(echauffement) * 60 + blocs.reduce(0) { $0 + Duree.estimer($1, c) } }
        for e in ordre {
            let b = Bloc([prescription(e)])
            if total() + Duree.estimer(b, c) > cible * 1.04 {
                if blocs.isEmpty { blocs.append(b) }
                break
            }
            blocs.append(b)
        }

        // 3. Ajuste séries puis repos pour tomber juste.
        var tours = 0
        while total() > cible * 1.05, tours < 60 {
            tours += 1
            if let i = blocs.indices.last(where: { blocs[$0].prescriptions[0].series > 1 }), tours % 2 == 1 { blocs[i].prescriptions[0].series -= 1 }
            else { for i in blocs.indices where blocs[i].prescriptions[0].repos > 30 { blocs[i].prescriptions[0].repos -= 5 } }
            if tours > 30, blocs.count > 1 { blocs.removeLast() }
        }
        tours = 0
        while total() < cible * 0.95, tours < 200 {
            let manque = cible - total()
            let i = tours % blocs.count
            tours += 1
            let p = blocs[i].prescriptions[0]
            let une = Duree.effort(p, c.parID[p.exerciceID]) + Double(p.repos)
            if p.series < 5, une <= manque * 1.3 { blocs[i].prescriptions[0].series += 1 }
            else if tours > blocs.count, p.repos < 210 { blocs[i].prescriptions[0].repos += 5 }
            else if tours > blocs.count * 12, echauffement < 12 { echauffement += 1 }
        }
        let secondes = total()

        // 4. Une phrase d'explication.
        let gardes = blocs.compactMap { c.parID[$0.prescriptions[0].exerciceID] }
        var parties: [String] = []
        let noms = NSOrderedSet(array: gardes.map { famille($0.schema) }).array.compactMap { $0 as? String }
        parties.append("Séance \(d.accent.nom.lowercased()) de \(Int((secondes / 60).rounded())) min qui combine \(liste(noms))")
        switch d.objectif {
        case .force: parties.append(d.niveau == .debutant ? "avec des charges modérées pour apprendre les gestes" : "avec peu de répétitions et de longs repos pour la force")
        case .muscle: parties.append("en 8 à 15 répétitions pour le volume musculaire")
        case .endurance: parties.append("en séries longues et repos courts")
        case .forme: parties.append("à intensité modérée")
        case .mobilite: parties.append("avec des mouvements amples et légers")
        }
        let fatigues = d.recuperation.filter { $0.value < 0.5 }.keys.map(\.nom).sorted()
        if !fatigues.isEmpty { parties.append("en ménageant \(liste(Array(fatigues.prefix(3)).map { $0.lowercased() })), encore en récupération") }
        if !d.zones.isEmpty { parties.append("sans exercice sollicitant fortement \(liste(d.zones.map { $0.nom.lowercased() }.sorted()))") }
        let jour = JourProgramme(nom: d.accent.nom, blocs: blocs, echauffement: echauffement)
        return Resultat(jour: jour, explication: parties.joined(separator: ", ") + ".", secondes: secondes)
    }

    static func famille(_ s: Schema) -> String {
        switch s {
        case .pousseeH, .pousseeV: "poussée"
        case .tirageH, .tirageV: "tirage"
        case .genou, .fente: "genou"
        case .hanche: "hanche"
        case .tronc: "tronc"
        case .isolationHaut, .isolationBas: "isolation"
        case .porte: "porté"
        default: s.nom.lowercased()
        }
    }
    static func liste(_ l: [String]) -> String {
        l.count < 2 ? l.first ?? "" : l.dropLast().joined(separator: ", ") + " et " + l.last!
    }

    /// Programme complet prêt à lancer, construit à partir de l'objectif et des jours disponibles.
    public static func programme(objectif: Objectif, niveau: Niveau, jours: Int, minutes: Int, materiel: Set<String>, zones: Set<Zone> = [],
                                 semaines: Int = 6, graine: UInt64 = 1, _ c: Catalogue) -> Programme? {
        let n = max(1, min(6, jours))
        let accents: [Accent] = switch n {
        case 1: [.complet]
        case 2: [.complet, .complet]
        case 3: [.complet, .complet, .complet]
        case 4: [.haut, .bas, .haut, .bas]
        case 5: [.poussee, .tirage, .jambes, .haut, .bas]
        default: [.poussee, .tirage, .jambes, .poussee, .tirage, .jambes]
        }
        var modeles: [JourProgramme] = []
        var recents = Set<String>()
        for (i, a) in accents.enumerated() {
            let d = Demande(objectif: objectif, minutes: minutes, niveau: niveau, materiel: materiel, accent: a, zones: zones, recents: recents, graine: graine &+ UInt64(i) &* 101)
            guard var j = generer(d, c)?.jour else { return nil }
            recents.formUnion(j.exercices)
            let memes = accents.filter { $0 == a }.count, rang = accents[...i].filter { $0 == a }.count
            j.nom = memes > 1 ? "\(a.nom) \(["A", "B", "C"][min(2, rang - 1)])" : a.nom
            modeles.append(j)
        }
        let s = (0..<semaines).map { k -> Semaine in
            let dech = (k + 1) % 6 == 0
            return Semaine(decharge: dech, jours: modeles.map { j in
                var x = Programme.copie(j)
                if dech { x.blocs = x.blocs.map { b in Bloc(b.prescriptions.map { var p = $0; p.series = max(1, p.series - 1); return p }) } }
                return x
            })
        }
        return Programme(nom: "Mon programme \(objectif.nom.lowercased())", resume: "\(n) séance\(n > 1 ? "s" : "") de \(minutes) min par semaine, avec une semaine de décharge à la fin.",
                         objectif: objectif, niveau: niveau, semaines: s)
    }
}
