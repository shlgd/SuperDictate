import CryptoKit
import Foundation
import FluidAudio

#if DEBUG
enum NativeSpeechChecks {
    static func run() throws {
        let models = try NativeSpeechModels.catalog()
        guard Set(models.map(\.id)) == Set(["whisper_turbo", "whisper_large_v3"]) else {
            throw localSpeechError("The native Whisper catalog is incomplete")
        }
        for model in models {
            let tokenizerFiles = model.files.filter { $0.path.hasPrefix("Tokenizer/") }
            guard tokenizerFiles.count == 4, model.bytes > 500_000_000,
                  model.files.contains(where: { $0.path.hasPrefix("TextDecoder.mlmodelc/") }) else {
                throw localSpeechError("A native model is missing its decoder or offline tokenizer")
            }
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("native-speech-check-\(UUID())")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("weight.bin")
        let data = Data("verified weights".utf8)
        try data.write(to: url)
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let file = NativeSpeechModel.File(path: "weight.bin",
            url: URL(string: "https://huggingface.co/example/model/resolve/" + String(repeating: "a", count: 40) + "/weight.bin")!,
            bytes: Int64(data.count), sha256: hash)
        try NativeSpeechModels.verify(file, at: url)
        try Data(repeating: 0, count: data.count).write(to: url)
        try requireFailure { try NativeSpeechModels.verify(file, at: url) }
        try FileManager.default.removeItem(at: url)
        try FileManager.default.createSymbolicLink(at: url, withDestinationURL: root.appendingPathComponent("missing"))
        try requireFailure { try NativeSpeechModels.verify(file, at: url) }
        let invalid = NativeSpeechModel(id: "invalid", variant: "invalid", revision: String(repeating: "a", count: 40),
            files: [.init(path: "../escape", url: file.url, bytes: file.bytes, sha256: hash)])
        try requireFailure { try NativeSpeechModels.validate(invalid) }
        let stage = root.appendingPathComponent("stage")
        let installed = root.appendingPathComponent("installed")
        for directory in [stage, installed] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        }
        try Data("old".utf8).write(to: installed.appendingPathComponent("version"))
        try Data("new".utf8).write(to: stage.appendingPathComponent("version"))
        try NativeSpeechModels.publish(stage, at: installed)
        guard try Data(contentsOf: installed.appendingPathComponent("version")) == Data("new".utf8),
              try Data(contentsOf: stage.appendingPathComponent("version")) == Data("old".utf8) else {
            throw localSpeechError("Replacing a model did not atomically preserve both versions")
        }
        try requireFailure { try NativeSpeechModels.publish(root.appendingPathComponent("absent"), at: installed) }
        guard try Data(contentsOf: installed.appendingPathComponent("version")) == Data("new".utf8) else {
            throw localSpeechError("A failed installation damaged the active model")
        }
        if AppDistribution.isAppStore {
            guard SpeechModelProfile.selectable == [.multilingualV3, .parakeetUltra, .whisperLargeV3, .whisperTurbo],
                  !Settings().aiCleanupEnabled else {
                throw localSpeechError("Store models or AI cleanup capabilities are incorrect")
            }
        }
    }

    private static func requireFailure(_ operation: () throws -> Void) throws {
        do { try operation() }
        catch { return }
        throw localSpeechError("An invalid model artifact was accepted")
    }
}

