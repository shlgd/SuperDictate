import AppKit

struct HistoryShortcutHint: Equatable {
    var title: String
    var keys: [String]
    var accessibilityLabel: String
}

struct HistoryControlState: Equatable {
    enum Health { case ready, attention, unavailable }
    var health = Health.ready
    var language = InterfaceLanguage.russian
    var notice = ""
    var noticeDetail = ""
    var noticeAction = ""
    var noticeSymbol = "arrow.down.circle"
    var noticeIsPermission = false
    var warning = false
    var canRemind = false
    var status = "Готово к диктовке"
    var detail = ""
    var shortcuts: [HistoryShortcutHint] = []
    var recording = false
    var busy = false
    var running = true
    var showsStatistics = false
    var deferredUpdate = false
    var showsUpdateActions = AppDistribution.allowsSelfUpdates
    var updateTitle = ""
    var updateDetail = ""
    var updateAction = ""
    var updateBusy = false

    mutating func configureShortcuts(dictation: HotkeyChoice,
                                    completion: HotkeyChoice?,
                                    triggerMode: TriggerMode,
                                    primaryCompletion: DictationCompletionBehavior) {
        func text(_ russian: String, _ english: String) -> String {
            localizedText(russian, english, language: language)
        }
        func hint(_ title: String, _ shortcut: HotkeyChoice) -> HistoryShortcutHint {
            HistoryShortcutHint(title: title, keys: hotkeyKeycapLabels(shortcut),
                                accessibilityLabel: localizedHotkeyName(shortcut, language: language))
        }
        shortcuts = []
        if recording {
            if triggerMode == .hold {
                shortcuts.append(hint(text("Отпустить", "Release"), dictation))
            } else {
                shortcuts.append(hint(primaryCompletion.pressesEnter
                    ? text("Вставить + Enter", "Insert + Return") : text("Вставить", "Insert"), dictation))
            }
            if let completion {
                shortcuts.append(hint(primaryCompletion.pressesEnter
                    ? text("Без Enter", "Without Return") : text("С Enter", "With Return"), completion))
            }
        } else if health == .ready && running && !busy {
            shortcuts.append(hint(triggerMode == .hold ? text("Удерживать", "Hold") : text("Начать запись", "Start recording"), dictation))
        }
    }

    var statusColor: NSColor {
        switch health {
        case .ready: return .systemGreen
        case .attention: return .systemOrange
        case .unavailable: return .systemRed
        }
    }

    static func runtime(_ runtime: AgentRuntimeState?, language: InterfaceLanguage) -> Self {
        func text(_ russian: String, _ english: String) -> String {
            localizedText(russian, english, language: language)
        }
        var state = Self()
        state.language = language
        let activity = runtime?.activity ?? .starting
        state.recording = activity == .recording
        state.busy = activity.blocksRuntimeActions || runtime?.isPreparingRuntime == true
        state.running = activity != .paused && activity != .stopped
        state.detail = runtime?.detail ?? ""
        switch activity {
        case .ready, .recording, .transcribing: state.health = .ready
        case .starting, .needsPermissions, .paused: state.health = .attention
        case .failed, .stopped: state.health = .unavailable
        }
        switch activity {
        case .ready:
            state.status = text("Готово к диктовке", "Ready to dictate")
            state.detail = ""
        case .starting:
            state.status = text("Подготовка распознавания", "Preparing dictation")
        case .needsPermissions:
            state.status = text("Нужны разрешения", "Permissions needed")
        case .recording:
            state.status = text("Запись", "Recording")
            state.detail = ""
        case .transcribing:
            state.status = text("Обработка", "Transcribing")
            state.detail = ""
        case .paused:
            state.status = text("Диктовка приостановлена", "Dictation paused")
            state.detail = text("История и настройки доступны", "History and settings remain available")
        case .failed:
            state.status = text("Не удалось запустить диктовку", "Dictation could not start")
        case .stopped:
            state.status = text("Диктовка остановлена", "Dictation stopped")
        }
        return state
    }
}

@MainActor
final class HistoryControlButton: HistoryToolbarActionButton {}

@MainActor
final class HistoryKeycapView: NSView {
    init(_ value: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let label = NSTextField(labelWithString: value)
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .labelColor
        label.alignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 24),
            widthAnchor.constraint(greaterThanOrEqualToConstant: 24),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.25, dy: 0.25), xRadius: 5, yRadius: 5)
        NSColor.labelColor.withAlphaComponent(0.07).setFill()
        shape.fill()
        NSColor.separatorColor.withAlphaComponent(0.4).setStroke()
        shape.lineWidth = 0.5
        shape.stroke()
    }

    override var isOpaque: Bool { false }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); needsDisplay = true }
    required init?(coder: NSCoder) { nil }
}

