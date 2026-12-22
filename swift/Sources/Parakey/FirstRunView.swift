import AppKit

struct FirstRunPresentation: Equatable {
    enum Step: Int { case permissions, model, trial }
    var step = Step.permissions
    var language = InterfaceLanguage.russian
    var permission = Permission.microphone
    var permissionRequested = false
    var modelName = ""
    var preparing = false
    var progress: Double?
    var progressDetail = ""
    var failure = ""
    var keys: [String] = []
    var shortcutName = ""
    var instruction = ""
    var recording = false
    var transcribing = false
}

@MainActor
final class FirstRunView: NSView {
    var onContinue: (() -> Void)?
    var onLater: (() -> Void)?
    var onSettings: (() -> Void)?
    let trialField = NSTextField(string: "")
    private(set) var presentation: FirstRunPresentation?
    private(set) var primaryButton = NSButton()
    private let title = NSTextField(labelWithString: "")
    private let subtitle = NSTextField(labelWithString: "")
    private let steps = NSStackView()
    private let heading = NSTextField(labelWithString: "")
    private let detail = NSTextField(wrappingLabelWithString: "")
    private let progress = NSProgressIndicator()
    private let progressDetail = NSTextField(labelWithString: "")
    private let keycaps = NSStackView()
    private let shortcutLabel = NSTextField(labelWithString: "")
    private let settingsButton = NSButton()
    private let laterButton = NSButton()
    private let body = NSStackView()
    private let footer = NSStackView()
    private var renderedKeys: [String] = []
    private var renderedLanguage: InterfaceLanguage?
    private var renderedStep: FirstRunPresentation.Step?

