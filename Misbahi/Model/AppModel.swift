import Foundation
import Observation
import UIKit
import UserNotifications

/// Joins listening, counting and alerts. The views only read from here.
@MainActor
@Observable
final class AppModel {
    enum Mode { case idle, waitingForRequest, counting, teaching }

    let store: Store
    let wird = WirdStore()
    let listener = SpeechListener()
    @ObservationIgnored private let announcer = Announcer()

    private(set) var mode: Mode = .idle
    private(set) var heard = ""
    private(set) var hint: String?

    // Counting session
    private(set) var dhikr: Dhikr?
    private(set) var state = CountState()
    private(set) var target: Int?
    private(set) var isListening = false
    @ObservationIgnored private var committed = CountState()
    @ObservationIgnored private var stages: [CountingStage] = []
    @ObservationIgnored private var answeredQuestions = 0
    @ObservationIgnored private var holds = 0 // screens open right now that need quiet
    @ObservationIgnored private var requestTimer: Task<Void, Never>?
    @ObservationIgnored private var teachHandler: ((String) -> Void)?

    init(store: Store? = nil) {
        self.store = store ?? Store()
        UserDefaults.standard.register(defaults: [
            Setting.listenOnOpen: true, Setting.speakAlerts: true, Setting.haptics: true, Setting.onDeviceOnly: false,
            MorningView.enabledKey: true
        ])
        listener.onTranscript = { [weak self] in self?.received($0) }
        listener.onSegmentEnd = { [weak self] in self?.commitSegment() }
        announcer.onSpeaking = { [weak self] in self?.listener.setMuted($0) }
    }

    enum Setting {
        static let listenOnOpen = "listenOnOpen"
        static let speakAlerts = "speakAlerts"
        static let haptics = "haptics"
        static let onDeviceOnly = "onDeviceOnly"
        static let didOnboard = "didOnboard"
        /// 0 means only at the goal.
        static let speakEvery = "speakEvery"
        /// With VoiceOver on, the count is spoken every ten unless the user chooses otherwise.
        @MainActor static var defaultSpeakEvery: Int { UIAccessibility.isVoiceOverRunning ? 10 : 0 }
    }
    private var speakEvery: Int { UserDefaults.standard.object(forKey: Setting.speakEvery) as? Int ?? Setting.defaultSpeakEvery }
    private func isOn(_ key: String) -> Bool { UserDefaults.standard.bool(forKey: key) }

    private func listen(_ phrases: [String]) {
        listener.onDeviceOnly = isOn(Setting.onDeviceOnly)
        listener.start(hints: phrases)
        isListening = listener.status == .listening
    }

    // MARK: Asking by voice

    func waitForRequest() {
        guard dhikr == nil, holds == 0 else { return }
        mode = .waitingForRequest
        heard = ""
        hint = nil
        listen(store.library.flatMap { $0.steps.map(\.text) } + ["عد لي", "نبهني عند", "تسبيحة الزهراء"])
        if !isListening { mode = .idle }
    }

    /// Screens such as the morning breath and the names stay quiet: nothing listens behind them.
    func holdListening(_ hold: Bool) {
        holds = max(0, holds + (hold ? 1 : -1))
        if hold { stopWaiting() }
    }

    /// Goes back to listening for a request, if the user has that setting on.
    func listenIfWanted() {
        guard isOn(Setting.listenOnOpen), mode == .idle, SpeechListener.hasPermission,
              UIApplication.shared.applicationState == .active else { return }
        waitForRequest()
    }

    func stopWaiting() {
        requestTimer?.cancel()
        guard mode == .waitingForRequest else { return }
        listener.stop()
        isListening = false
        mode = .idle
    }

