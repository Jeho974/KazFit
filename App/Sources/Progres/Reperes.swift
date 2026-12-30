import Foundation

/// Dates à écrire sous un graphique. La dernière reste assez loin du bord pour ne pas être coupée.
enum Reperes {
    static func jours(_ l: [Date]) -> [Date] {
        guard let a = l.first, let b = l.last, b > a else { return Array(l.prefix(1)) }
        return (0..<4).map { a.addingTimeInterval(b.timeIntervalSince(a) * 0.82 * Double($0) / 3) }
    }
    static func mois(_ l: [Date]) -> [Date] {
        guard let a = l.first, let b = l.last else { return [] }
        let c = Calendar.current
        var r: [Date] = [], d = c.dateInterval(of: .month, for: a)?.end ?? b
        while d < b.addingTimeInterval(-7 * 86_400) { r.append(d); d = c.date(byAdding: .month, value: 1, to: d) ?? b }
        return r
    }
}
