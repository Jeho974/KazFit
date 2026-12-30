import KazFitCore
import SwiftUI

/// Premier lancement en cinq étapes courtes. Chacune peut être passée.
struct PremierLancement: View {
    @Environment(Magasin.self) private var magasin
    @Environment(Routeur.self) private var routeur
    @State private var etape = 0
    @State private var lieux: Set<String> = ["Maison"]
    @State private var propose: Programme?
    private let derniere = 5

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) { contenu }.padding(20)
            }
            .background(Teinte.fond)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { if etape > 0 { Button("Retour", systemImage: "chevron.left") { etape -= 1 } } }
                ToolbarItem(placement: .principal) { if etape > 0 { Text("Étape \(etape) sur \(derniere)").font(.subheadline.weight(.semibold)).monospacedDigit() } }
                ToolbarItem(placement: .topBarTrailing) { if etape > 0, etape < derniere { Button("Passer") { suivant() }.accessibilityIdentifier("passer") } }
            }
            .actionEnBas {
                Button(etape == 0 ? "J’ai compris, commencer" : (etape == derniere ? (propose == nil ? "Entrer dans KazFit" : "Lancer ce programme") : "Continuer")) { suivant() }
                    .buttonStyle(.principal).accessibilityIdentifier("continuer")
                if etape == derniere, propose != nil { Button("Choisir plus tard") { terminer(lancer: false) }.frame(minHeight: 44).accessibilityIdentifier("plusTard") }
            }
        }
        .interactiveDismissDisabled()
        .preferredColorScheme(magasin.reglages.theme.schema)
    }

    private func titre(_ t: String, _ s: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(t).font(.system(.largeTitle, weight: .heavy)).fontWidth(.condensed).accessibilityAddTraits(.isHeader)
            Text(s).foregroundStyle(Teinte.encreDouce)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var contenu: some View {
        @Bindable var m = magasin
        switch etape {
        case 0:
            Lambrequin(jours: (0..<7).map { .init(id: $0, lettre: ["K", "A", "Z", "F", "I", "T", ""][$0], nom: "", fait: $0 < 6, prevu: false, aujourdhui: false) }).accessibilityHidden(true)
            titre("Bienvenue dans KazFit", "Votre sport, sur votre iPhone, sans compte et sans connexion.")
            VStack(alignment: .leading, spacing: 14) {
                Label("Avant de commencer", systemImage: "cross.case.fill").font(.headline)
                Text(SecuriteView.avertissement)
                Text("Douleur dans la poitrine, malaise ou essoufflement anormal : arrêtez-vous et appelez le 15 ou le 112.").fontWeight(.semibold)
            }
            .bloc()
        case 1:
            titre("Quel est votre objectif ?", "Vous pourrez en changer à tout moment.")
            VStack(spacing: 10) {
                ForEach(Objectif.allCases, id: \.self) { o in
                    option(o.nom, o.description, choisi: magasin.reglages.objectif == o) { magasin.regler { $0.objectif = o } }
                }
            }
        case 2:
            titre("Où en êtes-vous ?", "Sans test ni charge maximale.")
            VStack(spacing: 10) {
                option("Débutant", "Moins de six mois de pratique régulière, ou une longue pause", choisi: magasin.reglages.niveau == .debutant) { magasin.regler { $0.niveau = .debutant } }
                option("Intermédiaire", "Vous connaissez les grands mouvements", choisi: magasin.reglages.niveau == .intermediaire) { magasin.regler { $0.niveau = .intermediaire } }
                option("Confirmé", "Plusieurs années de pratique suivie", choisi: magasin.reglages.niveau == .confirme) { magasin.regler { $0.niveau = .confirme } }
            }
        case 3:
            titre("Combien de temps ?", "Une séance courte et régulière vaut mieux qu’une longue et rare.")
            VStack(spacing: 18) {
                Compteur(titre: magasin.reglages.jours > 1 ? "séances par semaine" : "séance par semaine", valeur: "\(magasin.reglages.jours)") { magasin.regler { $0.jours = max(1, $0.jours - 1) } } plus: { magasin.regler { $0.jours = min(6, $0.jours + 1) } }
                Compteur(titre: "minutes par séance", valeur: "\(magasin.reglages.minutes)") { magasin.regler { $0.minutes = max(10, $0.minutes - 5) } } plus: { magasin.regler { $0.minutes = min(120, $0.minutes + 5) } }
            }
            .bloc()
        case 4:
            titre("Où vous entraînez-vous ?", "KazFit prépare le matériel de chaque lieu. Vous l’ajusterez dans Réglages.")
            VStack(spacing: 10) {
                ForEach(Lieu.modeles(magasin.catalogue)) { l in
                    option(l.nom, l.nom == "Maison" ? "Chaise, mur, tapis. Ajoutez vos haltères ensuite." : (l.nom == "Salle" ? "Barres, machines, poulies et cardio" : (l.nom == "Voyage" ? "Poids du corps et élastiques" : "Poids du corps, marches")),
                           icone: l.icone, choisi: lieux.contains(l.nom)) { if lieux.contains(l.nom) { lieux.remove(l.nom) } else { lieux.insert(l.nom) } }
                }
            }
            Text("Zones à ménager").font(.titreBloc)
            Text("Les exercices qui les sollicitent fortement ne seront pas proposés.").font(.subheadline).foregroundStyle(Teinte.encreDouce)
            ChoixMultiple(options: Zone.allCases, choix: magasin.lier(\.zones), nom: \.nom)
        default:
            if let p = propose {
                titre("Votre programme est prêt", p.resume)
                ForEach(p.semaines.first?.jours ?? []) { j in
                    VStack(alignment: .leading, spacing: 8) { Text(j.nom).font(.titreBloc); ApercuJour(jour: j, complet: true) }.bloc()
                }
            } else { titre("Tout est prêt", "Choisissez un programme ou démarrez une séance quand vous voulez.") }
        }
    }

    private func option(_ t: String, _ d: String, icone: String? = nil, choisi: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            HStack(spacing: 14) {
                if let icone { Image(systemName: icone).font(.title3).colonneIcone(32).foregroundStyle(Teinte.encreDouce) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(t).font(.headline).foregroundStyle(Teinte.encre)
                    Text(d).font(.subheadline).foregroundStyle(Teinte.encreDouce).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: choisi ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(choisi ? Teinte.flamboyant : Teinte.encreDouce)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(Teinte.surface, in: .rect(cornerRadius: 16))
            .overlay { if choisi { RoundedRectangle(cornerRadius: 16).stroke(Teinte.flamboyant, lineWidth: 2) } }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(choisi ? .isSelected : [])
    }

    private func suivant() {
        if etape == 4 {
            for l in Lieu.modeles(magasin.catalogue) where lieux.contains(l.nom) && !magasin.lieux.contains(where: { $0.nom == l.nom }) { magasin.enregistrer(l) }
            let r = magasin.reglages
            // La salle offre le plus de choix ; sinon le premier lieu coché.
            if let salle = magasin.lieux.first(where: { $0.nom == "Salle" }) { magasin.regler { $0.lieuActif = salle.id } }
            propose = Generateur.programme(objectif: r.objectif, niveau: r.niveau, jours: r.jours, minutes: r.minutes, materiel: magasin.disponible, zones: r.zones, magasin.catalogue)
        }
        if etape >= derniere { terminer(lancer: propose != nil) } else { etape += 1 }
    }
    private func terminer(lancer: Bool) {
        if lancer, let p = propose {
            magasin.enregistrer(p)
            let j = Set(Calendrier.repartition(magasin.reglages.jours))
            magasin.regler { $0.joursSemaine = j; $0.programmeActif = p.id }
            magasin.enregistrer(Calendrier.planifier(p, debut: .now, jours: j, heure: magasin.reglages.heure, calendrier: magasin.calendrier))
        }
        magasin.regler { $0.accueilFait = true }
        routeur.onglet = .aujourdhui
    }
}
