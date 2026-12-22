import AppKit

enum SettingsSection: Int, CaseIterable {
    case general, dictation, models, appearance, privacy, aiCleanup, about

    static var available: [Self] { [.dictation, .appearance, .general] }

    var tab: Self {
        switch self {
        case .models, .aiCleanup: .dictation
        case .privacy, .about: .general
        default: self
        }
    }

    func title(_ language: InterfaceLanguage) -> String {
        switch self {
        case .general: localizedText("Приложение", "Application", language: language)
        case .dictation: localizedText("Диктовка", "Dictation", language: language)
        case .models: localizedText("Модели", "Models", language: language)
        case .appearance: localizedText("Оформление", "Appearance", language: language)
        case .privacy: localizedText("Доступ и данные", "Privacy & access", language: language)
        case .aiCleanup: localizedText("AI-чистка", "AI cleanup", language: language)
        case .about: localizedText("О приложении", "About", language: language)
        }
    }

    var symbol: String {
        switch tab {
        case .dictation: "waveform"
        case .appearance: "paintpalette"
        default: "slider.horizontal.3"
        }
    }
}

@MainActor
final class SettingsWorkspaceView: NSView {
    let scrollView = NSScrollView()
    let actionsContainer = NSStackView()
    let section: SettingsSection
    var onSelectSection: ((SettingsSection) -> Void)?

