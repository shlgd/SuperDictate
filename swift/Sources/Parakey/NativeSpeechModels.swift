import CryptoKit
import Darwin
import Foundation

struct NativeSpeechModel: Codable, Sendable {
    struct File: Codable, Sendable {
        let path: String
        let url: URL
        let bytes: Int64
        let sha256: String
    }
    let id: String
    let variant: String
    let revision: String
    let files: [File]

    var bytes: Int64 { files.reduce(0) { $0 + $1.bytes } }

    var fingerprint: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = (try? encoder.encode(self)) ?? Data()
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

enum NativeSpeechModels {
    private struct Catalog: Decodable {
        let schema: Int
        let models: [NativeSpeechModel]
    }

    static func catalog() throws -> [NativeSpeechModel] {
        let url: URL
        if let resource = Bundle.main.url(forResource: "native-whisper-models", withExtension: "json") {
            url = resource
        } else {
            #if DEBUG
            url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent().appendingPathComponent("Resources/native-whisper-models.json")
            #else
            throw localSpeechError("The speech model catalog is missing. Reinstall SuperDictate.")
            #endif
        }
        let catalog = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: url))
        guard catalog.schema == 1, Set(catalog.models.map(\.id)).count == catalog.models.count else {
            throw localSpeechError("Invalid native speech model catalog", category: .checksum)
        }
        for model in catalog.models { try validate(model) }
        return catalog.models
    }

    static func model(_ profile: SpeechModelProfile) throws -> NativeSpeechModel {
        if profile == .parakeetUltra {
            try validate(ParakeetUltra.model)
            return ParakeetUltra.model
        }
        guard let model = try catalog().first(where: { $0.id == profile.rawValue }) else {
            throw localSpeechError("This speech model is unavailable in this build.")
        }
        return model
    }

    static func validate(_ model: NativeSpeechModel) throws {
        guard model.revision.count == 40, model.revision.allSatisfy(\.isHexDigit),
              !model.files.isEmpty, Set(model.files.map(\.path)).count == model.files.count else {
            throw localSpeechError("Invalid native model manifest", category: .checksum)
        }
        for file in model.files {
            let components = file.path.split(separator: "/", omittingEmptySubsequences: false)
            guard !components.isEmpty, components.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }),
                  !file.path.contains("\\"), !file.path.contains("\0"), file.bytes > 0,
                  file.sha256.count == 64, file.sha256.allSatisfy(\.isHexDigit),
                  file.url.scheme == "https", file.url.host == "huggingface.co",
                  file.url.user == nil, file.url.password == nil, file.url.query == nil,
                  file.url.fragment == nil, file.url.path.contains("/resolve/") else {
                throw localSpeechError("Invalid native model file", category: .checksum)
            }
        }
        guard model.files.reduce(Int64(0), { partial, file in
            partial.addingReportingOverflow(file.bytes).overflow ? Int64.max : partial + file.bytes
        }) < Int64.max - 512_000_000 else {
            throw localSpeechError("Invalid native model size", category: .checksum)
        }
    }

    static func directory(_ profile: SpeechModelProfile, root: URL = LocalSpeechPaths.root) -> URL {
        root.appendingPathComponent("models/\(profile.rawValue)", isDirectory: true)
    }

    static func isInstalled(_ profile: SpeechModelProfile, root: URL = LocalSpeechPaths.root) -> Bool {
        guard let model = try? model(profile) else { return false }
        let directory = directory(profile, root: root)
        guard let marker = try? String(contentsOf: directory.appendingPathComponent("ready.json"), encoding: .utf8),
              marker == model.fingerprint else { return false }
        return model.files.allSatisfy { file in
            guard let values = try? directory.appendingPathComponent(file.path)
                .resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey]) else { return false }
            return values.isRegularFile == true && values.isSymbolicLink != true && Int64(values.fileSize ?? -1) == file.bytes
        }
    }

    static func verify(_ profile: SpeechModelProfile, root: URL = LocalSpeechPaths.root) throws {
        let model = try model(profile)
        let directory = directory(profile, root: root)
        if profile == .parakeetUltra { return try ParakeetUltra.verify(at: directory) }
        for file in model.files { try verify(file, at: directory.appendingPathComponent(file.path)) }
    }

    static func verify(_ file: NativeSpeechModel.File, at url: URL) throws {
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true,
              Int64(values.fileSize ?? -1) == file.bytes else {
            throw localSpeechError("Incomplete native speech model", category: .checksum)
        }
        let input = try FileHandle(forReadingFrom: url)
        defer { try? input.close() }
        var hash = SHA256()
        while let data = try input.read(upToCount: 1_048_576), !data.isEmpty { hash.update(data: data) }
        guard hash.finalize().map({ String(format: "%02x", $0) }).joined() == file.sha256 else {
            throw localSpeechError("Native speech model checksum mismatch", category: .checksum)
        }
    }

    static func download(_ profile: SpeechModelProfile, root: URL = LocalSpeechPaths.root,
                         progress: @escaping @Sendable (LocalSpeechMessage) -> Void) async throws {
        let model = try model(profile)
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let lock = open(root.appendingPathComponent(".install.lock").path, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard lock >= 0 else { throw localSpeechError("Cannot lock model storage", category: .filesystem) }
        defer { Darwin.close(lock) }
        guard flock(lock, LOCK_EX | LOCK_NB) == 0 else {
            throw localSpeechError("Wait for the current model operation to finish")
        }
        if isInstalled(profile, root: root) {
            do {
                try verify(profile, root: root)
                progress(LocalSpeechMessage(phase: "ready"))
                return
            } catch {
                log("Native model integrity failed; downloading a verified replacement")
            }
        }
        let available = try root.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            .volumeAvailableCapacityForImportantUsage ?? 0
        guard available > model.bytes + 512_000_000 else {
            throw localSpeechError("Not enough free space for this speech model", category: .diskSpace)
        }
        let stage = root.appendingPathComponent(".native-model-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: stage, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: stage) }
        var completed: Int64 = 0
        for file in model.files {
            try Task.checkCancellation()
            let destination = stage.appendingPathComponent(file.path)
            try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            let prior = completed
            let transfer = RuntimeDownloadProgress(destination: destination, resourceTimeout: 1800) { update in
                progress(LocalSpeechMessage(progress: Double(prior + (update.downloaded ?? 0)) / Double(model.bytes),
                    phase: "downloading", downloaded: prior + (update.downloaded ?? 0), total: model.bytes,
                    speed: update.speed))
            }
            try await transfer.download(file.url)
            try verify(file, at: destination)
            completed += file.bytes
        }
        try Task.checkCancellation()
        try model.fingerprint.write(to: stage.appendingPathComponent("ready.json"), atomically: true, encoding: .utf8)
        let destination = directory(profile, root: root)
        try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try publish(stage, at: destination)
        progress(LocalSpeechMessage(progress: 1, phase: "ready", downloaded: completed, total: model.bytes))
    }

    static func publish(_ stage: URL, at destination: URL) throws {
        if FileManager.default.fileExists(atPath: destination.path) {
            guard renameatx_np(AT_FDCWD, stage.path, AT_FDCWD, destination.path, UInt32(RENAME_SWAP)) == 0 else {
                throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
            }
        } else {
            try FileManager.default.moveItem(at: stage, to: destination)
        }
    }
}
