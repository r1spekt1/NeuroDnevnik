import Foundation
import AVFoundation
import Speech
import Observation

/// Speech → text with live partial results and an audio level for the waveform.
protocol SpeechService: AnyObject, Observable {
    var transcript: String { get }
    /// 0…1, the latest input level.
    var level: Float { get }
    var isRecording: Bool { get }
    /// True when recognition runs on the device (no internet needed).
    var isOnDevice: Bool { get }

    func requestAuthorization() async -> Bool
    func start() throws
    /// Stops recording and returns the final transcript.
    func stop() async -> String
    func cancel()
}

enum SpeechError: Error { case unavailable, noInput }

/// Apple Speech with Croatian (`hr-HR`): there is no Serbian/Montenegrin locale.
@Observable
final class AppleSpeechService: SpeechService {
    private(set) var transcript = ""
    private(set) var level: Float = 0
    private(set) var isRecording = false
    private(set) var isOnDevice = false

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "hr-HR"))
    private var engine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var finished = false
    private var accumulator = TranscriptAccumulator()

    func requestAuthorization() async -> Bool {
        guard await Self.requestSpeechAuthorization() else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    func start() throws {
        guard let recognizer, recognizer.isAvailable else { throw SpeechError.unavailable }
        transcript = ""
        finished = false
        accumulator.reset()

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        isOnDevice = recognizer.supportsOnDeviceRecognition
        request.requiresOnDeviceRecognition = isOnDevice
        request.contextualStrings = Self.contextualStrings

        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw SpeechError.noInput }
        input.installTap(onBus: 0, bufferSize: 1024, format: format,
                         block: Self.makeTap(request: request) { [weak self] level in
                             Task { @MainActor in self?.level = level }
                         })
        engine.prepare()
        try engine.start()

        self.engine = engine
        self.request = request
        task = Self.makeTask(recognizer: recognizer, request: request) { [weak self] text, isFinal, closedAt, failed in
            Task { @MainActor in self?.handle(text: text, isFinal: isFinal, closedAt: closedAt, failed: failed) }
        }
        isRecording = true
    }

    func stop() async -> String {
        guard isRecording else { return transcript }
        stopAudio()
        request?.endAudio()
        // Wait briefly for the final result.
        for _ in 0..<15 where !finished {
            try? await Task.sleep(for: .milliseconds(100))
        }
        task?.cancel()
        task = nil
        request = nil
        return transcript
    }

    func cancel() {
        stopAudio()
        task?.cancel()
        task = nil
        request = nil
    }

    private func stopAudio() {
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        isRecording = false
        level = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func handle(text: String?, isFinal: Bool, closedAt: Double?, failed: Bool) {
        if let text, !text.isEmpty {
            transcript = accumulator.add(text, isFinal: isFinal, closedAt: closedAt)
        }
        if isFinal || failed { finished = true }
    }

    /// Words the Croatian model rarely knows: medication names and diary terms.
    static let contextualStrings: [String] = {
        let meds = MedicationDictionary.shared.entries.flatMap { [$0.inn] + $0.aliases }
        let terms = ["aura", "cik-cak", "migrena", "glavobolja", "mučnina", "povraćanje", "šestica", "sedmica",
                     "osmica", "devetka", "desetka", "trojka", "četvorka", "petica", "jačina", "intenzitet"]
        var seen = Set<String>()
        return (meds + terms).filter { !$0.contains("+") && seen.insert($0.lowercased()).inserted }
    }()

    // Built outside the main actor: these closures run on audio / recognition queues.

    nonisolated private static func makeTap(request: SFSpeechAudioBufferRecognitionRequest,
                                            onLevel: @escaping @Sendable (Float) -> Void) -> AVAudioNodeTapBlock {
        nonisolated(unsafe) let request = request
        return { buffer, _ in
            request.append(buffer)
            guard let data = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
            var sum: Float = 0
            for i in 0..<Int(buffer.frameLength) { sum += data[i] * data[i] }
            let rms = (sum / Float(buffer.frameLength)).squareRoot()
            onLevel(min(1, rms * 12))
        }
    }

    nonisolated private static func makeTask(recognizer: SFSpeechRecognizer,
                                             request: SFSpeechAudioBufferRecognitionRequest,
                                             onResult: @escaping @Sendable (String?, Bool, Double?, Bool) -> Void) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            // A result whose segments have durations closes the current utterance (after a pause).
            let segments = result?.bestTranscription.segments ?? []
            let closedAt = segments.contains { $0.duration > 0 } ? segments.first?.timestamp : nil
            onResult(result?.bestTranscription.formattedString, result?.isFinal ?? false, closedAt, error != nil)
        }
    }

    nonisolated private static func requestSpeechAuthorization() async -> Bool {
        await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) }
        }
    }
}

/// Types the demo sentence word by word. For the simulator without a microphone
/// (launch argument `-mockSpeech YES`) and for screenshots.
@Observable
final class MockSpeechService: SpeechService {
    static let demoSentence = "Aura, cik-cak u lijevom oku od pola osam, uzela sam sumatriptan, noćas sam spavala pet sati."

    private(set) var transcript = ""
    private(set) var level: Float = 0
    private(set) var isRecording = false
    let isOnDevice = true
    private var feeder: Task<Void, Never>?

    func requestAuthorization() async -> Bool { true }

    func start() throws {
        transcript = ""
        isRecording = true
        let words = Self.demoSentence.split(separator: " ").map(String.init)
        feeder = Task { [weak self] in
            for (i, _) in words.enumerated() {
                try? await Task.sleep(for: .milliseconds(380))
                guard let self, !Task.isCancelled else { return }
                self.transcript = words[0...i].joined(separator: " ")
                self.level = Float.random(in: 0.25...0.95)
            }
            self?.level = 0.05
        }
    }

    func stop() async -> String {
        feeder?.cancel()
        isRecording = false
        level = 0
        return transcript
    }

    func cancel() {
        feeder?.cancel()
        isRecording = false
    }
}

enum SpeechServiceFactory {
    /// Apple by default. EXPERIMENT: `-whisperModel openai_whisper-base` (launch argument or
    /// UserDefaults) switches to WhisperKit with that model.
    static func make() -> any SpeechService {
        if UserDefaults.standard.bool(forKey: "mockSpeech") { return MockSpeechService() }
        if let model = UserDefaults.standard.string(forKey: "whisperModel") { return WhisperKitSpeechService(model: model) }
        return AppleSpeechService()
    }
}
