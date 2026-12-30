import Foundation

public enum GroupeMusculaire: String, Codable, CaseIterable, Sendable {
    case pectoraux, dos, epaules, bras, tronc, cuisses, fessiers, mollets, cou
    public var nom: String {
        switch self {
        case .pectoraux: "Pectoraux"
        case .dos: "Dos"
        case .epaules: "Épaules"
        case .bras: "Bras"
        case .tronc: "Tronc"
        case .cuisses: "Cuisses"
        case .fessiers: "Fessiers"
        case .mollets: "Mollets"
        case .cou: "Cou"
        }
    }
}

public enum Muscle: String, Codable, CaseIterable, Sendable {
    case pectoraux, deltAvant, deltLateral, deltArriere, trapezes, dorsaux, milieuDos, lombaires
    case biceps, triceps, avantBras, abdominaux, obliques, flechisseurs
    case fessiers, quadriceps, ischios, adducteurs, abducteurs, mollets, tibial, cou

    public var nom: String {
        switch self {
        case .pectoraux: "Pectoraux"
        case .deltAvant: "Épaule avant"
        case .deltLateral: "Épaule latérale"
        case .deltArriere: "Épaule arrière"
        case .trapezes: "Trapèzes"
        case .dorsaux: "Grands dorsaux"
        case .milieuDos: "Milieu du dos"
        case .lombaires: "Lombaires"
        case .biceps: "Biceps"
        case .triceps: "Triceps"
        case .avantBras: "Avant-bras"
        case .abdominaux: "Abdominaux"
        case .obliques: "Obliques"
        case .flechisseurs: "Fléchisseurs de hanche"
        case .fessiers: "Fessiers"
        case .quadriceps: "Quadriceps"
        case .ischios: "Ischio-jambiers"
        case .adducteurs: "Adducteurs"
        case .abducteurs: "Abducteurs"
        case .mollets: "Mollets"
        case .tibial: "Tibial antérieur"
        case .cou: "Cou"
        }
    }

    public var groupe: GroupeMusculaire {
        switch self {
        case .pectoraux: .pectoraux
        case .deltAvant, .deltLateral, .deltArriere: .epaules
        case .trapezes, .dorsaux, .milieuDos, .lombaires: .dos
        case .biceps, .triceps, .avantBras: .bras
        case .abdominaux, .obliques, .flechisseurs: .tronc
        case .quadriceps, .ischios, .adducteurs: .cuisses
        case .fessiers, .abducteurs: .fessiers
        case .mollets, .tibial: .mollets
        case .cou: .cou
        }
    }
}

/// Zones que l'utilisateur souhaite ménager.
public enum Zone: String, Codable, CaseIterable, Sendable {
    case epaule, coude, poignet, cou, basDuDos, hanche, genou, cheville
    public var nom: String {
        switch self {
        case .epaule: "Épaules"
        case .coude: "Coudes"
        case .poignet: "Poignets"
        case .cou: "Cou"
        case .basDuDos: "Bas du dos"
        case .hanche: "Hanches"
        case .genou: "Genoux"
        case .cheville: "Chevilles"
        }
    }
}

public enum Schema: String, Codable, CaseIterable, Sendable {
    case pousseeH, pousseeV, tirageH, tirageV, genou, fente, hanche, tronc
    case isolationHaut, isolationBas, porte, explosif, cardio, mobilite

    public var nom: String {
        switch self {
        case .pousseeH: "Poussée horizontale"
        case .pousseeV: "Poussée verticale"
        case .tirageH: "Tirage horizontal"
        case .tirageV: "Tirage vertical"
        case .genou: "Flexion de genou"
        case .fente: "Fente"
        case .hanche: "Extension de hanche"
        case .tronc: "Tronc"
        case .isolationHaut: "Isolation haut du corps"
        case .isolationBas: "Isolation bas du corps"
        case .porte: "Porté"
        case .explosif: "Explosif"
        case .cardio: "Cardio"
        case .mobilite: "Mobilité"
        }
    }
    /// Mouvement polyarticulaire servant de base à une séance.
    public var principal: Bool {
        switch self {
        case .pousseeH, .pousseeV, .tirageH, .tirageV, .genou, .fente, .hanche: true
        default: false
        }
    }
}

public enum Niveau: Int, Codable, CaseIterable, Sendable, Comparable {
    case debutant = 1, intermediaire, confirme
    public var nom: String {
        switch self {
        case .debutant: "Débutant"
        case .intermediaire: "Intermédiaire"
        case .confirme: "Confirmé"
        }
    }
    public static func < (a: Niveau, b: Niveau) -> Bool { a.rawValue < b.rawValue }
}

public enum Mesure: String, Codable, CaseIterable, Sendable {
    case charge, reps, duree, distance, assistance
    public var nom: String {
        switch self {
        case .charge: "Charge et répétitions"
        case .reps: "Répétitions"
        case .duree: "Durée"
        case .distance: "Distance"
        case .assistance: "Assistance et répétitions"
        }
    }
}

public enum Objectif: String, Codable, CaseIterable, Sendable {
    case force, muscle, endurance, forme, mobilite
    public var nom: String {
        switch self {
        case .force: "Force"
        case .muscle: "Prise de muscle"
        case .endurance: "Endurance"
        case .forme: "Forme générale"
        case .mobilite: "Mobilité"
        }
    }
    public var description: String {
        switch self {
        case .force: "Soulever plus lourd sur les grands mouvements"
        case .muscle: "Développer le volume musculaire"
        case .endurance: "Courir ou pédaler plus longtemps"
        case .forme: "Bouger régulièrement et se sentir mieux"
        case .mobilite: "Gagner en souplesse et en aisance"
        }
    }
}
