import AVFoundation
import UIKit

/// Sons, voix et vibrations. La musique des autres apps n'est jamais coupée : elle baisse pendant une annonce, puis remonte.
final class Sons {
    static let commun = Sons()
    nonisolated enum Bip: Hashable, Sendable { case decompte, depart, fin, repos }

    private var sonsActifs = true
    private var voixActive = true
    private var vibrationsActives = true
    private let sortie = SortieAudio()

    private init() {}

    func regler(sons: Bool, voix v: Bool, vibrations: Bool) { sonsActifs = sons; voixActive = v; vibrationsActives = vibrations }

    func bip(_ b: Bip) {
        if vibrationsActives {
            switch b {
            case .decompte: UIImpactFeedbackGenerator(style: .light).impactOccurred()
            case .depart, .fin: UINotificationFeedbackGenerator().notificationOccurred(.success)
            case .repos: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            }
        }
        if sonsActifs { sortie.bip(b) }
    }
    func dire(_ texte: String, interrompre: Bool = false) { if voixActive { sortie.dire(texte, interrompre: interrompre) } }
    func taire() { sortie.taire() }
    func vibrer() { if vibrationsActives { UIImpactFeedbackGenerator(style: .medium).impactOccurred() } }
    /// Garde l'app active écran verrouillé pendant un minuteur ou une sortie, pour que les annonces partent à l'heure.
    func tenir(_ actif: Bool) { sortie.tenir(actif) }
}

/// Activer ou libérer la session audio attend le système, parfois longtemps : tout se fait sur une file à part, dans l'ordre des appels.
/// Les variables ne sont touchées que sur `file`, d'où `@unchecked Sendable`.
nonisolated private final class SortieAudio: NSObject, @unchecked Sendable {
    private let file = DispatchQueue(label: "fr.jeho974.kazfit.audio", qos: .userInitiated)
    private var joueurs: [Sons.Bip: AVAudioPlayer] = [:]
    private var silence: AVAudioPlayer?
    private var tenu = false
    /// Change à chaque nouveau son : une libération prévue avant devient sans effet.
    private var tour = 0
    private var voixFrancaise: AVSpeechSynthesisVoice?
    private var synthese: AVSpeechSynthesizer?
    /// Créée au premier usage, sur `file`.
    private var voix: AVSpeechSynthesizer {
        if let synthese { return synthese }
        let v = AVSpeechSynthesizer()
        v.delegate = self
        v.usesApplicationAudioSession = true
        synthese = v
        return v
    }

    override init() {
        super.init()
        // Lister les voix peut prendre plusieurs secondes : hors de la file, pour ne pas retarder un bip.
        Task.detached(priority: .utility) { [self] in
            let id = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "fr-FR" }.max { $0.quality.rawValue < $1.quality.rawValue }?.identifier
            file.async { [self] in voixFrancaise = id.flatMap { AVSpeechSynthesisVoice(identifier: $0) } }
        }
    }

    func bip(_ b: Sons.Bip) {
        file.async { [self] in
            if joueurs[b] == nil {
                let notes: [(Double, Double)] = switch b {
                case .decompte: [(880, 0.09)]
                case .depart: [(1320, 0.35)]
                case .fin: [(880, 0.14), (1175, 0.14), (1568, 0.32)]
                case .repos: [(660, 0.28)]
                }
                joueurs[b] = try? AVAudioPlayer(data: Self.onde(notes))
            }
            baisserLesAutres()
            joueurs[b]?.currentTime = 0
            joueurs[b]?.play()
            relacherApres(b == .fin ? 0.9 : 0.6)
        }
    }

    func dire(_ texte: String, interrompre: Bool) {
        file.async { [self] in
            if interrompre { _ = synthese?.stopSpeaking(at: .immediate) }
            let u = AVSpeechUtterance(string: texte)
            u.voice = voixFrancaise ?? AVSpeechSynthesisVoice(language: "fr-FR")
            u.rate = 0.5
            baisserLesAutres()
            voix.speak(u)
        }
    }
    func taire() { file.async { [self] in _ = synthese?.stopSpeaking(at: .immediate) } }

    func tenir(_ actif: Bool) {
        file.async { [self] in
            guard actif != tenu else { return }
            tenu = actif
            if actif {
                tour += 1
                melanger()
            } else {
                silence?.stop()
                relacherApres(0.1)
            }
        }
    }

    /// Un son muet tient la session ouverte sans toucher à la musique des autres apps.
    private func melanger() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, options: [.mixWithOthers])
        try? s.setActive(true)
        if silence == nil {
            silence = try? AVAudioPlayer(data: Self.onde([(20, 2)], volume: 0))
            silence?.numberOfLoops = -1
        }
        silence?.play()
    }
    private func baisserLesAutres() {
        tour += 1
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? s.setActive(true)
    }
    private func relacherApres(_ d: Double) {
        tour += 1
        let prevu = tour
        file.asyncAfter(deadline: .now() + d) { [self] in
            guard prevu == tour, synthese?.isSpeaking != true else { return }
            if tenu { melanger() } else { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
        }
    }

    /// Fichier WAV mono 16 bits : des notes sinusoïdales aux bords adoucis.
    private static func onde(_ notes: [(Double, Double)], volume: Double = 0.8) -> Data {
        let hz = 44_100.0
        var e: [Int16] = []
        for (f, d) in notes {
            let n = Int(d * hz)
            for i in 0..<n {
                let bord = min(1, Double(min(i, n - i)) / (0.008 * hz))
                e.append(Int16(sin(2 * .pi * f * Double(i) / hz) * bord * volume * 32_000))
            }
        }
        var d = Data()
        func u32(_ v: Int) { withUnsafeBytes(of: UInt32(v).littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: Int) { withUnsafeBytes(of: UInt16(v).littleEndian) { d.append(contentsOf: $0) } }
        d.append(contentsOf: Array("RIFF".utf8)); u32(36 + e.count * 2); d.append(contentsOf: Array("WAVEfmt ".utf8))
        u32(16); u16(1); u16(1); u32(Int(hz)); u32(Int(hz) * 2); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(e.count * 2)
        e.withUnsafeBytes { d.append(contentsOf: $0) }
        return d
    }
}

nonisolated extension SortieAudio: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { file.async { [self] in relacherApres(0.2) } }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) { file.async { [self] in relacherApres(0.2) } }
}
