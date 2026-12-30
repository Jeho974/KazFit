import KazFitCore
import SwiftUI

/// Tracés originaux, produits par Tools/dessins.
struct Dessins: Decodable {
    struct Objet: Decodable { var type: String; var v: [Double] }
    struct Pose: Decodable {
        var h: [Double], t: Double, p: [Double]
        var m: [Double]?, e: [Double]?, o: [Double]?, m2: [Double]?, p2: [Double]?, o2: [Double]?
    }
    struct Mouvement: Decodable { var coude: Double, genou: Double, angles: Bool, objets: [Objet], a: Pose, b: Pose }
    var silhouette: [[[Double]]]
    var face: [String: [[[Double]]]]
    var dos: [String: [[[Double]]]]
    var poses: [String: Mouvement]

    static let tous: Dessins? = Bundle.main.url(forResource: "dessins", withExtension: "json")
        .flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Dessins.self, from: $0) }
}

/// Courbe lissée passant par tous les points (Catmull-Rom).
nonisolated struct Courbe: Shape {
    var points: [[Double]]
    var ouverte = false
    var miroir = false
    func path(in r: CGRect) -> Path {
        let n = points.count, k = r.height / 200
        guard n > 2 else { return Path() }
        func g(_ i: Int) -> CGPoint {
            let p = points[ouverte ? max(0, min(n - 1, i)) : (i + n) % n]
            return CGPoint(x: r.midX + (miroir ? -1 : 1) * p[0] * k, y: r.minY + p[1] * k)
        }
        var c = Path()
        c.move(to: g(0))
        for i in 0..<(ouverte ? n - 1 : n) {
            let a = g(i - 1), b = g(i), e = g(i + 1), f = g(i + 2)
            c.addCurve(to: e, control1: CGPoint(x: b.x + (e.x - a.x) / 6, y: b.y + (e.y - a.y) / 6),
                       control2: CGPoint(x: e.x - (f.x - b.x) / 6, y: e.y - (f.y - b.y) / 6))
        }
        if ouverte {
            c.addLine(to: CGPoint(x: r.midX, y: g(n - 1).y))
            c.addLine(to: CGPoint(x: r.midX, y: g(0).y))
        }
        c.closeSubpath()
        return c
    }
}

/// Carte musculaire de face et de dos.
struct CarteMusculaire: View {
    /// Intensité de 0 à 1 par muscle. Les muscles absents restent neutres.
    var intensites: [Muscle: Double]
    var teinte = Teinte.flamboyant
    var hauteur: CGFloat = 220
    var description: String

    init(intensites: [Muscle: Double], teinte: Color = Teinte.flamboyant, hauteur: CGFloat = 220, description: String) {
        self.intensites = intensites; self.teinte = teinte; self.hauteur = hauteur; self.description = description
    }
    init(_ e: Exercice, hauteur: CGFloat = 220) {
        var i: [Muscle: Double] = [:]
        for m in e.secondaires { i[m] = 0.35 }
        for m in e.muscles { i[m] = 1 }
        var d = "Muscles principaux : " + e.muscles.map(\.nom).joined(separator: ", ")
        if !e.secondaires.isEmpty { d += ". Secondaires : " + e.secondaires.map(\.nom).joined(separator: ", ") }
        self.init(intensites: i, hauteur: hauteur, description: d)
    }

    var body: some View {
        HStack(spacing: hauteur * 0.08) {
            if let d = Dessins.tous { corps(d, d.face, "Face"); corps(d, d.dos, "Dos") }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(description)
        .accessibilityAddTraits(.isImage)
    }

    private func corps(_ d: Dessins, _ muscles: [String: [[[Double]]]], _ nom: String) -> some View {
        VStack(spacing: 4) {
            Canvas { ctx, taille in
                let r = CGRect(origin: .zero, size: taille)
                for s in d.silhouette { for m in [false, true] { ctx.fill(Courbe(points: s, ouverte: true, miroir: m).path(in: r), with: .color(Teinte.creux)) } }
                for (cle, formes) in muscles {
                    let v = Muscle(rawValue: cle).flatMap { intensites[$0] } ?? 0
                    for f in formes {
                        for m in [false, true] {
                            let p = Courbe(points: f, miroir: m).path(in: r)
                            ctx.fill(p, with: .color(Teinte.trait))
                            if v > 0 { ctx.fill(p, with: .color(teinte.opacity(0.25 + 0.75 * min(1, v)))) }
                        }
                    }
                }
            }
            .frame(width: hauteur * 0.34, height: hauteur)
            Text(nom).font(.caption).foregroundStyle(Teinte.encreDouce)
        }
    }
}

/// Silhouette articulée passant du départ à l'arrivée. Figée sur les deux positions si les animations sont réduites.
struct AnimationExercice: View {
    let nom: String
    @Environment(\.accessibilityReduceMotion) private var reduire
    @State private var lecture = true

