import AVFoundation
import UIKit

/// Sons, voix et vibrations. La musique des autres apps n'est jamais coupée : elle baisse pendant une annonce, puis remonte.
final class Sons: NSObject {
    static let commun = Sons()
    enum Bip { case decompte, depart, fin, repos }

    var sonsActifs = true
    var voixActive = true
    var vibrationsActives = true

    private var joueurs: [Bip: AVAudioPlayer] = [:]
    private var silence: AVAudioPlayer?
    private let voix = AVSpeechSynthesizer()
    private var tenu = false
    private var relache: Task<Void, Never>?
    private var voixFrancaise: AVSpeechSynthesisVoice?

    private override init() {
        super.init()
        voix.delegate = self
        voix.usesApplicationAudioSession = true
        // Lister les voix peut prendre plusieurs secondes : jamais sur le fil de l'interface.
        Task.detached(priority: .utility) {
            let id = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "fr-FR" }.max { $0.quality.rawValue < $1.quality.rawValue }?.identifier
            await MainActor.run { Sons.commun.voixFrancaise = id.flatMap { AVSpeechSynthesisVoice(identifier: $0) } }
        }
    }

    func regler(sons: Bool, voix v: Bool, vibrations: Bool) { sonsActifs = sons; voixActive = v; vibrationsActives = vibrations }

    func bip(_ b: Bip) {
        if vibrationsActives {
            switch b {
            case .decompte: UIImpactFeedbackGenerator(style: .light).impactOccurred()
            case .depart, .fin: UINotificationFeedbackGenerator().notificationOccurred(.success)
            case .repos: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            }
        }
        guard sonsActifs else { return }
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

    func dire(_ texte: String, interrompre: Bool = false) {
        guard voixActive else { return }
        if interrompre { voix.stopSpeaking(at: .immediate) }
        let u = AVSpeechUtterance(string: texte)
        u.voice = voixFrancaise ?? AVSpeechSynthesisVoice(language: "fr-FR")
        u.rate = 0.5
        baisserLesAutres()
        voix.speak(u)
    }
    func taire() { voix.stopSpeaking(at: .immediate) }

    func vibrer() { if vibrationsActives { UIImpactFeedbackGenerator(style: .medium).impactOccurred() } }

    /// Garde l'app active écran verrouillé pendant un minuteur ou une sortie, pour que les annonces partent à l'heure.
    func tenir(_ actif: Bool) {
        guard actif != tenu else { return }
        tenu = actif
        if actif {
            relache?.cancel()
            try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
            if silence == nil {
                silence = try? AVAudioPlayer(data: Self.onde([(20, 2)], volume: 0))
                silence?.numberOfLoops = -1
            }
            silence?.play()
        } else {
            silence?.stop()
            relacherApres(0.1)
        }
    }

    private func baisserLesAutres() {
        relache?.cancel()
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? s.setActive(true)
    }

    private func relacherApres(_ d: Double) {
        relache?.cancel()
        relache = Task { [weak self] in
            try? await Task.sleep(for: .seconds(d))
            guard let self, !Task.isCancelled, !self.voix.isSpeaking else { return }
            let s = AVAudioSession.sharedInstance()
            if self.tenu {
                try? s.setCategory(.playback, options: [.mixWithOthers])
                try? s.setActive(true)
                self.silence?.play()
            } else { try? s.setActive(false, options: .notifyOthersOnDeactivation) }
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

extension Sons: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { Task { @MainActor in Sons.commun.relacherApres(0.2) } }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) { Task { @MainActor in Sons.commun.relacherApres(0.2) } }
}
