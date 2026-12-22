import AppKit

@MainActor
final class AppActivation: NSObject {
    static let request = Notification.Name("com.local.superdictate.app-command")
    static let acknowledgement = Notification.Name("com.local.superdictate.app-command-ack")
    static let commands: Set<String> = ["showHistory", "hideHistory", "pause", "resume", "restart", "status", "quit", "previewTopCapsule"]
    private let identifier = UUID().uuidString
    private var response: String?

    override init() {
        super.init()
        #if !APP_STORE
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(receive(_:)),
            name: Self.acknowledgement, object: identifier)
        #endif
    }

    @objc private func receive(_ notification: Notification) {
        #if !APP_STORE
        response = notification.userInfo?["result"] as? String
        #endif
    }

    static func forward(_ command: String, timeout: TimeInterval = 8) -> String? {
        #if APP_STORE
        return nil
        #else
        guard commands.contains(command) else { return nil }
        let activation = AppActivation()
        defer { DistributedNotificationCenter.default().removeObserver(activation) }
        let deadline = Date().addingTimeInterval(timeout)
        while activation.response == nil, Date() < deadline {
            DistributedNotificationCenter.default().postNotificationName(request, object: activation.identifier,
                userInfo: ["command": command], deliverImmediately: true)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.15))
        }
        return activation.response
        #endif
    }

    static func reply(to notification: Notification, result: String) {
        #if !APP_STORE
        guard let identifier = notification.object as? String else { return }
        DistributedNotificationCenter.default().postNotificationName(acknowledgement, object: identifier,
            userInfo: ["result": result], deliverImmediately: true)
        #endif
    }

}