    static func existe(_ n: String?) -> Bool { n.flatMap { Dessins.tous?.poses[$0] } != nil }

    var body: some View {
        if let m = Dessins.tous?.poses[nom] {
            Group {
                if reduire || !lecture {
                    HStack { figure(m, 0, "Départ"); figure(m, 1, "Arrivée") }
                } else {
                    TimelineView(.animation(minimumInterval: 1.0 / 30)) { c in
                        // Descente et montée en 1,4 s chacune, avec un temps d'arrêt aux deux positions.
                        let t = c.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3.6)
                        let x = t < 0.4 ? 0 : (t < 1.8 ? (t - 0.4) / 1.4 : (t < 2.2 ? 1 : 1 - (t - 2.2) / 1.4))
                        figure(m, x * x * (3 - 2 * x), nil)
                    }
                }
            }
            .frame(height: 210)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .bottomTrailing) {
                if !reduire {
                    Button { lecture.toggle() } label: { Image(systemName: lecture ? "pause.fill" : "play.fill").frame(width: 44, height: 44).foregroundStyle(Teinte.encreDouce) }
                        .accessibilityLabel(lecture ? "Montrer les deux positions" : "Animer")
                }
            }
            .accessibilityElement(children: .contain)
        }
    }

    private func figure(_ m: Dessins.Mouvement, _ x: Double, _ legende: String?) -> some View {
        VStack(spacing: 2) {
            Canvas { ctx, taille in Squelette(m, x).dessiner(ctx, taille) }.accessibilityLabel(legende.map { "Position : \($0.lowercased())" } ?? "Animation du mouvement")
            if let legende { Text(legende).font(.caption).foregroundStyle(Teinte.encreDouce) }
        }
    }
}

/// Articulations calculées par cinématique inverse : les mains restent sur la barre et les pieds au sol.
struct Squelette {
    private typealias P = CGPoint
    private static let torse = 50.0, bras = 28.0, avant = 26.0, cuisse = 42.0, tibia = 41.5
    private var h = P.zero, ep = P.zero, c = P.zero, m = P.zero, g = P.zero, p = P.zero, o = P.zero
    private var c2 = P.zero, m2 = P.zero, g2 = P.zero, p2 = P.zero, o2 = P.zero
    private var t = 0.0
    private var objets: [Dessins.Objet]

    init(_ v: Dessins.Mouvement, _ x: Double) {
        objets = v.objets
        let a = Self.poser(v.a, v), b = Self.poser(v.b, v)
        func l(_ u: P, _ w: P) -> P { P(x: u.x + (w.x - u.x) * x, y: u.y + (w.y - u.y) * x) }
        if v.angles {
            // Par les angles : le coude ou le genou reste fixe pendant l'arc.
            func arc(_ r0: P, _ r1: P, _ o0: P, _ o1: P, _ origine: P, _ longueur: Double) -> P {
                let u = atan2(r0.y - o0.y, r0.x - o0.x), w = atan2(r1.y - o1.y, r1.x - o1.x)
                var d = w - u
                if d > .pi { d -= 2 * .pi } else if d < -.pi { d += 2 * .pi }
                return P(x: origine.x + longueur * cos(u + d * x), y: origine.y + longueur * sin(u + d * x))
            }
            h = l(a.h, b.h)
            t = a.t + (b.t - a.t) * x
            ep = P(x: h.x + Self.torse * cos(t * .pi / 180), y: h.y + Self.torse * sin(t * .pi / 180))
            c = arc(a.c, b.c, a.ep, b.ep, ep, Self.bras); m = arc(a.m, b.m, a.c, b.c, c, Self.avant)
            g = arc(a.g, b.g, a.h, b.h, h, Self.cuisse); p = arc(a.p, b.p, a.g, b.g, g, Self.tibia)
            o = arc(a.o, b.o, a.p, b.p, p, hypot(a.o.x - a.p.x, a.o.y - a.p.y))
            (c2, m2, g2, p2, o2) = (c, m, g, p, o)
        } else {
            func q(_ u: [Double]?, _ w: [Double]?) -> [Double]? { u.flatMap { u in w.map { w in zip(u, w).map { $0 + ($1 - $0) * x } } } }
            self = Self.poser(Dessins.Pose(h: q(v.a.h, v.b.h) ?? [0, 0], t: v.a.t + (v.b.t - v.a.t) * x, p: q(v.a.p, v.b.p) ?? [0, 0],
                                          m: q(v.a.m, v.b.m), e: q(v.a.e, v.b.e), o: q(v.a.o, v.b.o), m2: q(v.a.m2, v.b.m2), p2: q(v.a.p2, v.b.p2), o2: q(v.a.o2, v.b.o2)), v)
        }
    }
    private init(objets: [Dessins.Objet]) { self.objets = objets }