    static let background = NSColor(name: "SettingsBackground") { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedWhite: 0.10, alpha: 1)
            : NSColor(calibratedRed: 0.949, green: 0.949, blue: 0.969, alpha: 1)
    }

    static let groupBackground = NSColor(name: "SettingsGroup") { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedWhite: 0.16, alpha: 1) : .white
    }

    init(frame: NSRect, section: SettingsSection, language: InterfaceLanguage, body: NSView, actions: NSView) {
        self.section = section
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 16
        layer?.masksToBounds = true
        let title = Self.label(localizedText("Настройки", "Settings", language: language), size: 12, weight: .medium)
        title.translatesAutoresizingMaskIntoConstraints = false
        addSubview(title)
        let navigationBackground = SettingsColorView(color: .labelColor.withAlphaComponent(0.035), radius: 10)
        navigationBackground.translatesAutoresizingMaskIntoConstraints = false
        addSubview(navigationBackground)
        let navigation = NSStackView()
        navigation.orientation = .horizontal
        navigation.alignment = .centerY
        navigation.distribution = .fillEqually
        navigation.spacing = 2
        navigation.translatesAutoresizingMaskIntoConstraints = false
        navigationBackground.addSubview(navigation)
        for item in SettingsSection.available {
            let button = SettingsNavigationButton(title: item.title(language), symbol: item.symbol)
            button.tag = item.rawValue
            button.identifier = NSUserInterfaceItemIdentifier("settings.section.\(item)")
            button.state = item == section.tab ? .on : .off
            button.target = self
            button.action = #selector(selectSection(_:))
            navigation.addArrangedSubview(button)
            button.heightAnchor.constraint(equalToConstant: 32).isActive = true
        }
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.drawsBackground = false
        scrollView.contentView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        let document = SettingsFlippedView()
        document.translatesAutoresizingMaskIntoConstraints = false
        body.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(body)
        scrollView.documentView = document
        addSubview(scrollView)
        actionsContainer.orientation = .vertical
        actionsContainer.alignment = .leading
        actionsContainer.translatesAutoresizingMaskIntoConstraints = false
        actions.translatesAutoresizingMaskIntoConstraints = false
        actionsContainer.addArrangedSubview(actions)
        addSubview(actionsContainer)
        let divider = NSBox()
        divider.boxType = .separator
        divider.translatesAutoresizingMaskIntoConstraints = false
        addSubview(divider)
        NSLayoutConstraint.activate([
            title.centerXAnchor.constraint(equalTo: centerXAnchor),
            title.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            navigationBackground.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            navigationBackground.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            navigationBackground.topAnchor.constraint(equalTo: topAnchor, constant: 32),
            navigation.leadingAnchor.constraint(equalTo: navigationBackground.leadingAnchor, constant: 3),
            navigation.trailingAnchor.constraint(equalTo: navigationBackground.trailingAnchor, constant: -3),
            navigation.topAnchor.constraint(equalTo: navigationBackground.topAnchor, constant: 3),
            navigation.bottomAnchor.constraint(equalTo: navigationBackground.bottomAnchor, constant: -3),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: navigationBackground.bottomAnchor, constant: 12),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -50),
            divider.leadingAnchor.constraint(equalTo: leadingAnchor),
            divider.trailingAnchor.constraint(equalTo: trailingAnchor),
            divider.topAnchor.constraint(equalTo: scrollView.bottomAnchor),
            actionsContainer.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            actionsContainer.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            actionsContainer.centerYAnchor.constraint(equalTo: bottomAnchor, constant: -25),
            actions.widthAnchor.constraint(equalTo: actionsContainer.widthAnchor),
            document.leadingAnchor.constraint(equalTo: scrollView.contentView.leadingAnchor),
            document.topAnchor.constraint(equalTo: scrollView.contentView.topAnchor),
            document.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),
            body.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 16),
            body.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -16),
            body.topAnchor.constraint(equalTo: document.topAnchor, constant: 8),
            body.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -18),
        ])
    }

    required init?(coder: NSCoder) { nil }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() { layer?.backgroundColor = Self.background.cgColor }

    @objc private func selectSection(_ sender: NSButton) {
        guard let section = SettingsSection(rawValue: sender.tag) else { return }
        guard section != self.section else { sender.state = .on; return }
        onSelectSection?(section)
    }

    static func label(_ value: String, size: CGFloat, weight: NSFont.Weight = .regular,
                      color: NSColor = .labelColor) -> NSTextField {
        let label = NSTextField(labelWithString: value)
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = color
        label.lineBreakMode = .byWordWrapping
        label.maximumNumberOfLines = 0
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return label
    }

    static func note(_ value: String) -> NSView {
        let text = label(value, size: 11, color: .secondaryLabelColor)
        text.preferredMaxLayoutWidth = 374
        let container = NSView()
        text.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(text)
        NSLayoutConstraint.activate([
            text.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            text.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            text.topAnchor.constraint(equalTo: container.topAnchor),
            text.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        return container
    }

    static func shortcutName(_ value: String) -> String {
        [("Command", "⌘"), ("Option", "⌥"), ("Control", "⌃"), ("Shift", "⇧")]
            .reduce(value) { result, pair in result.replacingOccurrences(of: pair.0, with: pair.1) }
    }

    static func row(_ title: String, control: NSView, detail: String? = nil,
                    symbol: String? = nil, color: NSColor = .systemGray) -> NSView {
        let row = NSStackView()
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 9
        if let symbol {
            let icon = SettingsColorView(color: color, radius: 6)
            let image = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
            image.symbolConfiguration = .init(pointSize: 12, weight: .medium)
            image.contentTintColor = .white
            image.imageScaling = .scaleProportionallyUpOrDown
            image.translatesAutoresizingMaskIntoConstraints = false
            icon.addSubview(image)
            NSLayoutConstraint.activate([
                icon.widthAnchor.constraint(equalToConstant: 22),
                icon.heightAnchor.constraint(equalToConstant: 22),
                image.centerXAnchor.constraint(equalTo: icon.centerXAnchor),
                image.centerYAnchor.constraint(equalTo: icon.centerYAnchor),
                image.widthAnchor.constraint(equalToConstant: 14),
                image.heightAnchor.constraint(equalToConstant: 14),
            ])
            row.addArrangedSubview(icon)
        }
        let text = NSStackView(views: [label(title, size: 13)])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 3
        text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        if let detail { text.addArrangedSubview(label(detail, size: 11, color: .secondaryLabelColor)) }
        row.addArrangedSubview(text)
        row.addArrangedSubview(NSView())
        row.addArrangedSubview(control)
        control.setContentHuggingPriority(.required, for: .horizontal)
        return row
    }

    static func page(_ sections: [NSView]) -> NSStackView {
        let stack = NSStackView(views: sections)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        for section in sections { section.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true }
        return stack
    }

    static func group(_ rows: [NSView], title: String? = nil) -> NSView {
        let content = NSStackView()
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 0
        content.translatesAutoresizingMaskIntoConstraints = false
        let background = SettingsColorView(color: groupBackground, radius: 12)
        background.addSubview(content)
        for (index, row) in rows.enumerated() {
            if index > 0 {
                let line = NSBox()
                line.boxType = .separator
                content.addArrangedSubview(line)
                line.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
            }
            let wrapper = NSView()
            row.translatesAutoresizingMaskIntoConstraints = false
            wrapper.addSubview(row)
            content.addArrangedSubview(wrapper)
            NSLayoutConstraint.activate([
                wrapper.widthAnchor.constraint(equalTo: content.widthAnchor),
                wrapper.heightAnchor.constraint(greaterThanOrEqualToConstant: 45),
                row.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 12),
                row.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor, constant: -12),
                row.topAnchor.constraint(equalTo: wrapper.topAnchor, constant: 8),
                row.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor, constant: -8),
            ])
        }
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: background.trailingAnchor),
            content.topAnchor.constraint(equalTo: background.topAnchor),
            content.bottomAnchor.constraint(equalTo: background.bottomAnchor),
        ])
        guard let title else { return background }
        let heading = label(title.uppercased(), size: 11, color: .secondaryLabelColor)
        let headingRow = NSView()
        heading.translatesAutoresizingMaskIntoConstraints = false
        headingRow.addSubview(heading)
        NSLayoutConstraint.activate([
            heading.leadingAnchor.constraint(equalTo: headingRow.leadingAnchor, constant: 12),
            heading.trailingAnchor.constraint(equalTo: headingRow.trailingAnchor, constant: -12),
            heading.topAnchor.constraint(equalTo: headingRow.topAnchor),
            heading.bottomAnchor.constraint(equalTo: headingRow.bottomAnchor),
        ])
        let section = NSStackView(views: [headingRow, background])
        section.orientation = .vertical
        section.alignment = .leading
        section.spacing = 6
        headingRow.widthAnchor.constraint(equalTo: section.widthAnchor).isActive = true
        background.widthAnchor.constraint(equalTo: section.widthAnchor).isActive = true
        return section
    }

    static func export(_ view: NSView, to url: URL) throws {
        let source = (view as? SpotlightPanelSurface)?.contentView.subviews.first ?? view
        let image = NSImage(size: source.bounds.size)
        source.effectiveAppearance.performAsCurrentDrawingAppearance {
            image.lockFocus()
            background.setFill()
            source.bounds.fill()
            if let bitmap = source.bitmapImageRepForCachingDisplay(in: source.bounds) {
                source.cacheDisplay(in: source.bounds, to: bitmap)
                let rendered = NSImage(size: source.bounds.size)
                rendered.addRepresentation(bitmap)
                rendered.draw(in: source.bounds)
            }
            image.unlockFocus()
        }
        guard let tiff = image.tiffRepresentation,
              let data = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "SuperDictate.Settings", code: 1)
        }
        try data.write(to: url)
    }
}

