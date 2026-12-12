import Foundation
import AVFoundation
import Observation
@preconcurrency import WhisperKit

/// EXPERIMENT: Whisper (Core ML) on the device via WhisperKit, Croatian (`hr`).
///
/// Nothing is downloaded: the model folder (Core ML files + `tokenizer.json`/`tokenizer_config.json`)
/// is copied beforehand to `Documents/whisperkit/<model>` in the app container.
/// Whisper is not a streaming recognizer: audio is collected while recording and
/// transcribed once on stop, so there is no live transcript.
@Observable
final class WhisperKitSpeechService: SpeechService {
    private(set) var transcript = ""
    private(set) var level: Float = 0
    private(set) var isRecording = false
    let isOnDevice = true

    private let loading: Task<WhisperKit, Error>
    private var engine: AVAudioEngine?
    private let recorded = SampleBuffer()

    /// Loading takes seconds to minutes, so a model is loaded once per app run and kept
    /// (a failed load too: copy the model before launching the app).
    private static var loaded: [String: Task<WhisperKit, Error>] = [:]

    /// `model` is a folder name from argmaxinc/whisperkit-coreml, e.g. `openai_whisper-base`.
    init(model: String) {
        if let task = Self.loaded[model] {
            loading = task
        } else {
            let folder = Self.modelFolder(model)
            // Start loading now so it overlaps with speaking.
            loading = Task.detached { try await Self.load(folder: folder) }
            Self.loaded[model] = loading
        }
    }

    private static func modelFolder(_ model: String) -> URL {
        URL.documentsDirectory.appending(path: "whisperkit/\(model)")
    }

    nonisolated private static func load(folder: URL) async throws -> WhisperKit {
        guard FileManager.default.fileExists(atPath: folder.appending(path: "tokenizer.json").path) else {
            throw SpeechError.unavailable
        }
        return try await WhisperKit(WhisperKitConfig(modelFolder: folder.path, verbose: false,
                                                      logLevel: .error, load: true, download: false))
    }

    func requestAuthorization() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    func start() throws {
        transcript = ""
        recorded.reset()

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0,
              let whisperFormat = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1),
              let converter = AVAudioConverter(from: format, to: whisperFormat) else { throw SpeechError.noInput }
        input.installTap(onBus: 0, bufferSize: 4096, format: format,
                         block: Self.makeTap(converter: converter, into: recorded) { [weak self] level in
                             Task { @MainActor in self?.level = level }
                         })
        engine.prepare()
        try engine.start()
        self.engine = engine
        isRecording = true
    }

    func stop() async -> String {
        guard isRecording else { return transcript }
        stopAudio()
        guard let kit = try? await loading.value else { return transcript }
        transcript = await Self.transcribe(recorded.samples, with: kit, promptWords: AppleSpeechService.contextualStrings)
        return transcript
    }

    func cancel() {
        stopAudio()
    }

    private func stopAudio() {
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        isRecording = false
        level = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// 16 kHz mono samples → text. `promptWords` (the Apple recognizer's contextual strings:
    /// medication names first) go in as Whisper's prompt.
    nonisolated private static func transcribe(_ samples: [Float], with kit: WhisperKit, promptWords: [String]) async -> String {
        guard !samples.isEmpty else { return "" }
        var options = DecodingOptions(task: .transcribe, language: "hr", temperatureFallbackCount: 3,
                                      usePrefillPrompt: true, detectLanguage: false,
                                      skipSpecialTokens: true, withoutTimestamps: true)
        if let tokenizer = kit.tokenizer {
            options.promptTokens = promptTokens(promptWords, tokenizer: tokenizer)
        }
        let results = (try? await kit.transcribe(audioArray: samples, decodeOptions: options)) ?? []
        return results.map(\.text).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Whole words that fit WhisperKit's prompt limit (111 tokens). WhisperKit would keep the end
    /// of a longer prompt and drop the medication names at its start.
    nonisolated private static func promptTokens(_ words: [String], tokenizer: WhisperTokenizer) -> [Int] {
        let limit = Constants.maxTokenContext / 2 - 1
        var tokens: [Int] = []
        for word in words {
            let next = tokenizer.encode(text: " \(word),").filter { $0 < tokenizer.specialTokens.specialTokenBegin }
            guard tokens.count + next.count <= limit else { break }
            tokens += next
        }
        return tokens
    }

    // Runs on the audio thread: convert to 16 kHz mono and keep the samples.
    nonisolated private static func makeTap(converter: AVAudioConverter, into recorded: SampleBuffer,
                                            onLevel: @escaping @Sendable (Float) -> Void) -> AVAudioNodeTapBlock {
        nonisolated(unsafe) let converter = converter
        return { buffer, _ in
            let ratio = converter.outputFormat.sampleRate / buffer.format.sampleRate
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
            guard let out = AVAudioPCMBuffer(pcmFormat: converter.outputFormat, frameCapacity: capacity) else { return }
            nonisolated(unsafe) var fed = false
            converter.convert(to: out, error: nil) { _, status in
                if fed { status.pointee = .noDataNow; return nil }
                fed = true
                status.pointee = .haveData
                return buffer
            }
            guard let data = out.floatChannelData?[0], out.frameLength > 0 else { return }
            let chunk = Array(UnsafeBufferPointer(start: data, count: Int(out.frameLength)))
            recorded.append(chunk)
            let rms = (chunk.reduce(0) { $0 + $1 * $1 } / Float(chunk.count)).squareRoot()
            onLevel(min(1, rms * 12))
        }
    }
}

/// Recorded samples, written on the audio thread and read on stop.
nonisolated final class SampleBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [Float] = []

    func append(_ chunk: [Float]) { lock.withLock { storage += chunk } }
    func reset() { lock.withLock { storage.removeAll() } }
    var samples: [Float] { lock.withLock { storage } }
}
