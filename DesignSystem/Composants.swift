import SwiftUI

// MARK: Boutons

/// Action principale d'un écran : pleine largeur, en bas, une seule par écran.
struct StylePrincipal: ButtonStyle {
    var teinte = Teinte.flamboyant
    var texte = Teinte.surFlamboyant
    @Environment(\.isEnabled) private var actif
    func makeBody(configuration c: Configuration) -> some View {
        c.label
            .font(.system(.headline, weight: .bold))
            .multilineTextAlignment(.center)
            .foregroundStyle(actif ? texte : Teinte.encreDouce)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 12)
            .background(actif ? teinte : Teinte.creux, in: .rect(cornerRadius: 16))
            .opacity(c.isPressed ? 0.8 : 1)
            .contentShape(.rect)
    }
}

struct StyleSecondaire: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label
            .font(.system(.body, weight: .semibold))
            .multilineTextAlignment(.center)
            .foregroundStyle(Teinte.encre)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, 12)
            .background(Teinte.creux, in: .rect(cornerRadius: 14))
            .opacity(c.isPressed ? 0.7 : 1)
            .contentShape(.rect)
    }
}

extension ButtonStyle where Self == StylePrincipal {
    static var principal: StylePrincipal { StylePrincipal() }
    static var lagon: StylePrincipal { StylePrincipal(teinte: Teinte.lagon, texte: Teinte.surLagon) }
}
extension ButtonStyle where Self == StyleSecondaire {
    static var secondaire: StyleSecondaire { StyleSecondaire() }
}

// MARK: Tailles adaptables

private struct ChiffreAdaptable: ViewModifier {
    @ScaledMetric private var taille: CGFloat
    init(_ t: CGFloat) { _taille = ScaledMetric(wrappedValue: t, relativeTo: .title) }
    func body(content: Content) -> some View { content.font(.chiffre(taille)) }
}
private struct ColonneIcone: ViewModifier {
    @ScaledMetric private var largeur: CGFloat
    init(_ l: CGFloat) { _largeur = ScaledMetric(wrappedValue: l) }
    func body(content: Content) -> some View { content.frame(width: largeur) }
}
extension View {
    /// Grand chiffre qui suit la taille de texte choisie dans iOS.
    func chiffreAdaptable(_ taille: CGFloat) -> some View { modifier(ChiffreAdaptable(taille)) }
    /// Colonne d'icônes alignée, qui s'élargit avec le texte.
    func colonneIcone(_ largeur: CGFloat = 30) -> some View { modifier(ColonneIcone(largeur)) }
}

// MARK: Fond et blocs

extension View {
    /// Fond commun aux listes et aux écrans défilants.
    func fondKaz() -> some View { scrollContentBackground(.hidden).background(Teinte.fond) }
    /// Surface posée sur le fond, à réserver aux éléments qui forment un tout.
    func bloc(_ marge: CGFloat = 16) -> some View {
        padding(marge).frame(maxWidth: .infinity, alignment: .leading).background(Teinte.surface, in: .rect(cornerRadius: 18))
    }
    /// Barre d'action fixée en bas, au-dessus de la barre d'onglets, sans masquer le contenu.
    func actionEnBas<A: View>(@ViewBuilder _ a: () -> A) -> some View {
        let contenu = a()
        return safeAreaInset(edge: .bottom, spacing: 0) {
            // Une pile : sans elle, deux boutons se superposeraient.
            VStack(spacing: 6) { contenu }.padding(.horizontal, 16).padding(.vertical, 10).frame(maxWidth: .infinity).background(Teinte.fond)
        }
    }
}

// MARK: Lambrequin

/// Pendant de la frise : un carré terminé en pointe, comme les lambrequins des kaz créoles.
nonisolated struct Pendant: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let epaule = r.minY + r.height * 0.5, x = r.midX
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: epaule))
        p.addQuadCurve(to: CGPoint(x: x + r.width * 0.14, y: r.maxY - r.height * 0.12), control: CGPoint(x: r.maxX, y: r.maxY - r.height * 0.18))
        p.addLine(to: CGPoint(x: x, y: r.maxY))
        p.addLine(to: CGPoint(x: x - r.width * 0.14, y: r.maxY - r.height * 0.12))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: epaule), control: CGPoint(x: r.minX, y: r.maxY - r.height * 0.18))
        p.closeSubpath()
        return p
    }
}