    private static func ik(_ a: P, _ b: P, _ l1: Double, _ l2: Double, _ sens: Double) -> (P, P) {
        let dx = b.x - a.x, dy = b.y - a.y, d = max(0.01, hypot(dx, dy))
        let k = max(min(d, l1 + l2 - 0.05), abs(l1 - l2) + 0.05)
        let r = acos(max(-1, min(1, (l1 * l1 + k * k - l2 * l2) / (2 * l1 * k)))) * sens, base = atan2(dy, dx)
        return (P(x: a.x + l1 * cos(base + r), y: a.y + l1 * sin(base + r)), P(x: a.x + dx / d * k, y: a.y + dy / d * k))
    }
    private static func poser(_ q: Dessins.Pose, _ v: Dessins.Mouvement) -> Squelette {
        func pt(_ l: [Double]) -> P { P(x: l[0], y: l[1]) }
        var s = Squelette(objets: v.objets)
        s.h = pt(q.h); s.t = q.t
        s.ep = P(x: s.h.x + torse * cos(q.t * .pi / 180), y: s.h.y + torse * sin(q.t * .pi / 180))
        let main = q.e.map { P(x: s.ep.x + $0[0], y: s.ep.y + $0[1]) } ?? pt(q.m ?? [s.ep.x, s.ep.y - 50])
        (s.c, s.m) = ik(s.ep, main, bras, avant, -v.coude)
        (s.g, s.p) = ik(s.h, pt(q.p), cuisse, tibia, v.genou)
        s.o = pt(q.o ?? [q.p[0] + 13, q.p[1] - 3])
        (s.c2, s.m2) = q.m2.map { ik(s.ep, pt($0), bras, avant, -v.coude) } ?? (s.c, s.m)
        (s.g2, s.p2) = q.p2.map { ik(s.h, pt($0), cuisse, tibia, v.genou) } ?? (s.g, s.p)
        s.o2 = q.o2.map(pt) ?? q.p2.map { P(x: $0[0] + 13, y: $0[1] - 3) } ?? s.o
        return s
    }

