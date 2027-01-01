import Foundation

struct AgentRuntimeState: Codable, Sendable {
    var status: String
    var detail: String
    var updatedAt: TimeInterval
    var pid: Int32
    var isReady: Bool
    var isRecording: Bool
    var isTranscribing: Bool
    var speechModelReady: Bool
    var missingPermissions: [String]
    var hotkeyName: String
    var triggerMode: String
    var downloadProgressFraction: Double?
    var modelDownloadPhase: String?
    var modelDownloadedBytes: Int64?
    var modelDownloadTotalBytes: Int64?
    var modelDownloadBytesPerSecond: Double?
    var modelDownloadEstimatedSecondsRemaining: Double?
    var modelDownloadProgressUpdatedAt: TimeInterval?
    var activeSpeechModel: String? = nil
    var isPreparing: Bool? = nil

    var isPreparingRuntime: Bool { isPreparing ?? (status == "starting") }

    var activity: DictationActivity {
        if status == "stopping" || status == "stopped" { return .stopped }
        if isRecording { return .recording }
        if isTranscribing { return .transcribing }
        if status == "paused" { return .paused }
        if !missingPermissions.isEmpty || status == "needs_permissions" { return .needsPermissions }
        if status == "error" { return .failed }
        if isReady && speechModelReady { return .ready }
        return .starting
    }
}

enum DictationActivity: String, CaseIterable, Sendable {
    case starting
    case needsPermissions
    case ready
    case recording
    case transcribing
    case paused
    case failed
    case stopped

    var blocksRuntimeActions: Bool {
        self == .starting || self == .recording || self == .transcribing || self == .stopped
    }
}

enum AgentRuntimeStateStore {
    static var url: URL {
        (try? superDictateApplicationSupportDirectory()
            .appendingPathComponent(AGENT_STATUS_FILE_NAME)) ??
        FileManager.default.temporaryDirectory.appendingPathComponent(AGENT_STATUS_FILE_NAME)
    }

    static func write(_ state: AgentRuntimeState) {
        do {
            let data = try JSONEncoder().encode(state)
            try data.write(to: url, options: [.atomic])
        } catch {
            log("agent state write failed: \(error.localizedDescription)")
        }
    }

    static func read() -> AgentRuntimeState? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(AgentRuntimeState.self, from: data)
    }
}