/// La semaine en sept pendants. Une coche double la couleur pour les jours faits.
struct Lambrequin: View {
    struct Jour: Identifiable {
        var id: Int
        var lettre: String
        var nom: String
        var fait: Bool
        var prevu: Bool
        var aujourdhui: Bool
    }
    var jours: [Jour]
    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Teinte.trait).frame(height: 3)
            HStack(spacing: 5) {
                ForEach(jours) { j in
                    Pendant()
                        .fill(j.fait ? Teinte.flamboyant : Teinte.creux)
                        .overlay { if j.aujourdhui { Pendant().stroke(Teinte.encre, lineWidth: 2) } }
                        .overlay(alignment: .top) {
                            VStack(spacing: 5) {
                                Text(j.lettre).font(.system(size: 15, weight: .bold)).foregroundStyle(j.fait ? Teinte.surFlamboyant : Teinte.encre)
                                if j.fait { Image(systemName: "checkmark").font(.system(size: 14, weight: .heavy)).foregroundStyle(Teinte.surFlamboyant) }
                                else if j.prevu { Circle().stroke(Teinte.encreDouce, lineWidth: 2).frame(width: 9, height: 9) }
                            }
                            .padding(.top, 8)
                        }
                        .frame(height: 68)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Votre semaine")
        .accessibilityValue(jours.map { "\($0.nom) : \($0.fait ? "séance faite" : ($0.prevu ? "séance prévue" : "repos"))" }.joined(separator: ", "))
    }
}

// MARK: Chiffres

/// Une valeur et ce qu'elle mesure.
struct Valeur: View {
    var valeur: String
    var libelle: String
    var unite: String?
    @ScaledMetric private var taille: CGFloat
    init(_ valeur: String, _ libelle: String, unite: String? = nil, taille: CGFloat = 30) {
        self.valeur = valeur; self.libelle = libelle; self.unite = unite
        _taille = ScaledMetric(wrappedValue: taille, relativeTo: .title)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(valeur).font(.chiffre(taille)).foregroundStyle(Teinte.encre)
                if let unite { Text(unite).font(.system(.subheadline, weight: .semibold)).foregroundStyle(Teinte.encreDouce) }
            }
            .lineLimit(1).minimumScaleFactor(0.5).fixedSize(horizontal: false, vertical: true)
            Text(libelle).font(.footnote).foregroundStyle(Teinte.encreDouce)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(libelle)
        .accessibilityValue([valeur, unite].compactMap { $0 }.joined(separator: " "))
    }
}

/// Aligne des valeurs sur une ligne, ou les empile quand le texte est très grand.
struct RangeeValeurs<C: View>: View {
    @Environment(\.dynamicTypeSize) private var taille
    @ViewBuilder var contenu: C
    var body: some View {
        if taille.isAccessibilitySize { VStack(alignment: .leading, spacing: 12) { contenu } } else { HStack(alignment: .top, spacing: 12) { contenu } }
    }
}

// MARK: Pastilles

/// Place les vues à la suite et passe à la ligne quand il n'y a plus de place.
nonisolated struct Flux: Layout {
    var espace: CGFloat = 8
    private func placer(_ largeur: CGFloat, _ vues: Subviews) -> (points: [CGPoint], tailles: [CGSize], total: CGSize) {
        var x: CGFloat = 0, y: CGFloat = 0, haut: CGFloat = 0, large: CGFloat = 0
        var points: [CGPoint] = [], tailles: [CGSize] = []
        for v in vues {
            var t = v.sizeThatFits(.unspecified)
            if t.width > largeur { t = v.sizeThatFits(ProposedViewSize(width: largeur, height: nil)); t.width = min(t.width, largeur) }
            if x > 0, x + t.width > largeur { x = 0; y += haut + espace; haut = 0 }
            points.append(CGPoint(x: x, y: y))
            tailles.append(t)
            x += t.width + espace
            haut = max(haut, t.height)
            large = max(large, x - espace)
        }
        return (points, tailles, CGSize(width: large, height: y + haut))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        placer(proposal.width ?? .infinity, subviews).total
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let r = placer(b.width, subviews)
        for (i, v) in subviews.enumerated() {
            v.place(at: CGPoint(x: b.minX + r.points[i].x, y: b.minY + r.points[i].y), proposal: ProposedViewSize(r.tailles[i]))
        }
    }
}