@MainActor
final class HistoryControlView: NSView {
    enum Action { case notice, remind, restart, stop, update }
    enum Role { case notice, status, update }
    var onAction: ((Action) -> Void)?
    var onHeightChange: (() -> Void)?
    var onHoverChanged: ((Bool) -> Void)?
    private(set) var isHovered = false
    private var hoverTracking: NSTrackingArea?
    private var actionButtons: [HistoryToolbarActionButton] = []
    private(set) var state = HistoryControlState()
    private let content = NSStackView()
    private var height: NSLayoutConstraint!
    private let role: Role
    var preferredHeight: CGFloat { height.constant }
    var preferredWidth: CGFloat { role == .status ? 280 : 320 }

    init(role: Role) {
        self.role = role
        super.init(frame: .zero)
        isHidden = true
        translatesAutoresizingMaskIntoConstraints = false
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 8
        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)
        height = heightAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            height,
            content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: role == .status ? 14 : 12),
            content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: role == .status ? -14 : -12),
            content.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        if role != .notice { widthAnchor.constraint(equalToConstant: preferredWidth).isActive = true }
    }

    required init?(coder: NSCoder) { nil }

    override func updateTrackingAreas() {
        if let hoverTracking { removeTrackingArea(hoverTracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect, .enabledDuringMouseDrag], owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverTracking = area
        super.updateTrackingAreas()
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        onHoverChanged?(true)
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        onHoverChanged?(false)
    }

    func resetHover() {
        isHovered = false
        actionButtons.forEach { $0.clearHover() }
    }

    func update(_ state: HistoryControlState) {
        guard self.state != state || content.arrangedSubviews.isEmpty else { return }
        self.state = state
        render()
    }

    private func button(_ title: String, symbol: String? = nil, tag: Int) -> HistoryControlButton {
        let view = HistoryControlButton(title: title, target: self, action: #selector(clicked(_:)))
        actionButtons.append(view)
        view.tag = tag
        view.font = .systemFont(ofSize: 12)
        view.bezelStyle = .rounded
        view.controlSize = .small
        view.showsHoverDescription = false
        if role == .status {
            view.isBordered = false
            view.normalTintColor = .labelColor
            view.contentTintColor = .labelColor
            view.translatesAutoresizingMaskIntoConstraints = false
            view.heightAnchor.constraint(equalToConstant: 28).isActive = true
        }
        if let symbol {
            view.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            view.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 12, weight: .regular)
            view.imagePosition = .imageLeading
        }
        return view
    }

    private func row(_ views: [NSView]) -> NSStackView {
        let view = NSStackView(views: views)
        view.orientation = .horizontal
        view.alignment = .centerY
        view.spacing = 8
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }

    private func label(_ text: String, secondary: Bool = false) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = .systemFont(ofSize: secondary ? 12 : 13, weight: secondary ? .regular : .medium)
        label.textColor = secondary ? .secondaryLabelColor : .labelColor
        label.maximumNumberOfLines = 2
        label.lineBreakMode = .byTruncatingTail
        return label
    }

    private func append(_ view: NSView) {
        content.addArrangedSubview(view)
        view.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
    }

    private func text(_ russian: String, _ english: String) -> String {
        localizedText(russian, english, language: state.language)
    }

    private func statusAction(_ title: String, symbol: String, tag: Int) -> NSButton {
        let action = button("", symbol: symbol, tag: tag)
        action.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
        action.imagePosition = .imageOnly
        action.setAccessibilityLabel(title)
        action.hoverDescription = title
        action.showsHoverDescription = true
        action.widthAnchor.constraint(equalToConstant: 28).isActive = true
        return action
    }

    private func shortcutRow(_ hint: HistoryShortcutHint) -> (view: NSView, height: CGFloat) {
        let caption = NSTextField(labelWithString: hint.title)
        caption.font = .systemFont(ofSize: 11.5)
        caption.textColor = .secondaryLabelColor
        caption.lineBreakMode = .byTruncatingTail
        caption.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let keys = NSStackView(views: hint.keys.map { HistoryKeycapView($0) })
        keys.orientation = .horizontal
        keys.alignment = .centerY
        keys.spacing = 4
        keys.setAccessibilityElement(true)
        keys.setAccessibilityRole(.staticText)
        keys.setAccessibilityLabel(hint.accessibilityLabel)
        keys.toolTip = hint.accessibilityLabel
        keys.setContentHuggingPriority(.required, for: .horizontal)
        keys.setContentCompressionResistancePriority(.required, for: .horizontal)
        let line = row([])
        if caption.intrinsicContentSize.width + keys.fittingSize.width + 12 > preferredWidth - 28 {
            line.orientation = .vertical
            line.alignment = .leading
            line.spacing = 5
            line.addArrangedSubview(caption)
            line.addArrangedSubview(keys)
            return (line, 43)
        }
        line.addArrangedSubview(caption)
        line.addArrangedSubview(NSView())
        line.addArrangedSubview(keys)
        return (line, 24)
    }

    private func render() {
        actionButtons.forEach { $0.clearHover() }
        actionButtons.removeAll()
        content.arrangedSubviews.forEach { content.removeArrangedSubview($0); $0.removeFromSuperview() }
        let oldHeight = height.constant
        if role == .notice {
            let visible = !state.notice.isEmpty
            height.constant = visible ? (state.noticeDetail.isEmpty ? 52 : 68) : 0
            isHidden = !visible
            wantsLayer = true
            layer?.cornerRadius = 12
            layer?.backgroundColor = (state.warning ? NSColor.systemOrange : NSColor.systemBlue).withAlphaComponent(0.12).cgColor
            if visible {
                let icon = NSImageView()
                icon.image = NSImage(systemSymbolName: state.noticeSymbol, accessibilityDescription: nil)
                icon.contentTintColor = state.warning ? .systemOrange : .systemBlue
                icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 17, weight: .regular)
                let label = NSTextField(labelWithString: state.notice)
                label.font = .systemFont(ofSize: 12.5, weight: .medium)
                label.lineBreakMode = .byTruncatingTail
                label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
                let text = NSStackView(views: [label])
                text.orientation = .vertical
                text.alignment = .leading
                text.spacing = 2
                if !state.noticeDetail.isEmpty {
                    let detail = NSTextField(labelWithString: state.noticeDetail)
                    detail.font = .systemFont(ofSize: 11)
                    detail.textColor = .secondaryLabelColor
                    detail.lineBreakMode = .byTruncatingTail
                    detail.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
                    text.addArrangedSubview(detail)
                }
                let line = row([icon, text, NSView()])
                if !state.noticeAction.isEmpty {
                    let action = button(state.noticeAction, tag: 0)
                    action.isEnabled = state.noticeIsPermission || !state.busy
                    line.addArrangedSubview(action)
                }
                content.addArrangedSubview(line)
                line.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
            }
        } else if role == .update {
            isHidden = state.updateTitle.isEmpty
            height.constant = state.updateTitle.isEmpty ? 0 : (state.updateDetail.isEmpty ? 108 : 144)
            if !isHidden {
                append(label(state.updateTitle))
                if !state.updateDetail.isEmpty { append(label(state.updateDetail, secondary: true)) }
                let actions = row([NSView()])
                if state.canRemind { actions.addArrangedSubview(button(text("Напомнить позже", "Remind later"), tag: 1)) }
                if !state.updateAction.isEmpty {
                    let update = button(state.updateAction, tag: 6)
                    update.isEnabled = !state.busy && !state.updateBusy
                    actions.addArrangedSubview(update)
                }
                append(actions)
            }
        } else {
            isHidden = false
            content.spacing = 10
            let dot = NSImageView()
            dot.image = NSImage(systemSymbolName: "circle.fill", accessibilityDescription: nil)
            dot.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 7, weight: .regular)
            dot.contentTintColor = state.statusColor
            dot.widthAnchor.constraint(equalToConstant: 8).isActive = true
            let status = label(state.status)
            status.font = .systemFont(ofSize: 13, weight: .semibold)
            status.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            let restart = statusAction(text("Перезапустить диктовку", "Restart dictation"), symbol: "arrow.clockwise", tag: 2)
            let stop = statusAction(state.running ? text("Приостановить диктовку", "Pause dictation") : text("Возобновить диктовку", "Resume dictation"),
                                    symbol: state.running ? "pause" : "play", tag: 3)
            restart.isEnabled = !state.busy && state.running
            stop.isEnabled = !state.busy
            for action in [restart, stop] where !action.isEnabled {
                (action as? HistoryToolbarActionButton)?.normalTintColor = .disabledControlTextColor
                action.contentTintColor = .disabledControlTextColor
            }
            let actions = row([stop, restart])
            actions.spacing = 2
            append(row([dot, status, NSView(), actions]))
            height.constant = 56
            if !state.shortcuts.isEmpty {
                let hints = NSStackView()
                hints.orientation = .vertical
                hints.alignment = .leading
                hints.spacing = 6
                var hintHeight: CGFloat = 0
                for hint in state.shortcuts {
                    let line = shortcutRow(hint)
                    hints.addArrangedSubview(line.view)
                    line.view.widthAnchor.constraint(equalTo: hints.widthAnchor).isActive = true
                    hintHeight += line.height
                }
                hintHeight += CGFloat(max(0, state.shortcuts.count - 1)) * 6
                append(hints)
                height.constant += 10 + hintHeight
            } else if !state.detail.isEmpty {
                let detail = label(state.detail, secondary: true)
                detail.toolTip = state.detail
                append(detail)
                let textHeight = (state.detail as NSString).boundingRect(with: NSSize(width: preferredWidth - 28, height: 32),
                    options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: NSFont.systemFont(ofSize: 12)]).height
                height.constant += 10 + min(32, ceil(textHeight))
            }
        }
        if height.constant != oldHeight { onHeightChange?() }
    }

    @objc private func clicked(_ sender: NSButton) {
        switch sender.tag {
        case 0: onAction?(.notice)
        case 1: onAction?(.remind)
        case 2: onAction?(.restart)
        case 3: onAction?(.stop)
        case 6: onAction?(.update)
        default: break
        }
    }
}