    func dessiner(_ ctx: GraphicsContext, _ taille: CGSize) {
        let k = min(taille.width / 235, taille.height / 215)
        let dx = (taille.width - 235 * k) / 2 + 15 * k, sol = taille.height - 8 * k
        func e(_ q: P) -> P { P(x: dx + q.x * k, y: sol - q.y * k) }
        func trait(_ a: P, _ b: P, _ l: Double, _ c: Color) {
            var p = Path(); p.move(to: e(a)); p.addLine(to: e(b))
            ctx.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: l * k, lineCap: .round))
        }
        func rond(_ a: P, _ r: Double, _ c: Color, anneau: Double? = nil) {
            let q = e(a), f = Path(ellipseIn: CGRect(x: q.x - r * k, y: q.y - r * k, width: 2 * r * k, height: 2 * r * k))
            if let anneau { ctx.stroke(f, with: .color(c), lineWidth: anneau * k) } else { ctx.fill(f, with: .color(c)) }
        }
        func pt(_ x: Double, _ y: Double) -> P { P(x: x, y: y) }
        let corps = Teinte.encre, loin = Teinte.encreDouce.opacity(0.55), decor = Teinte.encreDouce, objet = Teinte.flamboyant

        for ob in objets {
            let v = ob.v + [0, 0, 0]
            switch ob.type {
            case "banc":
                trait(pt(v[0], v[2] - 3), pt(v[1], v[2] - 3), 6, decor)
                for x in [v[0] + 8, v[1] - 8] { trait(pt(x, v[2] - 3), pt(x, 0), 4, decor) }
            case "siege":
                trait(pt(v[0] - 14, v[1]), pt(v[0] + 18, v[1]), 6, decor)
                trait(pt(v[0] - 16, v[1] + 4), pt(v[0] - 19, v[1] + 58), 6, decor)
                trait(pt(v[0], v[1]), pt(v[0], 0), 4, decor)
            case "dossier":
                trait(pt(v[0] + 8, v[1] - 4), pt(v[0] - 44, v[1] + 48), 7, decor)
                trait(pt(v[0] - 10, v[1]), pt(v[0] - 10, 0), 4, decor)
            case "mur": trait(pt(v[0] - 6, 0), pt(v[0] - 6, 150), 6, decor)
            case "rail": trait(pt(v[0], v[2]), pt(v[1], v[2]), 4, decor)
            case "appui": trait(pt(v[0], v[1] - 12), pt(v[0] + 4, v[1] + 18), 5, decor)
            case "cable": trait(pt(v[0], v[1]), m, 1.5, decor); rond(pt(v[0], v[1]), 5, decor)
            case "fixe": if v[2] > 0 { trait(pt(v[0], v[1]), pt(v[0], 0), 5, decor) }
            default: break
            }
        }
        trait(pt(-10, -3), pt(210, -3), 2, Teinte.trait)
        // Côté éloigné, puis côté proche.
        trait(ep, c2, 9, loin); trait(c2, m2, 8, loin)
        trait(h, g2, 13, loin); trait(g2, p2, 10, loin); trait(p2, o2, 7, loin)
        trait(h, ep, 17, corps); trait(h, g, 14, corps); trait(g, p, 10, corps); trait(p, o, 7, corps)
        rond(pt(ep.x + 18 * cos(t * .pi / 180), ep.y + 18 * sin(t * .pi / 180)), 10, corps)
        trait(ep, c, 11.5, Teinte.surface); trait(c, m, 10.5, Teinte.surface)
        trait(ep, c, 9, corps); trait(c, m, 8, corps)

        for ob in objets {
            let v = ob.v + [0, 0, 0]
            switch ob.type {
            case "barre": rond(m, v[0], objet, anneau: 4); rond(m, 3, objet)
            case "barreDos": let q = pt(ep.x - 4, ep.y + 2); rond(q, 17, objet, anneau: 4); rond(q, 3, objet)
            case "barreHanche": let q = pt(h.x - 2, h.y + 13); rond(q, 17, objet, anneau: 4); rond(q, 3, objet)
            case "haltere":
                trait(pt(m.x - 9, m.y), pt(m.x + 9, m.y), 4, objet)
                for x in [m.x - 9, m.x + 9] { trait(pt(x, m.y - 5), pt(x, m.y + 5), 6, objet) }
            case "kettlebell":
                let a = atan2(m.y - c.y, m.x - c.x)
                rond(pt(m.x + 13 * cos(a), m.y + 13 * sin(a)), 9, objet); rond(m, 4, objet, anneau: 3)
            case "poignee": trait(pt(m.x, m.y - 8), pt(m.x, m.y + 8), 5, objet)
            case "boudin": rond(pt(p.x + (o.x - p.x) * 0.3, p.y + (o.y - p.y) * 0.5 + 3), 5, objet)
            case "plateau":
                let u = pt(o.x - p.x, o.y - p.y), q = pt(p.x + 5, p.y + 5)
                trait(pt(q.x - u.x * 0.6, q.y - u.y * 0.6), pt(q.x + u.x * 1.5, q.y + u.y * 1.5), 6, objet)
            case "roue": rond(m, 10, objet, anneau: 4)
            case "fixe": rond(pt(v[0], v[1]), 7, objet, anneau: 4)
            default: break
            }
        }
    }
}