#if APP_STORE
enum NativeSpeechDiagnostic {
    static func run(_ arguments: [String]) async throws {
        guard arguments.count >= 4,
              let profile = SpeechModelProfile(rawValue: arguments[2]), profile.isNativeWhisper,
              ["download", "cancel-download", "transcribe", "transcribe-gpu", "transcribe-neural"].contains(arguments[1]) else {
            throw localSpeechError("Usage: --native-model-check download|transcribe model-id root [audio-file]")
        }
        let root = URL(fileURLWithPath: arguments[3], isDirectory: true)
        let started = ProcessInfo.processInfo.systemUptime
        if arguments[1] == "cancel-download" {
            guard !NativeSpeechModels.isInstalled(profile, root: root) else {
                throw localSpeechError("The cancellation fixture must use an uninstalled model")
            }
            final class TransferProbe: @unchecked Sendable {
                let lock = NSLock()
                var bytes: Int64 = 0
            }
            let probe = TransferProbe()
            let download = Task {
                try await NativeSpeechModels.download(profile, root: root) { message in
                    probe.lock.withLock { probe.bytes = message.downloaded ?? 0 }
                }
            }
            while probe.lock.withLock({ probe.bytes }) < 1_000_000,
                  ProcessInfo.processInfo.systemUptime - started < 15 {
                try await Task.sleep(for: .milliseconds(50))
            }
            download.cancel()
            if case .success = await download.result { throw localSpeechError("The download ignored cancellation") }
            let staged = try FileManager.default.contentsOfDirectory(atPath: root.path)
                .filter { $0.hasPrefix(".native-model-") }
            guard staged.isEmpty, !NativeSpeechModels.isInstalled(profile, root: root) else {
                throw localSpeechError("Cancellation left a staged or partially installed model")
            }
            print("MODEL_CANCELLED bytes=\(probe.lock.withLock { probe.bytes }) no_partial_model=true no_staging=true")
            return
        }
        if arguments[1] == "download" {
            final class ProgressPrinter: @unchecked Sendable {
                let lock = NSLock()
                var previous = -1
                func update(_ message: LocalSpeechMessage) {
                    let step = Int((message.progress ?? 0) * 20)
                    lock.withLock {
                        guard step > previous else { return }
                        previous = step
                        print("MODEL_DOWNLOAD \(step * 5)% bytes=\(message.downloaded ?? 0)/\(message.total ?? 0)")
                        fflush(stdout)
                    }
                }
            }
            let printer = ProgressPrinter()
            try await NativeSpeechModels.download(profile, root: root) { printer.update($0) }
            print("MODEL_DOWNLOAD_READY seconds=\(ProcessInfo.processInfo.systemUptime - started)")
            return
        }
        guard arguments.count == 5 || arguments.count == 6 else { throw localSpeechError("An audio fixture is required") }
        let language: String? = arguments.count == 6
            ? (arguments[5] == "auto" ? nil : arguments[5]) : "en"
        let samples = try AudioConverter().resampleAudioFile(URL(fileURLWithPath: arguments[4]))
        let engine = NativeWhisperEngine(preferGPU: arguments[1] != "transcribe-neural")
        try await engine.load(profile: profile, root: root)
        let preparationStarted = ProcessInfo.processInfo.systemUptime
        try await engine.warmUp()
        let loaded = ProcessInfo.processInfo.systemUptime
        print("MODEL_LOADED seconds=\(preparationStarted - started) warmup=\(loaded - preparationStarted) samples=\(samples.count)")
        fflush(stdout)
        let text = try await engine.transcribe(samples: samples, language: language)
        print("MODEL_TRANSCRIBED seconds=\(ProcessInfo.processInfo.systemUptime - loaded) text=\(text)")
        fflush(stdout)
        let repeatedAt = ProcessInfo.processInfo.systemUptime
        let repeated = try await engine.transcribe(samples: samples, language: language)
        print("MODEL_REPEATED seconds=\(ProcessInfo.processInfo.systemUptime - repeatedAt) text=\(repeated)")
        let silence = try await engine.transcribe(samples: [Float](repeating: 0, count: 32000), language: language)
        print("MODEL_SILENCE empty=\(silence.isEmpty)")
        await engine.unload()
        guard !text.isEmpty, !repeated.isEmpty, silence.isEmpty else {
            throw localSpeechError("The native speech engine failed the speech or silence check")
        }
    }
}
#endif
#endif
