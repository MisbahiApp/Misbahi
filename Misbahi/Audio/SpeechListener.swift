import AVFoundation
import Observation
import Speech

/// Passes microphone audio to the current recognition request. Called on the audio thread.
/// While one request is closing and the next is opening, audio is held and then handed over,
/// so nothing said in between is lost.
final class AudioFeed: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var held: [AVAudioPCMBuffer] = []
    private var heldSeconds = 0.0
    private var muted = false

    func install(on node: AVAudioInputNode, format: AVAudioFormat) {
        node.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
            self?.receive(buffer)
        }
    }

    private func receive(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        defer { lock.unlock() }
        if muted { return }
        if let request {
            request.append(buffer)
        } else {
            held.append(buffer)
            heldSeconds += Double(buffer.frameLength) / buffer.format.sampleRate
            while heldSeconds > 8, let first = held.first {
                heldSeconds -= Double(first.frameLength) / first.format.sampleRate
                held.removeFirst()
            }
        }
    }

    func attach(_ new: SFSpeechAudioBufferRecognitionRequest) {
        lock.lock()
        defer { lock.unlock() }
        for buffer in held { new.append(buffer) }
        held = []
        heldSeconds = 0
        request = new
    }

    func detach() {
        lock.lock()
        defer { lock.unlock() }
        request?.endAudio()
        request = nil
    }

    func clear() {
        lock.lock()
        defer { lock.unlock() }
        held = []
        heldSeconds = 0
    }

    func setMuted(_ value: Bool) {
        lock.lock()
        defer { lock.unlock() }
        muted = value
    }
}

/// Continuous Arabic listening built from back-to-back recognition requests.
///
/// Uses SFSpeechRecognizer on purpose: Apple's newer SpeechTranscriber does not support Arabic.
@MainActor
@Observable
final class SpeechListener {
    enum Status: Equatable {
        case idle, listening, interrupted, noPermission, unavailable, noConnection
    }

    private(set) var status: Status = .idle
    /// Full text of the current segment, revised as recognition improves.
    @ObservationIgnored var onTranscript: ((String) -> Void)?
    /// The current segment is closed; the next transcript starts from nothing.
    @ObservationIgnored var onSegmentEnd: (() -> Void)?

    // Made on first use: audio and speech services are slow to start and must not hold up the first screen.
    @ObservationIgnored private lazy var audioEngine = AVAudioEngine()
    @ObservationIgnored private let feed = AudioFeed()
    @ObservationIgnored private lazy var recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ar-SA"))
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var hints: [String] = []
    @ObservationIgnored private var segmentStart = Date()
    @ObservationIgnored private var lastChange = Date()
    @ObservationIgnored private var lastText = ""
    @ObservationIgnored private var drainingSince: Date?
    @ObservationIgnored private var quickFailures = 0
    @ObservationIgnored private var ticker: Timer?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var wantsToListen = false
    @ObservationIgnored private var tapInstalled = false

    var supportsOnDevice: Bool { recognizer?.supportsOnDeviceRecognition ?? false }
    @ObservationIgnored var onDeviceOnly = false

    init() { observeAudioSession() }

    // MARK: Permission