    private func scheduleRequest(_ text: String) {
        requestTimer?.cancel()
        requestTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled, let self, self.mode == .waitingForRequest else { return }
            if !self.perform(text, typed: false) {
                self.hint = L("ما فهمت الطلب، قله مرة ثانية", "I didn't catch that. Please say it again.")
                self.heard = ""
                self.listener.restartSegment()
            }
        }
    }

    /// Opens the dhikr described by `text`. Also accepts the dhikr itself, and counts what was already said.
    @discardableResult
    func perform(_ text: String, typed: Bool) -> Bool {
        let command = CommandParser.parse(text)
        if command.isZahra {
            open(.zahra, confirm: !typed)
            return true
        }
        let isRequest = command.isExplicit || typed
        let phrase = ArabicText.compact(command.phrase)
        guard !phrase.isEmpty else { return false }

        var match: (dhikr: Dhikr, length: Int, count: Int)?
        for candidate in store.library where !candidate.isSequence {
            let count = CountingEngine.advance(candidate.stages, from: CountState(), transcript: command.phrase).total
            let length = ArabicText.compact(candidate.steps[0].text).count
            // A request for a longer phrase must not be taken as a shorter one it contains.
            let fits = !isRequest || Double(phrase.count) < Double(length) * 1.4
            if count > 0, fits, length > (match?.length ?? 0) { match = (candidate, length, count) }
        }
        if let match {
            if let t = command.target { store.setTarget(t, for: match.dhikr) }
            open(match.dhikr, alreadySaid: isRequest ? 0 : match.count, confirm: isRequest && !typed)
            return true
        }
        guard isRequest, phrase.count > 4 else { return false }
        let new = Dhikr.single(UUID().uuidString, command.phrase)
        store.upsert(new)
        if let t = command.target { store.setTarget(t, for: new) }
        open(new, confirm: !typed)
        return true
    }

    // MARK: Session

    func open(_ dhikr: Dhikr, alreadySaid: Int = 0, confirm: Bool = false) {
        requestTimer?.cancel()
        mode = .counting
        self.dhikr = dhikr
        stages = dhikr.stages
        target = store.target(for: dhikr)
        state = CountState()
        heard = ""
        if alreadySaid > 0 {
            state.count = alreadySaid
            state.total = alreadySaid
            store.record(alreadySaid, for: dhikr)
        }
        committed = state
        UIApplication.shared.isIdleTimerDisabled = true
        announcer.prepare()
        listen(hints(for: dhikr))
        if confirm, isListening, isOn(Setting.speakAlerts) { announcer.speak(L("تفضل، أعد لك", "Go ahead, I'm counting"), inEnglish: LanguageStore.shared.isEnglish) }
        // So a goal reached while the phone is locked can show on the lock screen.
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func hints(for dhikr: Dhikr) -> [String] {
        dhikr.steps.map(\.text) + dhikr.voiceVariants
    }

    func close() {
        announcer.silence()
        listener.stop()
        isListening = false
        dhikr = nil
        mode = .idle
        UIApplication.shared.isIdleTimerDisabled = false
    }

    func togglePause() {
        guard let dhikr, !state.isFinished else { return }
        if isListening {
            listener.stop()
            isListening = false
        } else {
            listen(hints(for: dhikr))
        }
    }

    func reset() {
        state = CountState()
        committed = state
        heard = ""
        if isListening {
            listener.restartSegment()
        } else if let dhikr {
            listen(hints(for: dhikr))
        }
    }

    func setTarget(_ value: Int?) {
        guard let dhikr, !dhikr.isSequence else { return }
        target = value
        store.setTarget(value, for: dhikr)
    }

    /// Manual correction. Speech already heard in this segment stays counted.
    func adjust(_ delta: Int) {
        guard dhikr != nil, !state.isFinished else { return }
        let old = state
        let new = delta > 0 ? CountingEngine.increment(stages, state) : CountingEngine.decrement(stages, state)
        guard new != old else { return }
        state = new
        committed = new
        if isListening {
            listener.restartSegment()
        }
        changed(from: old)
    }

    private func commitSegment() {
        guard mode == .counting else { return }
        committed = state
        answeredQuestions = 0
    }

    private func received(_ text: String) {
        switch mode {
        case .idle: break
        case .teaching:
            heard = text
            teachHandler?(text)
        case .waitingForRequest:
            heard = text
            hint = nil
            scheduleRequest(text)
        case .counting:
            heard = text.split(separator: " ").suffix(9).joined(separator: " ")
            let new = CountingEngine.advance(stages, from: committed, transcript: text)
            // The recogniser revises its text; a count already shown is never taken back.
            if new.total > state.total {
                let old = state
                state = new
                changed(from: old)
            }
            let asked = SpokenCount.questionCount(in: text)
            if asked > answeredQuestions {
                answeredQuestions = asked
                sayCount()
            }
        }
    }

    /// Answers «كم وصلت؟» with the count and what is left.
    func sayCount() {
        guard let dhikr, !state.isFinished else { return }
        let count = dhikr.isSequence ? state.count : state.total
        let goal = dhikr.isSequence ? dhikr.steps[state.stage].target : target
        var words = L("وصلت \(count)", "You are at \(count)")
        if let goal, goal > count { words += L("، باقي \(goal - count)", ", \(goal - count) to go") }
        announcer.speak(words, inEnglish: LanguageStore.shared.isEnglish)
    }

    private func changed(from old: CountState) {
        guard let dhikr else { return }
        store.record(state.total - old.total, for: dhikr)
        guard state.total > old.total else { return }
        if isOn(Setting.haptics) { announcer.tick() }
        let speaks = isOn(Setting.speakAlerts)

        if state.isFinished {
            isListening = false
            // Keep the audio session alive long enough for the closing words, then stop the microphone.
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(3))
                guard let self, self.state.isFinished, !self.isListening, self.mode == .counting else { return }
                self.listener.stop()
            }
            announcer.alert(speaks ? L("تقبل الله", "May Allah accept") : nil, inEnglish: LanguageStore.shared.isEnglish, notification: L("اكتملت \(dhikr.title)، تقبّل الله", "\(dhikr.displayTitle) is complete. May Allah accept."))
        } else if state.stage != old.stage {
            let next = dhikr.steps[state.stage].text
            announcer.alert(speaks ? next : nil, notification: L("الآن: \(next)", "Now: \(Gloss.of(next)?.sound ?? next)"))
        } else if let target, target > 0, state.total / target > old.total / target {
            announcer.alert(speaks ? L("وصلت \(state.total)", "You reached \(state.total)") : nil, inEnglish: LanguageStore.shared.isEnglish, notification: L("وصلت \(state.total.digits) من \(dhikr.title)", "You reached \(state.total.digits)"))
        } else if SpokenCount.isDue(from: old.count, to: state.count, every: speakEvery) {
            // Just the number: the microphone is muted while the app speaks, so it must be short.
            announcer.speak("\(state.count)", inEnglish: LanguageStore.shared.isEnglish)
        }
    }

    // MARK: Teaching a phrase

    /// Listens and passes back how the recogniser writes what the user says.
    func startTeaching(_ handler: @escaping (String) -> Void) {
        stopWaiting()
        mode = .teaching
        heard = ""
        teachHandler = handler
        listen([])
        if !isListening { mode = .idle }
    }

    func stopTeaching() {
        guard mode == .teaching else { return }
        listener.stop()
        isListening = false
        teachHandler = nil
        mode = .idle
    }

    func appBecameActive() {
        if listener.status == .interrupted { listener.resumeAudio() }
    }
}
