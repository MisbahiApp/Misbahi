import AVFoundation
import UIKit
import UserNotifications

/// Goal sound, vibration, spoken words, and a notification when the phone is locked.
@MainActor
final class Announcer: NSObject {
    /// Called with true when the app starts making sound and false when it is done.
    var onSpeaking: ((Bool) -> Void)?

    /// Looking up voices can take seconds the first time, so it happens once, off the main thread.
    private enum Voices {
        static let english = AVSpeechSynthesisVoice(language: "en-US")
        static let arabic = AVSpeechSynthesisVoice(language: "ar-SA") ?? AVSpeechSynthesisVoice(language: "ar-001")
    }

    private lazy var synthesizer: AVSpeechSynthesizer = {
        let new = AVSpeechSynthesizer()
        new.delegate = self
        return new
    }()
    private var player: AVAudioPlayer?
    private var token = 0

    /// Call when a counting session opens, well before the first alert.
    func prepare() {
        Task.detached(priority: .utility) {
            _ = Voices.arabic
            _ = Voices.english
        }
    }

    func tick() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    /// Chime, vibration, then an optional short sentence.
    func alert(_ sentence: String?, inEnglish: Bool = false, notification: String) {
        playChime()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        if UIApplication.shared.applicationState != .active { notify(notification) }
        guard let sentence else { return }
        token += 1
        let current = token
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(0.9))
            guard let self, self.token == current else { return }
            self.speak(sentence, inEnglish: inEnglish)
        }
    }

    func speak(_ sentence: String, inEnglish: Bool = false) {
        guard let voice = inEnglish ? Voices.english : Voices.arabic else { return }
        token += 1
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: sentence)
        utterance.voice = voice
        onSpeaking?(true)
        synthesizer.speak(utterance)
    }

    func silence() {
        token += 1
        synthesizer.stopSpeaking(at: .immediate)
        onSpeaking?(false)
    }

    private func playChime() {
        if player == nil, let url = Bundle.main.url(forResource: "goal", withExtension: "wav") {
            player = try? AVAudioPlayer(contentsOf: url)
        }
        player?.currentTime = 0
        player?.play()
    }

    private func notify(_ body: String) {
        let content = UNMutableNotificationContent()
        content.title = L("مسباحي", "Misbahi")
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    private func finishedSpeaking() {
        let current = token
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(0.25))
            guard let self, self.token == current else { return }
            self.onSpeaking?(false)
        }
    }
}

extension Announcer: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { MainActor.assumeIsolated { self.finishedSpeaking() } }
    }
}
