import Foundation

#if APP_STORE
@preconcurrency import WhisperKit

actor NativeWhisperEngine {
    private var model: WhisperKit?
    private var inFlight = false
    private let preferGPU: Bool

    init(preferGPU: Bool = true) { self.preferGPU = preferGPU }

    func load(profile: SpeechModelProfile, root: URL = LocalSpeechPaths.root) async throws {
        guard NativeSpeechModels.isInstalled(profile, root: root) else {
            throw localSpeechError("Download this model in Settings before selecting it.")
        }
        try NativeSpeechModels.verify(profile, root: root)
        let directory = NativeSpeechModels.directory(profile, root: root)
        model = try await WhisperKit(WhisperKitConfig(modelFolder: directory.path,
            tokenizerFolder: directory.appendingPathComponent("Tokenizer"),
            computeOptions: preferGPU ? ModelComputeOptions(audioEncoderCompute: .cpuAndGPU,
                textDecoderCompute: .cpuAndGPU) : ModelComputeOptions(), verbose: false,
            prewarm: false, load: true, download: false))
    }

    func warmUp() async throws {
        guard let model, !inFlight else { throw localSpeechError("The speech model is busy or unavailable.") }
        inFlight = true
        defer { inFlight = false }
        let options = DecodingOptions(verbose: false, language: "en", temperatureFallbackCount: 0,
            sampleLength: 1, skipSpecialTokens: true, withoutTimestamps: true,
            windowClipTime: 0, concurrentWorkerCount: 1)
        let result = try await model.transcribe(audioArray: [Float](repeating: 0, count: 6400), decodeOptions: options)
        guard result.contains(where: { $0.timings.totalEncodingRuns > 0 }) else {
            throw localSpeechError("The native speech engine did not finish its warm-up.")
        }
        try Task.checkCancellation()
    }

    func transcribe(samples: [Float], language: String?,
                    progress: @escaping @Sendable (Double) -> Void = { _ in }) async throws -> String {
        guard let model, !inFlight else { throw localSpeechError("The speech model is busy or unavailable.") }
        guard samples.allSatisfy(\.isFinite) else { throw localSpeechError("Invalid audio samples") }
        guard samples.contains(where: { $0 != 0 }) else { progress(1); return "" }
        inFlight = true
        defer { inFlight = false }
        let options = DecodingOptions(verbose: false, language: language, temperatureFallbackCount: 2,
            detectLanguage: language == nil, skipSpecialTokens: true, withoutTimestamps: true,
            windowClipTime: 0, suppressBlank: true, concurrentWorkerCount: 1, chunkingStrategy: .vad)
        let modelProgress = model.progress
        let results = try await model.transcribe(audioArray: samples, decodeOptions: options) { _ in
            progress(modelProgress.fractionCompleted)
            return !Task.isCancelled
        }
        try Task.checkCancellation()
        progress(1)
        return results.map(\.text).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func unload() async {
        await model?.unloadModels()
        model = nil
    }
}
#endif
