#if canImport(CTinyASR)
import CTinyASR
import Foundation

/// Confined to TranscriptionWorker. A loaded model is reused across recordings.
/// Only the per-recording decoder owns audio, and is freed even on a decode error.
final class TinyASR {
    private struct Word: Decodable { let text: String }
    private let model: OpaquePointer
    private let language: String

    init(directory: URL, language: String) throws {
        var error = [CChar](repeating: 0, count: 512)
        guard let model = tinyasr_load_file(
            directory.appendingPathComponent("en-ru-uk.tzf").path,
            directory.appendingPathComponent("silero_vad.onnx").path,
            &error, error.count
        ) else { throw Self.failure(error) }
        self.model = model
        self.language = language
        tinyasr_set_threads(model, 4)
    }

    deinit { tinyasr_free(model) }

    private static func failure(_ buffer: [CChar]) -> NSError {
        let reason = buffer.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
        return NSError(domain: "TinyASR", code: 1,
                       userInfo: [NSLocalizedDescriptionKey: "TinyASR: \(reason)"])
    }

    func transcribe(_ samples: [Float], progress: ((Double) -> Void)? = nil) throws -> String {
        var error = [CChar](repeating: 0, count: 512)
        guard let file = tinyasr_file_new(model, language, 4, &error, error.count)
        else { throw Self.failure(error) }
        defer { tinyasr_file_free(file) }

        var words = [String]()
        let decoder = JSONDecoder()
        func drain() throws {
            while let json = tinyasr_file_next(file) {
                // The C API invalidates this pointer on the next call.
                let data = Data(bytes: json, count: strlen(json))
                words.append(contentsOf: try decoder.decode([Word].self, from: data).map(\.text))
            }
        }

        // Same 16 kHz mono Float PCM as Parakeet. Bound the decoder's audio window.
        try samples.withUnsafeBufferPointer { pcm in
            guard let base = pcm.baseAddress else { return }
            let chunkSize = Int(SAMPLE_RATE)
            for offset in stride(from: 0, to: pcm.count, by: chunkSize) {
                tinyasr_file_push(file, base + offset, min(chunkSize, pcm.count - offset))
                try drain()
                progress?(Double(min(pcm.count, offset + chunkSize)) / Double(pcm.count))
            }
        }
        tinyasr_file_finish(file)
        try drain()
        return words.joined(separator: " ")
    }
}
#endif