/// Choix à bascule. La coche double la couleur.
struct Pastille: View {
    var titre: String
    var icone: String?
    var choisie: Bool
    var action: () -> Void
    init(_ titre: String, icone: String? = nil, choisie: Bool, action: @escaping () -> Void) {
        self.titre = titre; self.icone = icone; self.choisie = choisie; self.action = action
    }
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if choisie { Image(systemName: "checkmark").font(.system(.footnote, weight: .heavy)) } else if let icone { Image(systemName: icone).font(.footnote) }
                Text(titre).font(.system(.subheadline, weight: .semibold))
            }
            .foregroundStyle(choisie ? Teinte.fond : Teinte.encre)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .frame(minHeight: 44)
            .background(choisie ? Teinte.encre : Teinte.creux, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(choisie ? .isSelected : [])
    }
}

/// Plusieurs choix possibles dans un ensemble.
struct ChoixMultiple<T: Hashable>: View {
    var options: [T]
    @Binding var choix: Set<T>
    var nom: (T) -> String
    var body: some View {
        Flux {
            ForEach(options, id: \.self) { o in
                Pastille(nom(o), choisie: choix.contains(o)) { if choix.contains(o) { choix.remove(o) } else { choix.insert(o) } }
            }
        }
    }
}

// MARK: Compteur

/// Grand réglage − / + utilisable d'une main. Maintenir accélère.
struct Compteur: View {
    var titre: String
    var valeur: String
    var moins: () -> Void
    var plus: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            bouton("minus", "Diminuer", moins)
            VStack(spacing: 0) {
                Text(valeur).chiffreAdaptable(34).lineLimit(1).minimumScaleFactor(0.5).contentTransition(.numericText()).fixedSize(horizontal: false, vertical: true)
                Text(titre).font(.footnote).foregroundStyle(Teinte.encreDouce)
            }
            .frame(maxWidth: .infinity)
            bouton("plus", "Augmenter", plus)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(titre)
        .accessibilityValue(valeur)
        .accessibilityAdjustableAction { $0 == .increment ? plus() : moins() }
    }
    private func bouton(_ i: String, _ nom: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Image(systemName: i).font(.system(size: 20, weight: .bold)).foregroundStyle(Teinte.encre)
                .frame(width: 58, height: 54).background(Teinte.creux, in: .rect(cornerRadius: 14)).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(nom)
    }
}

// MARK: États

struct EtatVide<A: View>: View {
    var titre: String
    var icone: String
    var texte: String
    @ViewBuilder var actions: A
    var body: some View {
        ContentUnavailableView { Label(titre, systemImage: icone) } description: { Text(texte) } actions: { actions }
    }
}
extension EtatVide where A == EmptyView {
    init(_ titre: String, icone: String, _ texte: String) { self.init(titre: titre, icone: icone, texte: texte) { EmptyView() } }
}

/// Remarque courte avec une icône : conseil, alerte ou information.
struct Remarque: View {
    enum Genre { case info, alerte, record }
    var texte: String
    var genre: Genre = .info
    var body: some View {
        Label {
            Text(texte).font(.subheadline).foregroundStyle(Teinte.encre).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: genre == .info ? "info.circle.fill" : (genre == .alerte ? "exclamationmark.triangle.fill" : "trophy.fill"))
                .foregroundStyle(genre == .info ? Teinte.lagon : (genre == .alerte ? Teinte.alerte : Teinte.soleil))
        }
        .accessibilityElement(children: .combine)
    }
}
