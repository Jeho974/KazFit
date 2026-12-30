import Foundation

/// Dates à écrire sous un graphique. La dernière reste assez loin du bord pour ne pas être coupée.
enum Reperes {
    static func jours(_ l: [Date], large: Bool = false) -> [Date] {
        guard let a = l.first, let b = l.last, b > a else { return Array(l.prefix(1)) }
        // Grands textes : deux repères seulement, sinon ils se touchent.
        let n = large ? 2 : 4, fin = large ? 0.6 : 0.82
        return (0..<n).map { a.addingTimeInterval(b.timeIntervalSince(a) * fin * Double($0) / Double(n - 1)) }
    }
    static func mois(_ l: [Date]) -> [Date] {
        guard let a = l.first, let b = l.last else { return [] }
        let c = Calendar.current
        var r: [Date] = [], d = c.dateInterval(of: .month, for: a)?.end ?? b
        while d < b.addingTimeInterval(-7 * 86_400) { r.append(d); d = c.date(byAdding: .month, value: 1, to: d) ?? b }
        return r
    }
}
