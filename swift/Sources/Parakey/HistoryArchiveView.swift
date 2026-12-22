import AppKit
import QuartzCore

@MainActor
final class HistoryCopyIndicator: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: nil)
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        icon.contentTintColor = .labelColor
        let label = NSTextField(labelWithString: "Скопировано")
        label.font = .systemFont(ofSize: 13, weight: .medium)
        let stack = NSStackView(views: [icon, label])
        stack.spacing = 7
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        setAccessibilityLabel("Скопировано")
    }

    required init?(coder: NSCoder) { nil }
}

@MainActor
final class HistoryArchiveCell: NSTableCellView {
    let titleLabel = NSTextField(wrappingLabelWithString: "")
    private let copyBadge = HistoryCopyIndicator()
    private(set) var showsCopyConfirmation = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        titleLabel.font = .systemFont(ofSize: 14)
        titleLabel.textColor = .labelColor
        titleLabel.maximumNumberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        textField = titleLabel
        addSubview(titleLabel)
        copyBadge.wantsLayer = true
        copyBadge.translatesAutoresizingMaskIntoConstraints = false
        copyBadge.isHidden = true
        copyBadge.alphaValue = 0
        addSubview(copyBadge)
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            copyBadge.centerXAnchor.constraint(equalTo: centerXAnchor),
            copyBadge.centerYAnchor.constraint(equalTo: centerYAnchor),
            copyBadge.widthAnchor.constraint(equalToConstant: 122),
            copyBadge.heightAnchor.constraint(equalToConstant: 20),
        ])
    }

    func showCopyConfirmation(_ visible: Bool) {
        guard showsCopyConfirmation != visible else { return }
        showsCopyConfirmation = visible
        copyBadge.layer?.removeAllAnimations()
        copyBadge.isHidden = !visible
        copyBadge.alphaValue = 0
        guard visible else {
            titleLabel.alphaValue = 1
            return
        }
        layoutSubtreeIfNeeded()
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        NSAnimationContext.runAnimationGroup { context in
            context.duration = reduced ? 0 : 0.1
            copyBadge.animator().alphaValue = 1
            titleLabel.animator().alphaValue = 0
        }
    }

    required init?(coder: NSCoder) { nil }
}

@MainActor
final class HistoryArchiveRowView: NSTableRowView {
    private var hoverTracking: NSTrackingArea?
    private(set) var isHovered = false
    var isCopied = false { didSet { needsDisplay = true } }

    private func setHovered(_ hovered: Bool) {
        guard isHovered != hovered else { return }
        isHovered = hovered
        needsDisplay = true
    }

    override func updateTrackingAreas() {
        if let hoverTracking { removeTrackingArea(hoverTracking) }
        let tracking = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                      owner: self, userInfo: nil)
        addTrackingArea(tracking)
        hoverTracking = tracking
        super.updateTrackingAreas()
        if let window, window.isVisible {
            setHovered(visibleRect.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil)))
        } else {
            setHovered(false)
        }
    }

    override func mouseEntered(with event: NSEvent) { setHovered(true) }

    override func mouseExited(with event: NSEvent) { setHovered(false) }

    override func drawBackground(in dirtyRect: NSRect) {
        guard isHovered || isCopied else { return }
        NSColor.labelColor.withAlphaComponent(isCopied ? 0.09 : 0.045).setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 0, dy: 3), xRadius: 8, yRadius: 8).fill()
    }
}