    override init(frame: NSRect) {
        super.init(frame: frame)
        title.font = .systemFont(ofSize: 24, weight: .semibold)
        subtitle.font = .systemFont(ofSize: 12)
        subtitle.textColor = .secondaryLabelColor
        heading.font = .systemFont(ofSize: 17, weight: .semibold)
        detail.font = .systemFont(ofSize: 13)
        detail.textColor = .secondaryLabelColor
        detail.maximumNumberOfLines = 3
        progress.style = .bar
        progress.controlSize = .small
        progress.minValue = 0
        progress.maxValue = 1
        progressDetail.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        progressDetail.textColor = .secondaryLabelColor
        progressDetail.lineBreakMode = .byTruncatingTail
        steps.orientation = .horizontal
        steps.spacing = 20
        steps.alignment = .centerY
        keycaps.orientation = .horizontal
        keycaps.spacing = 5
        keycaps.alignment = .centerY
        shortcutLabel.font = .systemFont(ofSize: 12)
        shortcutLabel.textColor = .secondaryLabelColor
        trialField.font = .systemFont(ofSize: 14)
        trialField.isBezeled = true
        trialField.bezelStyle = .roundedBezel
        trialField.isEditable = true
        trialField.isSelectable = true
        trialField.setAccessibilityIdentifier("first-run-trial")
        settingsButton.bezelStyle = .inline
        settingsButton.isBordered = false
        settingsButton.target = self
        settingsButton.action = #selector(openSettings(_:))
        primaryButton.bezelStyle = .rounded
        primaryButton.controlSize = .large
        primaryButton.target = self
        primaryButton.action = #selector(continueClicked(_:))
        primaryButton.setAccessibilityIdentifier("first-run-continue")
        laterButton.bezelStyle = .inline
        laterButton.isBordered = false
        laterButton.target = self
        laterButton.action = #selector(laterClicked(_:))
        let header = NSStackView(views: [title, subtitle])
        header.orientation = .vertical
        header.alignment = .leading
        header.spacing = 5
        body.orientation = .vertical
        body.alignment = .leading
        body.spacing = 8
        for view in [heading, detail, keycaps, progress, progressDetail, trialField, settingsButton] {
            body.addArrangedSubview(view)
        }
        let spacer = NSView()
        footer.orientation = .horizontal
        footer.alignment = .centerY
        footer.spacing = 12
        footer.addArrangedSubview(laterButton)
        footer.addArrangedSubview(spacer)
        footer.addArrangedSubview(primaryButton)
        for view in [header, steps, body, footer] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        for view in [detail, progress, progressDetail, trialField] {
            view.translatesAutoresizingMaskIntoConstraints = false
            view.widthAnchor.constraint(equalTo: body.widthAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 26),
            header.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -26),
            header.topAnchor.constraint(equalTo: topAnchor, constant: 22),
            steps.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            steps.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 14),
            steps.trailingAnchor.constraint(lessThanOrEqualTo: header.trailingAnchor),
            body.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            body.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            body.topAnchor.constraint(equalTo: steps.bottomAnchor, constant: 14),
            body.bottomAnchor.constraint(lessThanOrEqualTo: footer.topAnchor, constant: -16),
            footer.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            footer.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            footer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -22),
            footer.heightAnchor.constraint(equalToConstant: 32),
            progress.heightAnchor.constraint(equalToConstant: 5),
            trialField.heightAnchor.constraint(equalToConstant: 34),
        ])
    }

    override var isFlipped: Bool { true }

    func update(_ state: FirstRunPresentation) {
        guard state != presentation else { return }
        presentation = state
        func text(_ russian: String, _ english: String) -> String {
            localizedText(russian, english, language: state.language)
        }
        title.stringValue = text("Настроим диктовку", "Set up dictation")
        subtitle.stringValue = text("Речь распознаётся на вашем Mac. Аудио остаётся на устройстве.",
                                    "Speech is recognized on your Mac. Audio stays on your device.")
        laterButton.title = state.preparing || state.step == .trial ? text("Скрыть", "Hide") : text("Позже", "Later")
        settingsButton.title = state.step == .model ? text("Другие модели", "Other models") : text("Изменить клавишу", "Change shortcut")
        trialField.placeholderString = text("Надиктуйте короткую фразу — текст появится здесь", "Dictate a short phrase — your text will appear here")
        trialField.setAccessibilityLabel(text("Пробная диктовка", "Try dictation"))
        if renderedStep != state.step || renderedLanguage != state.language {
            for view in steps.arrangedSubviews { steps.removeArrangedSubview(view); view.removeFromSuperview() }
            let labels = [text("Доступ", "Permissions"), text("Модель", "Model"), text("Проба", "Try it")]
            for (index, label) in labels.enumerated() {
                let row = NSStackView()
                row.orientation = .horizontal
                row.alignment = .centerY
                row.spacing = 6
                let symbol = index < state.step.rawValue ? "checkmark.circle.fill" : "circle"
                let icon = NSImageView()
                icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
                icon.symbolConfiguration = .init(pointSize: 12, weight: .medium)
                icon.contentTintColor = index <= state.step.rawValue ? .controlAccentColor : .secondaryLabelColor
                let caption = NSTextField(labelWithString: label)
                caption.font = .systemFont(ofSize: 12, weight: index == state.step.rawValue ? .semibold : .regular)
                caption.textColor = index == state.step.rawValue ? .labelColor : .secondaryLabelColor
                row.addArrangedSubview(icon)
                row.addArrangedSubview(caption)
                steps.addArrangedSubview(row)
            }
            renderedStep = state.step
            renderedLanguage = state.language
        }
        let trial = state.step == .trial
        keycaps.isHidden = !trial
        trialField.isHidden = !trial
        settingsButton.isHidden = state.step == .permissions
        progress.isHidden = state.step != .model || !state.preparing
        progressDetail.isHidden = state.step != .model || state.progressDetail.isEmpty
        primaryButton.isEnabled = !state.preparing && !state.recording && !state.transcribing
        primaryButton.toolTip = nil
        if state.keys != renderedKeys {
            for view in keycaps.arrangedSubviews { keycaps.removeArrangedSubview(view); view.removeFromSuperview() }
            for key in state.keys { keycaps.addArrangedSubview(HistoryKeycapView(key)) }
            keycaps.addArrangedSubview(shortcutLabel)
            renderedKeys = state.keys
        }
        shortcutLabel.stringValue = state.shortcutName
        shortcutLabel.toolTip = state.shortcutName
        keycaps.setAccessibilityLabel(state.shortcutName)
        progress.isIndeterminate = state.progress == nil
        progress.doubleValue = min(max(state.progress ?? 0, 0), 1)
        if state.preparing && state.progress == nil { progress.startAnimation(nil) }
        else { progress.stopAnimation(nil) }
        progressDetail.stringValue = state.progressDetail
        progressDetail.toolTip = state.progressDetail
        detail.toolTip = nil
        switch state.step {
        case .permissions:
            switch state.permission {
            case .microphone:
                heading.stringValue = text("Разрешите доступ к микрофону", "Allow microphone access")
                detail.stringValue = text("Он нужен для записи вашей речи. Между диктовками приложение освобождает микрофон.",
                                          "Record your speech when you dictate. The microphone is released between recordings.")
            case .accessibility:
                heading.stringValue = text("Разрешите вставку текста", "Allow text insertion")
                detail.stringValue = text("macOS запрашивает универсальный доступ, чтобы приложение могло вставлять результат в активное поле.",
                                          "macOS requests Accessibility access so the app can insert the result into the active text field.")
            case .inputMonitoring:
                heading.stringValue = text("Разрешите горячие клавиши", "Allow keyboard shortcuts")
                detail.stringValue = text("Мониторинг ввода нужен, чтобы клавиша диктовки работала в других приложениях. Нажатия не сохраняются.",
                                          "Input Monitoring lets your dictation shortcut work in other apps. Keystrokes are not stored.")
            }
            primaryButton.title = state.permissionRequested
                ? text("Открыть Системные настройки", "Open System Settings") : text("Разрешить", "Allow")
        case .model:
            heading.stringValue = state.preparing ? text("Подготавливаем распознавание", "Preparing dictation")
                : state.failure.isEmpty ? text("Подготовим модель", "Prepare your speech model")
                : text("Не удалось подготовить модель", "Could not prepare the speech model")
            detail.stringValue = state.failure.isEmpty
                ? text("Модель: \(state.modelName). Для первого скачивания нужен интернет. Затем диктовка работает локально.",
                       "Model: \(state.modelName). The initial download needs internet. Dictation then works locally.")
                : state.failure
            detail.toolTip = state.failure.isEmpty ? nil : state.failure
            primaryButton.title = state.preparing ? text("Подготовка…", "Preparing…")
                : state.failure.isEmpty ? text("Подготовить модель", "Prepare model") : text("Повторить", "Try again")
        case .trial:
            heading.stringValue = state.recording ? text("Слушаем вас", "Listening")
                : state.transcribing ? text("Преобразуем речь в текст", "Turning speech into text")
                : text("Попробуйте голосом", "Try your voice")
            detail.stringValue = state.instruction
            primaryButton.title = text("Открыть историю", "Open history")
        }
        setAccessibilityLabel(title.stringValue)
        needsLayout = true
    }

    @objc private func continueClicked(_ sender: NSButton) { onContinue?() }
    @objc private func laterClicked(_ sender: NSButton) { onLater?() }
    @objc private func openSettings(_ sender: NSButton) { onSettings?() }
    required init?(coder: NSCoder) { nil }
}
