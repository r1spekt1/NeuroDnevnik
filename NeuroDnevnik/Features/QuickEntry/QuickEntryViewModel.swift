import Foundation
import Observation

@Observable
final class QuickEntryViewModel {
    enum Mode { case recording, typing, processing }

    static let maxSeconds: TimeInterval = 60
    static let barCount = 30

    let speech: any SpeechService
    private let extraction = ExtractionService()

    var mode: Mode = .recording
    var elapsed: TimeInterval = 0
    /// Sampled input levels, one per waveform bar.
    var bars: [CGFloat] = []
    var typedText = ""
    var notice: String?
    var result: ExtractionService.Result?
    var transcript = ""
    var showConfirm = false

    private var ticker: Task<Void, Never>?

    init(speech: any SpeechService = SpeechServiceFactory.make()) {
        self.speech = speech
    }

    /// True while typing, and while processing what was typed.
    private var typed = false

    var liveText: String { typed ? typedText : speech.transcript }
    /// Timer and waveform belong to speech, not to a typed entry.
    var showsTimer: Bool { !typed }

    func startRecording() async {
        typed = false
        guard await speech.requestAuthorization() else {
            switchToTyping(notice: "Nema dozvole za mikrofon ili govor. Ukucaj šta se dešava.")
            return
        }
        // The keyboard was tapped while permission was being checked: stay in typing.
        guard !typed else { return }
        do {
            try speech.start()
        } catch {
            switchToTyping(notice: "Snimanje nije dostupno. Ukucaj šta se dešava.")
            return
        }
        mode = .recording
        elapsed = 0
        bars = []
        ticker?.cancel()
        ticker = Task { [weak self] in
            var tick = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, self.mode == .recording else { return }
                self.elapsed += 0.1
                tick += 1
                if tick % 3 == 0 { self.bars.append(CGFloat(self.speech.level)) }
                if self.elapsed >= Self.maxSeconds {
                    await self.finishRecording(now: Date())
                    return
                }
            }
        }
    }

    func finishRecording(now: Date) async {
        guard mode == .recording else { return }
        ticker?.cancel()
        mode = .processing
        let text = await speech.stop()
        await process(text, now: now)
    }

    func switchToTyping(notice: String? = nil) {
        ticker?.cancel()
        if speech.isRecording {
            typedText = speech.transcript
            speech.cancel()
        }
        self.notice = notice
        typed = true
        mode = .typing
    }

    func submitTyped(now: Date) async {
        let text = typedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        mode = .processing
        await process(text, now: now)
    }

    func cancel() {
        ticker?.cancel()
        speech.cancel()
    }

    private func process(_ text: String, now: Date) async {
        transcript = text
        result = await extraction.extract(text, now: now)
        showConfirm = true
    }

    /// Back from Confirm: ready to record again.
    func reset() {
        result = nil
        showConfirm = false
        typedText = ""
        mode = .recording
    }
}