@MainActor
private final class SettingsFlippedView: NSView {
    nonisolated override var isFlipped: Bool { true }
}

@MainActor
private final class SettingsColorView: NSView {
    private let color: NSColor

    init(color: NSColor, radius: CGFloat) {
        self.color = color
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = radius
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) { nil }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() { layer?.backgroundColor = color.cgColor }
}

@MainActor
private final class SettingsNavigationButton: NSButton {
    private let caption = NSTextField(labelWithString: "")
    private let glyph = NSImageView()
    private var hovered = false
    private var tracking: NSTrackingArea?

    init(title: String, symbol: String) {
        super.init(frame: .zero)
        self.title = title
        font = .systemFont(ofSize: 12, weight: .medium)
        setButtonType(.toggle)
        isBordered = false
        setAccessibilityLabel(title)
        glyph.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        glyph.symbolConfiguration = .init(pointSize: 13, weight: .regular)
        glyph.imageScaling = .scaleProportionallyUpOrDown
        glyph.contentTintColor = .secondaryLabelColor
        glyph.setAccessibilityElement(false)
        glyph.translatesAutoresizingMaskIntoConstraints = false
        caption.stringValue = title
        caption.font = font
        caption.textColor = .secondaryLabelColor
        caption.alignment = .center
        caption.lineBreakMode = .byTruncatingTail
        caption.setAccessibilityElement(false)
        let content = NSStackView(views: [glyph, caption])
        content.orientation = .horizontal
        content.alignment = .centerY
        content.spacing = 6
        content.setAccessibilityElement(false)
        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)
        NSLayoutConstraint.activate([
            glyph.widthAnchor.constraint(equalToConstant: 14),
            glyph.heightAnchor.constraint(equalToConstant: 14),
            content.centerXAnchor.constraint(equalTo: centerXAnchor),
            content.centerYAnchor.constraint(equalTo: centerYAnchor),
            content.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 6),
            content.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -6),
        ])
    }

    required init?(coder: NSCoder) { nil }
    override var alignmentRectInsets: NSEdgeInsets { NSEdgeInsetsZero }
    override var intrinsicContentSize: NSSize { NSSize(width: 128, height: 32) }
    override var state: NSControl.StateValue {
        didSet {
            caption.textColor = state == .on ? .labelColor : .secondaryLabelColor
            glyph.contentTintColor = caption.textColor
            needsDisplay = true
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let next = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self)
        addTrackingArea(next)
        tracking = next
    }

    override func mouseEntered(with event: NSEvent) { hovered = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovered = false; needsDisplay = true }

    override func draw(_ dirtyRect: NSRect) {
        if state == .on || hovered || isHighlighted {
            NSColor.labelColor.withAlphaComponent(state == .on ? 0.095 : 0.04).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 7, yRadius: 7).fill()
        }
    }

    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() {
        NSColor.black.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 7, yRadius: 7).fill()
    }
}