    nonisolated static func requestPermission() async -> Bool {
        let speech = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    static var hasPermission: Bool {
        SFSpeechRecognizer.authorizationStatus() == .authorized && AVAudioApplication.shared.recordPermission == .granted
    }

    // MARK: Control

    func start(hints: [String]) {
        self.hints = hints
        guard Self.hasPermission else { status = .noPermission; return }
        guard let recognizer, !(onDeviceOnly && !recognizer.supportsOnDeviceRecognition) else { status = .unavailable; return }
        wantsToListen = true
        quickFailures = 0
        if audioEngine.isRunning {
            status = .listening
            restartSegment()
            return
        }
        do {
            try startAudio()
            status = .listening
            beginRequest()
            startTicker()
        } catch {
            wantsToListen = false
            stopAudio()
            status = .unavailable
        }
    }

    func stop() {
        wantsToListen = false
        closeCurrentRequest()
        stopAudio()
        ticker?.invalidate()
        ticker = nil
        status = .idle
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Forget what was heard in this segment, e.g. after a reset or when the dhikr changes.
    func restartSegment(hints newHints: [String]? = nil) {
        if let newHints { hints = newHints }
        guard wantsToListen else { return }
        closeCurrentRequest()
        feed.clear()
        beginRequest()
    }

    /// Used while the app itself is speaking, so it does not count its own voice.
    func setMuted(_ muted: Bool) { feed.setMuted(muted) }

    // MARK: Audio

    private func startAudio() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP, .mixWithOthers])
        try session.setAllowHapticsAndSystemSoundsDuringRecording(true)
        try session.setActive(true)
        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw CocoaError(.featureUnsupported) }
        if tapInstalled { input.removeTap(onBus: 0) }
        feed.install(on: input, format: format)
        tapInstalled = true
        audioEngine.prepare()
        try audioEngine.start()
    }

    private func stopAudio() {
        if tapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        audioEngine.stop()
        feed.clear()
    }

    // MARK: Recognition requests

    private func beginRequest() {
        guard wantsToListen, let recognizer else { return }
        generation += 1
        let id = generation
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.contextualStrings = hints
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        lastText = ""
        segmentStart = Date()
        lastChange = Date()
        drainingSince = nil
        task = Self.makeTask(recognizer, request) { [weak self] text, isFinal, failed in
            self?.handle(id: id, text: text, isFinal: isFinal, failed: failed)
        }
        feed.attach(request)
    }

    /// Kept outside the main actor because Speech may call back on another thread.
    private nonisolated static func makeTask(
        _ recognizer: SFSpeechRecognizer,
        _ request: SFSpeechAudioBufferRecognitionRequest,
        handler: @escaping @MainActor (String?, Bool, Bool) -> Void
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil
            DispatchQueue.main.async {
                MainActor.assumeIsolated { handler(text, isFinal, failed) }
            }
        }
    }

    private func handle(id: Int, text: String?, isFinal: Bool, failed: Bool) {
        guard id == generation else { return }
        if let text, !text.isEmpty {
            quickFailures = 0
            if status == .noConnection { status = .listening }
            // After a pause the recogniser can start its text over inside the same request.
            // Bank what was counted before that happens.
            let before = ArabicText.compact(lastText).count
            let now = ArabicText.compact(text).count
            if before >= 12, now * 2 < before { onSegmentEnd?() }
            if text != lastText { lastChange = Date() }
            lastText = text
            onTranscript?(text)
        }
        guard isFinal || failed else { return }
        let wasQuick = failed && text == nil && Date().timeIntervalSince(segmentStart) < 2 && drainingSince == nil
        closeCurrentRequest()
        guard wantsToListen, status != .interrupted else { return }
        if wasQuick {
            quickFailures += 1
            if quickFailures >= 4 { status = .noConnection }
            let wait = min(0.3 * pow(2, Double(quickFailures)), 6)
            let expected = generation
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(wait))
                guard let self, self.generation == expected, self.task == nil else { return }
                self.beginRequest()
            }
        } else {
            beginRequest()
        }
    }

    private func closeCurrentRequest() {
        generation += 1 // late callbacks from the old request are ignored
        feed.detach()
        task?.cancel()
        task = nil
        drainingSince = nil
        onSegmentEnd?()
        lastText = ""
    }

    // Server recognition is limited to about a minute per request, so segments are renewed,
    // preferably during a pause.
    private func startTicker() {
        ticker?.invalidate()
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }

    private func tick() {
        guard wantsToListen, task != nil, status != .interrupted else { return }
        let now = Date()
        if let since = drainingSince {
            if now.timeIntervalSince(since) > 2.5 {
                closeCurrentRequest()
                beginRequest()
            }
            return
        }
        let age = now.timeIntervalSince(segmentStart)
        let quiet = now.timeIntervalSince(lastChange)
        if age > 52 || (age > 35 && quiet > 0.9) {
            drainingSince = now
            feed.detach() // ends the request; its final result arrives in `handle`
        }
    }

    // MARK: Calls, alarms and headphones

    private func observeAudioSession() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            MainActor.assumeIsolated {
                guard let self, self.wantsToListen else { return }
                if raw == AVAudioSession.InterruptionType.began.rawValue {
                    self.status = .interrupted
                    self.closeCurrentRequest()
                    self.stopAudio()
                } else {
                    self.resumeAudio()
                }
            }
        })
        observers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.wantsToListen, self.status != .interrupted else { return }
                self.closeCurrentRequest()
                self.stopAudio()
                self.resumeAudio()
            }
        })
    }

    func resumeAudio() {
        guard wantsToListen else { return }
        do {
            try startAudio()
            status = .listening
            beginRequest()
        } catch {
            status = .interrupted
        }
    }
}
