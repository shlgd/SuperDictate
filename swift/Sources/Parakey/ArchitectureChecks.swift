import Foundation

#if DEBUG
enum ArchitectureChecks {
    static func run() throws {
        func require(_ condition: @autoclosure () -> Bool, _ message: String) throws {
            if !condition() { throw NSError(domain: "SuperDictate.Architecture", code: 1,
                userInfo: [NSLocalizedDescriptionKey: message]) }
        }
        var snapshot = AgentRuntimeState(status: "starting", detail: "Loading model", updatedAt: 1,
            pid: 1, isReady: false, isRecording: false, isTranscribing: false,
            speechModelReady: false, missingPermissions: [], hotkeyName: "⌥", triggerMode: "hold")
        try require(snapshot.activity == .starting, "An unprepared model must not appear ready")
        try require(HistoryControlState.runtime(nil, language: .english).status == "Preparing dictation",
            "A missing snapshot must not imply readiness")
        snapshot.status = "ready"
        snapshot.isReady = true
        try require(snapshot.activity == .starting, "Readiness requires a loaded speech model")
        snapshot.speechModelReady = true
        try require(snapshot.activity == .ready, "A fully prepared runtime must be ready")
        try require(HistoryControlState.runtime(snapshot, language: .russian).status == "Готово к диктовке",
            "Ready state must reach the Russian interface")
        snapshot.isRecording = true
        try require(snapshot.activity == .recording && snapshot.activity.blocksRuntimeActions,
            "Recording must block restart and pause actions")
        snapshot.isRecording = false
        snapshot.isTranscribing = true
        try require(snapshot.activity == .transcribing && snapshot.activity.blocksRuntimeActions,
            "Transcription must block runtime actions")
        snapshot.isTranscribing = false
        snapshot.status = "paused"
        snapshot.isReady = false
        snapshot.missingPermissions = ["Microphone"]
        let paused = HistoryControlState.runtime(snapshot, language: .english)
        try require(snapshot.activity == .paused && !paused.running && !paused.busy,
            "Pause must keep history available even when microphone permission is missing")
        snapshot.status = "needs_permissions"
        try require(snapshot.activity == .needsPermissions, "Missing permission must not imply readiness")
        snapshot.isPreparing = true
        try require(HistoryControlState.runtime(snapshot, language: .english).busy,
            "Missing permissions must not enable runtime actions during model preparation")
        snapshot.isPreparing = false
        try require(!HistoryControlState.runtime(snapshot, language: .english).busy,
            "Waiting for permission after preparation must allow runtime controls")
        snapshot.missingPermissions = []
        snapshot.status = "error"
        try require(snapshot.activity == .failed, "Startup failures must remain visible")
        snapshot.status = "stopped"
        try require(snapshot.activity == .stopped && snapshot.activity.blocksRuntimeActions,
            "A terminated runtime must not advertise ready controls")
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(AgentRuntimeState.self, from: data)
        try require(decoded.activity == .stopped && decoded.hotkeyName == snapshot.hotkeyName,
            "Diagnostic snapshots must retain their existing format")
        var legacy = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        legacy.removeValue(forKey: "isPreparing")
        legacy["status"] = "starting"
        let legacySnapshot = try JSONDecoder().decode(AgentRuntimeState.self,
            from: JSONSerialization.data(withJSONObject: legacy))
        try require(legacySnapshot.isPreparing == nil && legacySnapshot.isPreparingRuntime,
            "Snapshots from older versions must retain startup guards")
        if AppDistribution.isAppStore {
            try require(!AppDistribution.allowsSelfUpdates && !AppDistribution.usesLaunchAgent
                && !AppDistribution.allowsExternalRuntime && !AppDistribution.allowsFocusedFieldAccess,
                "The Store channel must not enable direct-distribution mechanisms")
        }
        let suite = "com.local.superdictate.self-test.bookmarks.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = Settings(defaults: defaults)
        settings.audioFileTranscriptionOutputDirectory = "/tmp/first-output"
        settings.audioFileOutputBookmark = Data("saved folder grant".utf8)
        let reopened = Settings(defaults: UserDefaults(suiteName: suite)!)
        try require(reopened.audioFileOutputBookmark == settings.audioFileOutputBookmark,
            "Folder bookmark must survive reopening settings")
        settings.audioFileTranscriptionOutputDirectory = "/tmp/first-output/"
        try require(settings.audioFileOutputBookmark != nil, "Saving the same folder must retain its bookmark")
        settings.audioFileTranscriptionOutputDirectory = "/tmp/second-output"
        try require(settings.audioFileOutputBookmark == nil, "Changing folders must invalidate the previous grant")
        settings.transcriptCorrectionsSyncFile = "/tmp/first.superdictate-corrections"
        settings.correctionsSyncBookmark = Data("saved file grant".utf8)
        settings.transcriptCorrectionsSyncFile = ""
        try require(settings.correctionsSyncBookmark == nil, "Unlinking correction sync must forget its grant")
    }
}
#endif
