import AppKit

@MainActor
final class PrivacyPolicyController: NSObject, NSWindowDelegate {
    static let shared = PrivacyPolicyController()
    private var window: NSWindow?

    func show(language: InterfaceLanguage) {
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: 520),
            styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.title = localizedText("Конфиденциальность SuperDictate", "SuperDictate Privacy", language: language)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.level = .floating
        window.minSize = NSSize(width: 440, height: 300)
        let scroll = NSScrollView(frame: window.contentView!.bounds)
        scroll.autoresizingMask = [.width, .height]
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        let text = NSTextView(frame: scroll.bounds)
        text.isEditable = false
        text.isSelectable = true
        text.isVerticallyResizable = true
        text.isHorizontallyResizable = false
        text.autoresizingMask = [.width]
        text.textContainer?.widthTracksTextView = true
        text.textContainerInset = NSSize(width: 24, height: 24)
        let document = Bundle.main.url(forResource: "PRIVACY", withExtension: "md")
        let source = document.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            ?? "Privacy information is unavailable in this build. Contact https://github.com/shlgd/SuperDictate/issues."
        let body = NSMutableAttributedString()
        for line in source.components(separatedBy: .newlines) {
            let heading = line.hasPrefix("#")
            let content = heading ? line.drop(while: { $0 == "#" || $0 == " " }).description : line
            let style = NSMutableParagraphStyle()
            style.paragraphSpacing = heading ? 8 : 5
            body.append(NSAttributedString(string: content + "\n", attributes: [
                .font: NSFont.systemFont(ofSize: heading ? 16 : 13, weight: heading ? .semibold : .regular),
                .foregroundColor: NSColor.labelColor,
                .paragraphStyle: style,
            ]))
        }
        text.textStorage?.setAttributedString(body)
        text.checkTextInDocument(nil)
        scroll.documentView = text
        window.contentView = scroll
        window.center()
        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
    }
}