@MainActor
final class HistoryArchiveTableView: NSTableView {
    var onDeleteRow: ((Int) -> Void)?
    var onPressRow: ((Int) -> Void)?
    var onCopyRow: ((Int) -> Void)?
    private var pressedRow: Int?
    private var pressLocation = NSPoint.zero

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) == nil ? nil : self
    }

    override func mouseDown(with event: NSEvent) {
        pressLocation = convert(event.locationInWindow, from: nil)
        let index = row(at: pressLocation)
        pressedRow = index >= 0 ? index : nil
        if let pressedRow { onPressRow?(pressedRow) }
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if hypot(point.x-pressLocation.x, point.y-pressLocation.y) > 5 { pressedRow = nil }
    }

    override func mouseUp(with event: NSEvent) {
        defer { pressedRow = nil }
        let point = convert(event.locationInWindow, from: nil)
        guard let pressedRow, row(at: point) == pressedRow,
              hypot(point.x-pressLocation.x, point.y-pressLocation.y) <= 5 else { return }
        onCopyRow?(pressedRow)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let index = row(at: convert(event.locationInWindow, from: nil))
        guard index >= 0 else { return nil }
        let menu = NSMenu()
        let item = NSMenuItem(title: "Удалить запись", action: #selector(deleteRow(_:)), keyEquivalent: "")
        item.target = self
        item.tag = index
        menu.addItem(item)
        return menu
    }

    @objc private func deleteRow(_ sender: NSMenuItem) { onDeleteRow?(sender.tag) }
}

@MainActor
class HistoryToolbarActionButton: NSButton {
    override var alignmentRectInsets: NSEdgeInsets { NSEdgeInsetsZero }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    private var hoverTracking: NSTrackingArea?
    private var hoverDescriptionWindow: NSPanel?
    private var hoverDescriptionLabel: NSTextField?
    private var descriptionWork: DispatchWorkItem?
    private var descriptionGeneration = 0
    var hoverDescription = ""
    var showsHoverDescription = true
    var onHoverChanged: ((Bool) -> Void)?
    var normalTintColor = NSColor.secondaryLabelColor
    var usesHoverBackground: Bool { true }
    var isPopoverActive = false { didSet { updateHoverAppearance() } }
    private(set) var isHovered = false
    var hoverDescriptionVisible: Bool { hoverDescriptionWindow?.isVisible == true }

    override func updateTrackingAreas() {
        if let hoverTracking { removeTrackingArea(hoverTracking) }
        let tracking = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect, .enabledDuringMouseDrag],
                                      owner: self, userInfo: nil)
        addTrackingArea(tracking)
        hoverTracking = tracking
        super.updateTrackingAreas()
    }

    override func mouseEntered(with event: NSEvent) {
        guard isEnabled, window?.isVisible == true else { return }
        isHovered = true
        updateHoverAppearance()
        onHoverChanged?(true)
        guard showsHoverDescription, !hoverDescription.isEmpty else { return }
        descriptionWork?.cancel()
        descriptionGeneration += 1
        let generation = descriptionGeneration
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.descriptionGeneration == generation, self.isHovered,
                  self.window?.isVisible == true else { return }
            self.showDescription(self.hoverDescription)
        }
        descriptionWork = work
        DispatchQueue.main.asyncAfter(deadline: .now()+0.15, execute: work)
    }

    private func updateHoverAppearance() {
        wantsLayer = true
        guard let layer else { return }
        let active = isEnabled && (isHovered || isPopoverActive)
        let color = NSColor.labelColor.withAlphaComponent(active && usesHoverBackground && !isBordered ? 0.045 : 0).cgColor
        let previous = layer.presentation()?.backgroundColor ?? layer.backgroundColor ?? NSColor.clear.cgColor
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.cornerRadius = 9
        layer.backgroundColor = color
        CATransaction.commit()
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let animation = CABasicAnimation(keyPath: "backgroundColor")
            animation.fromValue = previous
            animation.toValue = color
            animation.duration = active ? 0.12 : 0.10
            animation.timingFunction = CAMediaTimingFunction(name: .easeOut)
            layer.add(animation, forKey: "history.hover")
        }
        contentTintColor = active ? .labelColor : normalTintColor
        needsDisplay = true
    }

    func showDescription(_ description: String) {
        guard !description.isEmpty, window?.isVisible == true else { return }
        isHovered = true
        updateHoverAppearance()
        let label = hoverDescriptionLabel ?? NSTextField(labelWithString: description)
        label.stringValue = description
        label.font = .systemFont(ofSize: 12)
        let size = label.fittingSize
        label.frame = NSRect(x: 10, y: 8, width: size.width, height: size.height)
        let sizeWithInsets = NSSize(width: size.width+20, height: size.height+16)
        let tip = hoverDescriptionWindow ?? NSPanel(contentRect: NSRect(origin: .zero, size: sizeWithInsets),
                          styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        tip.isReleasedWhenClosed = false
        tip.isOpaque = false
        tip.backgroundColor = .clear
        tip.hasShadow = true
        tip.ignoresMouseEvents = true
        tip.hidesOnDeactivate = true
        tip.level = .popUpMenu
        tip.animationBehavior = .none
        if hoverDescriptionWindow == nil {
            let material = NSVisualEffectView(frame: NSRect(origin: .zero, size: sizeWithInsets))
            material.material = .popover
            material.blendingMode = .behindWindow
            material.state = .active
            material.wantsLayer = true
            material.layer?.cornerRadius = 8
            material.layer?.masksToBounds = true
            material.addSubview(label)
            tip.contentView = material
            hoverDescriptionLabel = label
        }
        tip.setContentSize(sizeWithInsets)
        guard let window else { return }
        let buttonRect = window.convertToScreen(convert(bounds, to: nil))
        let visible = window.screen?.visibleFrame ?? buttonRect
        let x = max(visible.minX+8, min(buttonRect.midX-sizeWithInsets.width/2, visible.maxX-sizeWithInsets.width-8))
        tip.setFrameOrigin(NSPoint(x: x, y: buttonRect.minY-sizeWithInsets.height-8))
        hoverDescriptionWindow = tip
        tip.alphaValue = 0
        tip.orderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.1
            tip.animator().alphaValue = 1
        }
    }

    override func mouseExited(with event: NSEvent) {
        clearHover()
        onHoverChanged?(false)
    }

    override func performClick(_ sender: Any?) {
        dismissDescription()
        super.performClick(sender)
    }

    override func mouseDown(with event: NSEvent) {
        dismissDescription()
        super.mouseDown(with: event)
    }

    func dismissDescription() {
        descriptionGeneration += 1
        descriptionWork?.cancel()
        descriptionWork = nil
        hoverDescriptionWindow?.orderOut(nil)
    }

    func clearHover() {
        isHovered = false
        dismissDescription()
        updateHoverAppearance()
    }
}

