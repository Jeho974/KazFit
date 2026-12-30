import KazFitCore
import Observation
import SwiftUI

enum Onglet: Hashable { case aujourdhui, programmes, demarrer, exercices, progres }

/// Onglet choisi et écran de séance ouvert.
@Observable final class Routeur {
    var onglet = Onglet.aujourdhui
    /// Un écran de séance couvre l'app. La séance elle-même vit dans le magasin.
    var seanceOuverte = false
    /// Départ demandé alors qu'une séance est déjà en cours.
    var enAttente: Depart?

    struct Depart: Identifiable { let id = UUID(); var lancer: () -> Void }

    func demarrer(_ m: Magasin, _ lancer: @escaping () -> Void) {
        if m.active != nil { enAttente = Depart(lancer: lancer) } else { lancer(); seanceOuverte = true }
    }
}

struct Accueillir: View {
    @Environment(Magasin.self) private var magasin
    @State private var routeur = Routeur()
    @State private var outils: Outils?
    @State private var message: String?
    @Environment(\.scenePhase) private var phase

    /// Objets qui vivent autant que l'app ouverte.
    struct Outils { var pilote: Pilote; var meneur: Meneur; var capteurs: Capteurs }

    var body: some View {
        Group {
            if let outils {
                onglets.environment(outils.pilote).environment(outils.meneur).environment(outils.capteurs)
                    .fullScreenCover(isPresented: Bindable(routeur).seanceOuverte) {
                        EcranSeance().environment(outils.pilote).environment(outils.meneur).environment(outils.capteurs).environment(magasin).environment(routeur)
                            .tint(Teinte.flamboyant).preferredColorScheme(magasin.reglages.theme.schema)
                    }
            } else { Color.clear }
        }
        .environment(routeur)
        .onAppear(perform: preparer)
        .onChange(of: magasin.reglages, initial: true) { _, r in
            Sons.commun.regler(sons: r.sons, voix: r.voix, vibrations: r.vibrations)
            Direct.active = r.liveActivity
        }
        .onChange(of: phase) { _, p in if p == .active { magasin.actualiserWidget(); Task { await Rappels.actualiser(magasin) } } }
        .onOpenURL { u in
            if u.scheme == "kazfit" { ouvrir(u.host() ?? "") } else if u.isFileURL {
                do { _ = try ImportGPX.importer(u, magasin); routeur.onglet = .progres; message = "Sortie importée dans l’historique." } catch { message = error.localizedDescription }
            }
        }
        .onChange(of: Demandes.commun.action) { traiter() }
        .alert("GPX", isPresented: Binding { message != nil } set: { if !$0 { message = nil } }) { Button("OK") {} } message: { Text(message ?? "") }
        .alert("Enregistrement impossible", isPresented: Binding { magasin.erreurEcriture != nil } set: { if !$0 { magasin.erreurEcriture = nil } }) { Button("OK") {} } message: { Text(magasin.erreurEcriture ?? "") }
        .confirmationDialog("Une séance est déjà en cours", isPresented: Binding { routeur.enAttente != nil } set: { if !$0 { routeur.enAttente = nil } }, titleVisibility: .visible) {
            Button("Reprendre la séance en cours") { routeur.enAttente = nil; routeur.seanceOuverte = true }
            Button("L’abandonner et commencer", role: .destructive) {
                let d = routeur.enAttente
                routeur.enAttente = nil
                if magasin.active?.genre == .musculation { outils?.pilote.abandonner() } else { outils?.meneur.abandonner() }
                d?.lancer()
                routeur.seanceOuverte = true
            }
        }
    }

    private var onglets: some View {
        TabView(selection: Bindable(routeur).onglet) {
            Tab("Aujourd’hui", systemImage: "sun.max.fill", value: Onglet.aujourdhui) { NavigationStack { AujourdhuiView() } }
            Tab("Programmes", systemImage: "list.bullet.rectangle.fill", value: Onglet.programmes) { NavigationStack { ProgrammesView() } }
            Tab("Démarrer", systemImage: "play.circle.fill", value: Onglet.demarrer) { NavigationStack { DemarrerView() } }
            Tab("Exercices", systemImage: "dumbbell.fill", value: Onglet.exercices) { NavigationStack { BibliothequeView() } }
            Tab("Progrès", systemImage: "chart.line.uptrend.xyaxis", value: Onglet.progres) { NavigationStack { ProgresView() } }
        }
        .fullScreenCover(isPresented: Binding { !magasin.reglages.accueilFait } set: { _ in }) {
            PremierLancement().environment(magasin).environment(routeur).tint(Teinte.flamboyant)
        }
    }

    private func preparer() {
        guard outils == nil else { return }
        let p = Pilote(magasin)
        let c = Capteurs(magasin.emplacement.preferences), e = Meneur(magasin, c)
        if magasin.active == nil { Direct.arreter() } else if magasin.active?.genre == .musculation { p.reprendre() } else { e.reprendre() }
        outils = Outils(pilote: p, meneur: e, capteurs: c)
        magasin.actualiserWidget()
        traiter()
    }
    /// Raccourcis Siri : une séance déjà en cours est rouverte, jamais remplacée sans confirmation.
    private func traiter() {
        guard let o = outils, let a = Demandes.commun.action, magasin.reglages.accueilFait else { return }
        Demandes.commun.action = nil
        if magasin.active != nil { routeur.seanceOuverte = true; return }
        switch a {
        case .reprendre: break
        case .seanceDuJour:
            if let p = magasin.prochaine, let j = magasin.jour(p.ref) { Lanceur.lancer(j, ref: p.ref, magasin, o.pilote, o.meneur, routeur) } else { routeur.onglet = .demarrer }
        case .course: routeur.demarrer(magasin) { o.meneur.demarrer(Seance(genre: .exterieur, titre: Activite.course.nom, cardio: ResumeCardio(activite: .course)), activite: .course) }
        case .minuteur(let g): routeur.demarrer(magasin) { o.meneur.demarrer(Seance(genre: .intervalles, titre: g.nom, lieuID: magasin.lieu?.id), plan: .minuteur(g, .defaut(g))) }
        }
    }
    private func ouvrir(_ hote: String) {
        switch hote {
        case "seance": if magasin.active != nil { routeur.seanceOuverte = true }
        case "demarrer": routeur.onglet = .demarrer
        case "progres": routeur.onglet = .progres
        default: routeur.onglet = .aujourdhui
        }
    }
}

/// Écran plein adapté à la séance en cours.
struct EcranSeance: View {
    @Environment(Magasin.self) private var magasin
    /// Genre retenu à l'ouverture : le bilan s'affiche après la fin de la séance.
    @State private var genre: GenreSeance?
    var body: some View {
        Group {
            switch genre {
            case .musculation: SeanceView()
            case .exterieur: SortieView()
            case .machine, .intervalles, .mobilite: MinuteurView()
            case nil: Teinte.fond
            }
        }
        .onAppear { genre = magasin.active?.genre ?? .musculation }
        .environment(\.locale, Locale(identifier: "fr_FR"))
    }
}
