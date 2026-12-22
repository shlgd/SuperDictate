import Foundation

enum AppDistribution {
    #if APP_STORE
    static let isAppStore = true
    #else
    static let isAppStore = false
    #endif

    static var allowsSelfUpdates: Bool { !isAppStore }
    static var allowsExternalRuntime: Bool { !isAppStore }
    static var allowsAICleanup: Bool { !isAppStore }
    static var allowsFocusedFieldAccess: Bool { !isAppStore }
    static var allowsSystemAudioMute: Bool { !isAppStore }
    static var usesLaunchAgent: Bool { !isAppStore }

    static var information: [String: Any] {
        [
            "channel": isAppStore ? "app-store" : "direct",
            "bundleIdentifier": "com.local.superdictate",
            "sandboxRequired": isAppStore,
            "selfUpdates": allowsSelfUpdates,
            "externalRuntime": allowsExternalRuntime,
            "aiCleanup": allowsAICleanup,
            "focusedFieldAccess": allowsFocusedFieldAccess,
            "launchAgent": usesLaunchAgent,
        ]
    }
}