@MainActor
final class HistoryStatusButton: HistoryToolbarActionButton {
    var indicatorColor = NSColor.systemGreen { didSet { needsDisplay = true } }
    override var usesHoverBackground: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        indicatorColor.setFill()
        let size: CGFloat = isHovered || isPopoverActive ? 9 : 8
        NSBezierPath(ovalIn: NSRect(x: bounds.midX-size/2, y: bounds.midY-size/2, width: size, height: size)).fill()
    }
}

@MainActor
final class HistoryUpdateButton: HistoryToolbarActionButton {
    var showsAttention = false { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard showsAttention else { return }
        NSImage(systemSymbolName: "exclamationmark.circle.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: [.systemOrange]))?
            .draw(in: NSRect(x: bounds.maxX-12, y: bounds.minY+1, width: 12, height: 12))
    }
}

@MainActor
final class HistoryArchiveView: NSView, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate, NSPopoverDelegate {
    enum Action: Int { case statistics, importAudio, settings }
    let searchField = NSSearchField()
    let scrollView = NSScrollView()
    let tableView = HistoryArchiveTableView()
    private(set) var actionButtons: [NSButton] = []
    let headerSeparator = NSBox()
    let controlNotice = HistoryControlView(role: .notice)
    let controlStatus = HistoryControlView(role: .status)
    let controlUpdate = HistoryControlView(role: .update)
    let statusButton = HistoryStatusButton()
    let updateButton = HistoryUpdateButton()
    let statusPopover = NSPopover()
    let updatePopover = NSPopover()
    private var controlsEnabled = false
    private var statusOpenWork: DispatchWorkItem?
    private var statusCloseWork: DispatchWorkItem?
    private var statusHoverGeneration = 0
    private var statusCloseGeneration = 0
    private var statusOpenedByHover = false
    private var toolbarWidth: NSLayoutConstraint!
    private let toolbarActions = NSView()
    private var actionLeadingConstraints: [NSLayoutConstraint] = []
    private var actionsWidth: NSLayoutConstraint!
    private var scrollTop: NSLayoutConstraint!
    private var scrollBottom: NSLayoutConstraint!
    private let emptyLabel = NSTextField(labelWithString: "")
    private var idleHint = ""
    private var emptyLanguage = InterfaceLanguage.russian
    private var entries: [String] = []
    private var copyFeedbackWork: DispatchWorkItem?
    private var copyFeedbackGeneration = 0
    private var copiedRow: Int?
    private(set) var visibleArchiveIndices: [Int] = []
    var onCopy: ((String) -> Void)?
    var onCopyHaptic: () -> Void = {
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }
    var onDelete: ((Int) -> Void)?
    var onAction: ((Action) -> Void)?
    var onClose: (() -> Void)?
    var onControlAction: ((HistoryControlView.Action) -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil)
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        icon.contentTintColor = .secondaryLabelColor
        icon.translatesAutoresizingMaskIntoConstraints = false
        addSubview(icon)
        (searchField.cell as? NSSearchFieldCell)?.searchButtonCell = nil
        searchField.placeholderString = "Поиск по истории"
        searchField.font = .systemFont(ofSize: 18)
        searchField.isBordered = false
        searchField.drawsBackground = false
        searchField.focusRingType = .none
        searchField.sendsSearchStringImmediately = true
        searchField.sendsWholeSearchString = false
        searchField.target = self
        searchField.action = #selector(searchChanged(_:))
        searchField.delegate = self
        searchField.setAccessibilityLabel("Поиск по истории")
        searchField.translatesAutoresizingMaskIntoConstraints = false
        addSubview(searchField)
        let actions = toolbarActions
        actions.translatesAutoresizingMaskIntoConstraints = false
        actionsWidth = actions.widthAnchor.constraint(equalToConstant: 82)
        actionsWidth.isActive = true
        for button in [statusButton, updateButton] {
            button.title = ""
            button.isBordered = false
            button.imagePosition = .imageOnly
            button.contentTintColor = .secondaryLabelColor
            button.translatesAutoresizingMaskIntoConstraints = false
            button.isHidden = true
            button.widthAnchor.constraint(equalToConstant: button === statusButton ? 28 : 34).isActive = true
            button.heightAnchor.constraint(equalToConstant: 34).isActive = true
        }
        statusButton.target = self
        statusButton.action = #selector(toggleStatus(_:))
        statusButton.showsHoverDescription = false
        statusButton.onHoverChanged = { [weak self] entered in self?.statusHoverChanged(entered) }
        controlStatus.onHoverChanged = { [weak self] entered in
            if entered { self?.cancelStatusClose() }
            else { self?.scheduleStatusClose() }
        }
        updateButton.target = self
        updateButton.action = #selector(toggleUpdate(_:))
        updateButton.image = NSImage(systemSymbolName: "arrow.down.to.line", accessibilityDescription: nil)
        updateButton.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        updateButton.onHoverChanged = { [weak self] entered in
            if entered { self?.closeHoveredStatus() }
        }
        let toolbar = NSStackView(views: [statusButton, updateButton, actions])
        toolbar.orientation = .horizontal
        toolbar.alignment = .centerY
        toolbar.distribution = .fill
        toolbar.spacing = 14
        toolbar.detachesHiddenViews = true
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        toolbarWidth = toolbar.widthAnchor.constraint(equalToConstant: 82)
        toolbarWidth.isActive = true
        addSubview(toolbar)
        var visibleActionIndex = 0
        for item in [(Action.importAudio, "Транскрибировать аудиофайл", "folder"), (Action.statistics, "Статистика", "chart.xyaxis.line"), (Action.settings, "Настройки", "gearshape")] {
            let button = HistoryToolbarActionButton()
            button.image = NSImage(systemSymbolName: item.2, accessibilityDescription: item.1)
            button.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 18, weight: .regular)
            button.imagePosition = .imageOnly
            button.isBordered = false
            button.contentTintColor = .secondaryLabelColor
            button.hoverDescription = item.1
            button.onHoverChanged = { [weak self] entered in
                if entered { self?.closeHoveredStatus() }
            }
            button.setAccessibilityLabel(item.1)
            button.tag = item.0.rawValue
            button.target = self
            button.action = #selector(toolbarAction(_:))
            button.translatesAutoresizingMaskIntoConstraints = false
            actions.addSubview(button)
            button.isHidden = item.0 == .statistics
            let leading = button.leadingAnchor.constraint(equalTo: actions.leadingAnchor, constant: CGFloat(visibleActionIndex) * 48)
            actionLeadingConstraints.append(leading)
            if !button.isHidden { visibleActionIndex += 1 }
            NSLayoutConstraint.activate([
                leading,
                button.centerYAnchor.constraint(equalTo: actions.centerYAnchor),
                button.widthAnchor.constraint(equalToConstant: 34),
                button.heightAnchor.constraint(equalToConstant: 34),
            ])
            actionButtons.append(button)
        }
        headerSeparator.boxType = .separator
        headerSeparator.translatesAutoresizingMaskIntoConstraints = false
        addSubview(headerSeparator)
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.scrollerStyle = .overlay
        scrollView.autohidesScrollers = true
        scrollView.verticalScroller?.controlSize = .small
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)
        tableView.headerView = nil
        tableView.backgroundColor = .clear
        tableView.style = .plain
        tableView.rowHeight = 42
        tableView.intercellSpacing = .zero
        tableView.selectionHighlightStyle = .none
        tableView.allowsMultipleSelection = false
        tableView.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        tableView.autoresizingMask = [.width]
        tableView.onDeleteRow = { [weak self] row in
            guard let self, self.visibleArchiveIndices.indices.contains(row) else { return }
            self.onDelete?(self.visibleArchiveIndices[row])
        }
        tableView.dataSource = self
        tableView.delegate = self
        tableView.onPressRow = { [weak self] row in
            guard let self, self.visibleArchiveIndices.indices.contains(row) else { return }
            self.onCopyHaptic()
        }
        tableView.onCopyRow = { [weak self] row in self?.copyRow(row) }
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("transcript"))
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        scrollView.documentView = tableView
        emptyLabel.font = .systemFont(ofSize: 14)
        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.alignment = .center
        emptyLabel.lineBreakMode = .byTruncatingTail
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(emptyLabel)
        addSubview(controlNotice)
        for (popover, control) in [(statusPopover, controlStatus), (updatePopover, controlUpdate)] {
            let controller = NSViewController()
            controller.view = control
            popover.contentViewController = controller
            popover.behavior = .transient
            popover.delegate = self
            control.onHeightChange = { [weak popover, weak control] in
                guard let control else { return }
                popover?.contentSize = NSSize(width: control.preferredWidth, height: control.preferredHeight)
            }
        }
        for control in [controlNotice, controlStatus, controlUpdate] {
            control.onAction = { [weak self] action in
                self?.dismissControlPopovers()
                self?.onControlAction?(action)
            }
        }
        scrollTop = scrollView.topAnchor.constraint(equalTo: controlNotice.bottomAnchor, constant: 6)
        scrollBottom = scrollView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6)
        controlNotice.onHeightChange = { [weak self] in self?.updateControlSpacing() }
        NSLayoutConstraint.activate([
            controlNotice.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            controlNotice.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            controlNotice.topAnchor.constraint(equalTo: headerSeparator.bottomAnchor, constant: 8),
            icon.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
            icon.topAnchor.constraint(equalTo: topAnchor, constant: 19.5),
            icon.widthAnchor.constraint(equalToConstant: 22),
            icon.heightAnchor.constraint(equalToConstant: 22),
            searchField.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
            searchField.centerYAnchor.constraint(equalTo: icon.centerYAnchor),
            searchField.heightAnchor.constraint(equalToConstant: 24),
            searchField.trailingAnchor.constraint(equalTo: toolbar.leadingAnchor, constant: -16),
            toolbar.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            toolbar.centerYAnchor.constraint(equalTo: icon.centerYAnchor),
            actions.heightAnchor.constraint(equalToConstant: 34),
            headerSeparator.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            headerSeparator.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            headerSeparator.topAnchor.constraint(equalTo: topAnchor, constant: 61),
            headerSeparator.heightAnchor.constraint(equalToConstant: 1),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            scrollTop,
            scrollBottom,
            emptyLabel.centerXAnchor.constraint(equalTo: scrollView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: scrollView.centerYAnchor),
            emptyLabel.widthAnchor.constraint(lessThanOrEqualTo: scrollView.widthAnchor, constant: -32),
        ])
        updateControlSpacing()
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        let size = NSSize(width: max(1, scrollView.contentSize.width),
                          height: max(scrollView.contentSize.height, CGFloat(visibleArchiveIndices.count)*tableView.rowHeight))
        if tableView.frame.size != size { tableView.setFrameSize(size) }
        if let column = tableView.tableColumns.first, abs(column.width-size.width) > 0.5 { column.width = size.width }
    }

    func updateControls(_ state: HistoryControlState) {
        guard !controlsEnabled || controlStatus.state != state else { return }
        controlsEnabled = true
        controlNotice.update(state)
        controlStatus.update(state)
        controlUpdate.update(state)
        emptyLanguage = state.language
        if state.health == .ready, state.running, !state.recording, !state.busy,
           let shortcut = state.shortcuts.first {
            idleHint = localizedText("Нажмите \(shortcut.accessibilityLabel), чтобы начать диктовку",
                                     "Press \(shortcut.accessibilityLabel) to start dictation", language: state.language)
        } else {
            idleHint = ""
        }
        updateEmptyMessage()
        statusButton.isHidden = false
        statusButton.indicatorColor = state.statusColor
        statusButton.hoverDescription = state.status
        statusButton.setAccessibilityLabel(localizedText("Состояние диктовки", "Dictation status", language: state.language))
        statusButton.setAccessibilityValue(state.status)
        updateButton.isHidden = !state.showsUpdateActions || state.updateTitle.isEmpty
        updateButton.showsAttention = !state.deferredUpdate && !state.updateTitle.isEmpty
        updateButton.hoverDescription = state.updateTitle
        updateButton.setAccessibilityLabel(state.updateTitle)
        var visibleActionIndex = 0
        for (button, leading) in zip(actionButtons, actionLeadingConstraints) {
            button.isHidden = button.tag == Action.statistics.rawValue && !state.showsStatistics
            if !button.isHidden {
                leading.constant = CGFloat(visibleActionIndex) * 48
                visibleActionIndex += 1
            }
        }
        actionsWidth.constant = CGFloat(visibleActionIndex * 48 - 14)
        toolbarWidth.constant = (state.showsStatistics ? 172 : 124) + (updateButton.isHidden ? 0 : 48)
        if updateButton.isHidden { updatePopover.close() }
        updateControlSpacing()
    }

    @objc private func toggleStatus(_ sender: NSButton) {
        cancelStatusOpen()
        cancelStatusClose()
        if statusPopover.isShown && statusOpenedByHover {
            statusOpenedByHover = false
            statusPopover.behavior = .transient
            controlStatus.window?.makeKey()
            return
        }
        statusOpenedByHover = false
        statusPopover.behavior = .transient
        toggle(statusPopover, other: updatePopover, relativeTo: sender)
    }

    @objc private func toggleUpdate(_ sender: NSButton) {
        toggle(updatePopover, other: statusPopover, relativeTo: sender)
    }

    private func toggle(_ popover: NSPopover, other: NSPopover, relativeTo button: NSButton) {
        cancelCopyFeedback()
        if popover.isShown { popover.performClose(nil); return }
        other.close()
        (button as? HistoryToolbarActionButton)?.clearHover()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        (button as? HistoryToolbarActionButton)?.isPopoverActive = true
    }

    private func cancelStatusOpen() {
        statusHoverGeneration += 1
        statusOpenWork?.cancel()
        statusOpenWork = nil
    }

    private func cancelStatusClose() {
        statusCloseGeneration += 1
        statusCloseWork?.cancel()
        statusCloseWork = nil
    }

    private func statusHoverChanged(_ entered: Bool) {
        cancelStatusOpen()
        if !entered { scheduleStatusClose(); return }
        cancelStatusClose()
        guard !statusPopover.isShown else { return }
        let generation = statusHoverGeneration
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.statusHoverGeneration == generation, self.controlsEnabled,
                  self.statusButton.isHovered, self.window?.isVisible == true,
                  !self.statusPopover.isShown else { return }
            let parent = self.window
            let wasKey = parent?.isKeyWindow == true
            let responder = parent?.firstResponder
            let editor = self.searchField.currentEditor() as? NSTextView
            let searchWasFocused = responder === self.searchField || (editor != nil && responder === editor)
            let selection = editor?.selectedRange()
            self.cancelCopyFeedback()
            self.updatePopover.close()
            self.statusOpenedByHover = true
            self.statusPopover.behavior = .semitransient
            self.statusPopover.show(relativeTo: self.statusButton.bounds, of: self.statusButton, preferredEdge: .minY)
            self.statusButton.isPopoverActive = true
            if wasKey {
                parent?.makeKey()
                if searchWasFocused {
                    parent?.makeFirstResponder(self.searchField)
                    if let selection, let editor = self.searchField.currentEditor() as? NSTextView {
                        let length = (self.searchField.stringValue as NSString).length
                        editor.setSelectedRange(NSRange(location: min(selection.location, length),
                                                        length: min(selection.length, max(0, length-selection.location))))
                    }
                } else {
                    parent?.makeFirstResponder(responder)
                }
            }
        }
        statusOpenWork = work
        DispatchQueue.main.asyncAfter(deadline: .now()+0.1, execute: work)
    }

    private func scheduleStatusClose() {
        cancelStatusClose()
        guard statusOpenedByHover else { return }
        let generation = statusCloseGeneration
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.statusCloseGeneration == generation, self.statusOpenedByHover,
                  !self.statusButton.isHovered, !self.controlStatus.isHovered else { return }
            self.statusPopover.close()
        }
        statusCloseWork = work
        DispatchQueue.main.asyncAfter(deadline: .now()+0.32, execute: work)
    }

    private func closeHoveredStatus() {
        cancelStatusOpen()
        cancelStatusClose()
        if statusOpenedByHover { statusPopover.close() }
    }

    func popoverDidClose(_ notification: Notification) {
        guard let popover = notification.object as? NSPopover, !popover.isShown else { return }
        if popover === statusPopover {
            controlStatus.resetHover()
            statusOpenedByHover = false
            cancelStatusOpen()
            cancelStatusClose()
            statusButton.isPopoverActive = false
        } else if popover === updatePopover {
            updateButton.isPopoverActive = false
        }
    }

    func ownsControlWindow(_ window: NSWindow?) -> Bool {
        guard let window else { return false }
        return (statusPopover.isShown && controlStatus.window === window)
            || (updatePopover.isShown && controlUpdate.window === window)
    }

    func dismissControlPopovers() {
        cancelStatusOpen()
        cancelStatusClose()
        statusOpenedByHover = false
        controlStatus.resetHover()
        statusButton.isPopoverActive = false
        updateButton.isPopoverActive = false
        statusPopover.close()
        updatePopover.close()
    }

    private func updateControlSpacing() {
        scrollTop.constant = controlNotice.isHidden || !controlsEnabled ? -8 : 6
        scrollBottom.constant = -6
        needsLayout = true
    }

    func clearToolbarHover() {
        actionButtons.compactMap { $0 as? HistoryToolbarActionButton }.forEach { $0.clearHover() }
        statusButton.clearHover()
        updateButton.clearHover()
        dismissControlPopovers()
    }

    func update(entries: [String], resetSearch: Bool = false) {
        let changed = self.entries != entries
        self.entries = entries
        if resetSearch {
            cancelCopyFeedback()
            searchField.stringValue = ""
            clearToolbarHover()
        }
        if changed || resetSearch { filter(resetScroll: resetSearch) }
    }

    func numberOfRows(in tableView: NSTableView) -> Int { visibleArchiveIndices.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard visibleArchiveIndices.indices.contains(row) else { return nil }
        let identifier = NSUserInterfaceItemIdentifier("history-cell")
        let cell = (tableView.makeView(withIdentifier: identifier, owner: self) as? HistoryArchiveCell)
            ?? HistoryArchiveCell(frame: .zero)
        cell.identifier = identifier
        let index = visibleArchiveIndices[row]
        cell.titleLabel.stringValue = entries[index].components(separatedBy: .newlines).joined(separator: " ")
        cell.showCopyConfirmation(copiedRow == row)
        return cell
    }

    @objc func searchChanged(_ sender: NSSearchField) { filter(resetScroll: true) }

    private func filter(resetScroll: Bool) {
        cancelCopyFeedback()
        let offset = scrollView.contentView.bounds.origin
        let query = searchField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        visibleArchiveIndices = entries.indices.filter { query.isEmpty || entries[$0].localizedStandardContains(query) }
        tableView.reloadData()
        tableView.deselectAll(nil)
        updateEmptyMessage()
        emptyLabel.isHidden = !visibleArchiveIndices.isEmpty
        needsLayout = true
        layoutSubtreeIfNeeded()
        scrollView.contentView.scroll(to: resetScroll ? .zero : offset)
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    private func updateEmptyMessage() {
        let query = searchField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        emptyLabel.stringValue = query.isEmpty
            ? (idleHint.isEmpty ? localizedText("История пока пуста", "No dictations yet", language: emptyLanguage) : idleHint)
            : localizedText("Ничего не найдено", "No results", language: emptyLanguage)
        emptyLabel.toolTip = emptyLabel.stringValue
    }

    func cancelCopyFeedback() {
        copyFeedbackGeneration += 1
        copyFeedbackWork?.cancel()
        copyFeedbackWork = nil
        if let row = copiedRow {
            (tableView.view(atColumn: 0, row: row, makeIfNecessary: false) as? HistoryArchiveCell)?.showCopyConfirmation(false)
            (tableView.rowView(atRow: row, makeIfNecessary: false) as? HistoryArchiveRowView)?.isCopied = false
        }
        copiedRow = nil
    }

    private func copyRow(_ row: Int) {
        guard visibleArchiveIndices.indices.contains(row) else { return }
        cancelCopyFeedback()
        copiedRow = row
        onCopyHaptic()
        onCopy?(entries[visibleArchiveIndices[row]])
        (tableView.view(atColumn: 0, row: row, makeIfNecessary: true) as? HistoryArchiveCell)?.showCopyConfirmation(true)
        (tableView.rowView(atRow: row, makeIfNecessary: true) as? HistoryArchiveRowView)?.isCopied = true
        let generation = copyFeedbackGeneration
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.copyFeedbackGeneration == generation, self.window?.isVisible == true else { return }
            self.onClose?()
        }
        copyFeedbackWork = work
        DispatchQueue.main.asyncAfter(deadline: .now()+0.35, execute: work)
    }

    func showImportNotice(_ message: String) {
        cancelCopyFeedback()
        (actionButtons.first(where: { $0.tag == Action.importAudio.rawValue }) as? HistoryToolbarActionButton)?.showDescription(message)
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        HistoryArchiveRowView()
    }

    @objc private func toolbarAction(_ sender: NSButton) {
        cancelCopyFeedback()
        if let action = Action(rawValue: sender.tag) { onAction?(action) }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            if searchField.stringValue.isEmpty { onClose?() }
            else { searchField.stringValue = ""; filter(resetScroll: true) }
            return true
        }
        if commandSelector == #selector(NSResponder.insertNewline(_:)), !visibleArchiveIndices.isEmpty {
            copyRow(0)
            return true
        }
        return false
    }
}
