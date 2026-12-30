import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

final class LecteurGPX: NSObject, XMLParserDelegate {
    var points: [PointGPS] = []
    var nom: String?
    var type: String?
    var dates = 0
    private var texte = ""
    private var courant: PointGPS?
    private var troncon = -1

    func lire(_ d: Data) -> Bool {
        let p = XMLParser(data: d)
        p.shouldResolveExternalEntities = false
        p.delegate = self
        return p.parse()
    }
    func parser(_ parser: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String]) {
        texte = ""
        if e == "trkseg" || e == "rte" { troncon += 1 }
        if e == "trkpt" || e == "rtept", let la = a["lat"].flatMap(Double.init), let lo = a["lon"].flatMap(Double.init), abs(la) <= 90, abs(lo) <= 180 {
            courant = PointGPS(t: Date(timeIntervalSince1970: Double(points.count)), lat: la, lon: lo, troncon: max(0, troncon))
        }
    }
    func parser(_ parser: XMLParser, foundCharacters s: String) { texte += s }
    func parser(_ parser: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName: String?) {
        let v = texte.trimmingCharacters(in: .whitespacesAndNewlines)
        switch e {
        case "ele": courant?.alt = Double(v)
        case "time": if courant != nil, let d = GPX.date(v) { courant?.t = d; dates += 1 }
        case "name": if nom == nil, courant == nil, !v.isEmpty { nom = v }
        case "type": if type == nil { type = v }
        case "trkpt", "rtept": if let c = courant { points.append(c) }; courant = nil
        default: break
        }
    }
}
