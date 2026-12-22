import AppKit

@MainActor
final class UsageStatisticsView: NSView {
    var onBack: (() -> Void)?
    var onReset: (() -> Void)?
    let periodControl: NSSegmentedControl
    let measureControl: NSSegmentedControl
    let backButton = HistoryToolbarActionButton()
    let resetButton = NSButton()
    let chart = UsageStatisticsChart()
    private(set) var snapshot = DictationUsageSnapshot(days: [])
    private(set) var metricValues: [NSTextField] = []
    private let dateLabel = NSTextField(labelWithString: "")
    private let dayLabel = NSTextField(labelWithString: "")
    private let dayValue = NSTextField(labelWithString: "")
    private let chartTitle = NSTextField(labelWithString: "")
    private let language: InterfaceLanguage
    private var stats: [DailyDictationUsage]
    private var referenceDate: Date
    private var calendar: Calendar

    init(stats: [DailyDictationUsage], language: InterfaceLanguage, referenceDate: Date = Date(), calendar: Calendar = .current) {
        self.stats = stats
        self.language = language
        self.referenceDate = referenceDate
        self.calendar = calendar
        periodControl = NSSegmentedControl(labels: [localizedText("7 дней", "7 days", language: language),
            localizedText("30 дней", "30 days", language: language)], trackingMode: .selectOne, target: nil, action: nil)
        measureControl = NSSegmentedControl(labels: [localizedText("Текст", "Text", language: language),
            localizedText("Речь", "Speech", language: language)], trackingMode: .selectOne, target: nil, action: nil)
        super.init(frame: .zero)

        backButton.image = NSImage(systemSymbolName: "chevron.left", accessibilityDescription: text("История", "History"))
        backButton.symbolConfiguration = .init(pointSize: 16, weight: .medium)
        backButton.imagePosition = .imageOnly
        backButton.isBordered = false
        backButton.contentTintColor = .secondaryLabelColor
        backButton.hoverDescription = text("Вернуться к истории", "Back to history")
        backButton.target = self
        backButton.action = #selector(goBack(_:))
        backButton.setAccessibilityLabel(text("Вернуться к истории", "Back to history"))
        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.widthAnchor.constraint(equalToConstant: 34).isActive = true
        backButton.heightAnchor.constraint(equalToConstant: 34).isActive = true

        let title = label(text("Статистика", "Statistics"), size: 18, weight: .semibold)
        dateLabel.font = .systemFont(ofSize: 12)
        dateLabel.textColor = .secondaryLabelColor
        let titles = stack([title, dateLabel], vertical: true, spacing: 3)
        periodControl.selectedSegment = 0
        periodControl.controlSize = .small
        periodControl.target = self
        periodControl.action = #selector(periodChanged(_:))
        periodControl.setAccessibilityLabel(text("Период статистики", "Statistics period"))
        let header = stack([backButton, titles, NSView(), periodControl], spacing: 12)

        let metrics = stack([], spacing: 20)
        metrics.distribution = .fillEqually
        for name in [text("Символы", "Characters"), text("Диктовки", "Dictations"), text("Время речи", "Speaking time")] {
            let value = label("0", size: 24, weight: .medium)
            value.font = .monospacedDigitSystemFont(ofSize: 24, weight: .medium)
            value.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            value.lineBreakMode = .byTruncatingTail
            value.setAccessibilityLabel(name)
            metricValues.append(value)
            let caption = label(name, size: 12, color: .secondaryLabelColor)
            let metric = stack([value, caption], vertical: true, spacing: 5)
            value.widthAnchor.constraint(lessThanOrEqualTo: metric.widthAnchor).isActive = true
            metrics.addArrangedSubview(metric)
        }

        chartTitle.stringValue = text("Текст, символы", "Text, characters")
        chartTitle.font = .systemFont(ofSize: 13, weight: .medium)
        chartTitle.textColor = .labelColor
        measureControl.selectedSegment = 0
        measureControl.controlSize = .small
        measureControl.target = self
        measureControl.action = #selector(measureChanged(_:))
        measureControl.setAccessibilityLabel(text("Показатель на графике", "Chart metric"))
        let chartHeader = stack([chartTitle, NSView(), measureControl], spacing: 12)
        chart.language = language
        chart.calendar = calendar
        chart.onSelection = { [weak self] slot in self?.showDay(slot) }
        dayLabel.font = .systemFont(ofSize: 12)
        dayLabel.textColor = .secondaryLabelColor
        dayValue.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        dayValue.textColor = .secondaryLabelColor
        dayValue.lineBreakMode = .byTruncatingTail
        let dayDetail = stack([dayLabel, NSView(), dayValue], spacing: 12)

        let privacy = label(text("Только на этом Mac", "Only on this Mac"), size: 11, color: .secondaryLabelColor)
        resetButton.title = text("Сбросить…", "Reset…")
        resetButton.bezelStyle = .rounded
        resetButton.controlSize = .small
        resetButton.target = self
        resetButton.action = #selector(reset(_:))
        resetButton.setAccessibilityLabel(text("Сбросить статистику использования", "Reset usage statistics"))
        let footer = stack([privacy, NSView(), resetButton], spacing: 12)

        let topRule = NSBox()
        topRule.boxType = .separator
        let bottomRule = NSBox()
        bottomRule.boxType = .separator
        for view in [header, metrics, topRule, chartHeader, chart, dayDetail, bottomRule, footer] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
            view.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 26).isActive = true
            view.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -26).isActive = true
        }
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor, constant: 22),
            header.heightAnchor.constraint(equalToConstant: 38),
            metrics.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 26),
            metrics.heightAnchor.constraint(equalToConstant: 68),
            topRule.topAnchor.constraint(equalTo: metrics.bottomAnchor, constant: 18),
            topRule.heightAnchor.constraint(equalToConstant: 1),
            chartHeader.topAnchor.constraint(equalTo: topRule.bottomAnchor, constant: 16),
            chartHeader.heightAnchor.constraint(equalToConstant: 24),
            chart.topAnchor.constraint(equalTo: chartHeader.bottomAnchor, constant: 10),
            chart.bottomAnchor.constraint(equalTo: dayDetail.topAnchor, constant: -6),
            dayDetail.heightAnchor.constraint(equalToConstant: 20),
            dayDetail.bottomAnchor.constraint(equalTo: bottomRule.topAnchor, constant: -15),
            bottomRule.heightAnchor.constraint(equalToConstant: 1),
            bottomRule.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -12),
            footer.heightAnchor.constraint(equalToConstant: 22),
            footer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -18),
        ])
        reload()
    }

    required init?(coder: NSCoder) { nil }

    private func text(_ russian: String, _ english: String) -> String {
        localizedText(russian, english, language: language)
    }

    private func label(_ value: String, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = .labelColor) -> NSTextField {
        let label = NSTextField(labelWithString: value)
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = color
        label.lineBreakMode = .byTruncatingTail
        return label
    }

    private func stack(_ views: [NSView], vertical: Bool = false, spacing: CGFloat) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = vertical ? .vertical : .horizontal
        stack.alignment = vertical ? .leading : .centerY
        stack.spacing = spacing
        return stack
    }

    func update(_ stats: [DailyDictationUsage], referenceDate: Date = Date()) {
        self.stats = stats
        self.referenceDate = referenceDate
        reload()
    }

    private func reload() {
        snapshot = recentDictationUsage(stats, dayCount: periodControl.selectedSegment == 1 ? 30 : 7,
            referenceDate: referenceDate, calendar: calendar)
        let values = [integer(snapshot.totalCharacters), integer(snapshot.totalDictations), duration(snapshot.totalAudioSeconds)]
        for (field, value) in zip(metricValues, values) {
            field.stringValue = value
            field.toolTip = value
        }
        if let first = snapshot.days.first?.date, let last = snapshot.days.last?.date {
            let formatter = DateIntervalFormatter()
            formatter.locale = locale
            formatter.calendar = calendar
            formatter.dateTemplate = "dMMM"
            dateLabel.stringValue = formatter.string(from: first, to: last)
        }
        resetButton.isEnabled = !stats.isEmpty
        chart.update(snapshot)
    }

    private var locale: Locale { Locale(identifier: language == .russian ? "ru_RU" : "en_US") }

    private func integer(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: max(0, value))) ?? "0"
    }

    private func duration(_ seconds: Double) -> String {
        let total = seconds.isFinite ? Int(max(0, min(seconds.rounded(), Double(Int.max / 2)))) : 0
        if total >= 3_600 {
            return text("\(total / 3_600) ч \((total % 3_600) / 60) мин", "\(total / 3_600)h \((total % 3_600) / 60)m")
        }
        if total >= 60 { return text("\(total / 60) мин \(total % 60) с", "\(total / 60)m \(total % 60)s") }
        return text("\(total) с", "\(total)s")
    }

    private func showDay(_ slot: DictationUsageDaySlot?) {
        guard let slot else { return }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.setLocalizedDateFormatFromTemplate("dMMM")
        dayLabel.stringValue = calendar.isDate(slot.date, inSameDayAs: referenceDate)
            ? text("Сегодня", "Today") : formatter.string(from: slot.date)
        dayValue.stringValue = text("\(integer(slot.usage.characterCount)) симв. · \(slot.usage.dictationCount) дикт. · \(duration(slot.usage.audioSeconds))",
            "\(integer(slot.usage.characterCount)) chars · \(slot.usage.dictationCount) dict. · \(duration(slot.usage.audioSeconds))")
        dayValue.toolTip = dayValue.stringValue
    }

    @objc private func goBack(_ sender: NSButton) { onBack?() }
    @objc private func reset(_ sender: NSButton) { onReset?() }
    @objc private func periodChanged(_ sender: NSSegmentedControl) { reload() }
    @objc private func measureChanged(_ sender: NSSegmentedControl) {
        chart.showsSpeechTime = sender.selectedSegment == 1
        chartTitle.stringValue = chart.showsSpeechTime ? text("Время речи, минуты", "Speaking time, minutes")
            : text("Текст, символы", "Text, characters")
    }

    static func verifyLayouts(exportDirectory: URL) throws {
        try FileManager.default.createDirectory(at: exportDirectory, withIntermediateDirectories: true)
        let calendar = Calendar.current
        let now = Date()
        let stats = (0..<30).map { index in
            let date = calendar.date(byAdding: .day, value: index - 29, to: now)!
            let factor = (index * 3 % 7) + 1
            return DailyDictationUsage(day: dictationUsageDayKey(for: date, calendar: calendar),
                dictationCount: factor * 5, characterCount: factor * 1_150,
                audioSeconds: Double(factor * 45), asrSeconds: Double(factor) * 0.4)
        }
        for (name, appearanceName, language, width, empty, month) in [
            ("light-ru", NSAppearance.Name.aqua, InterfaceLanguage.russian, CGFloat(720), false, false),
            ("dark-en", .darkAqua, .english, 720, false, true),
            ("compact-ru", .aqua, .russian, 520, false, true),
            ("empty-ru", .aqua, .russian, 720, true, false),
        ] {
            let view = UsageStatisticsView(stats: empty ? [] : stats, language: language, referenceDate: now, calendar: calendar)
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: 470),
                styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            defer { window.orderOut(nil); window.close() }
            let appearance = NSAppearance(named: appearanceName)!
            window.appearance = appearance
            window.contentView = view
            view.appearance = appearance
            if month {
                view.periodControl.selectedSegment = 1
                view.periodChanged(view.periodControl)
                view.measureControl.selectedSegment = 1
                view.measureChanged(view.measureControl)
            }
            view.layoutSubtreeIfNeeded()
            view.layoutSubtreeIfNeeded()
            let controls: [NSView] = view.metricValues + [view.dateLabel, view.dayLabel, view.dayValue,
                view.periodControl, view.measureControl, view.backButton, view.resetButton, view.chart]
            for control in controls {
                let frame = control.convert(control.bounds, to: view)
                guard frame.width > 0, frame.height > 0,
                      view.bounds.insetBy(dx: -0.5, dy: -0.5).contains(frame) else {
                    throw NSError(domain: "SuperDictate.StatisticsLayout", code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "Statistics layout overflow in \(name): \(type(of: control)) \(frame)"])
                }
            }
            guard view.chart.frame.height > 100,
                  view.snapshot.days.count == (month ? 30 : 7),
                  view.snapshot.days.last?.usage.day == dictationUsageDayKey(for: now, calendar: calendar) else {
                throw NSError(domain: "SuperDictate.StatisticsLayout", code: 2,
                    userInfo: [NSLocalizedDescriptionKey: "Statistics chart collapsed or omitted today in \(name)"])
            }
            let image = NSImage(size: view.bounds.size)
            appearance.performAsCurrentDrawingAppearance {
                image.lockFocus()
                NSColor.windowBackgroundColor.setFill()
                view.bounds.fill()
                if let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                    view.cacheDisplay(in: view.bounds, to: bitmap)
                    let rendered = NSImage(size: view.bounds.size)
                    rendered.addRepresentation(bitmap)
                    rendered.draw(in: view.bounds)
                }
                image.unlockFocus()
            }
            guard let tiff = image.tiffRepresentation,
                  let data = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
                throw NSError(domain: "SuperDictate.StatisticsLayout", code: 3)
            }
            try data.write(to: exportDirectory.appendingPathComponent("\(name).png"))
        }
        print("STATISTICS_LAYOUTS light=true dark=true ru=true en=true compact=true empty=true")
    }
}

@MainActor
final class UsageStatisticsChart: NSView {
    var language = InterfaceLanguage.russian
    var calendar = Calendar.current
    var onSelection: ((DictationUsageDaySlot?) -> Void)?
    var showsSpeechTime = false { didSet { refreshAccessibility(); needsDisplay = true } }
    private(set) var snapshot = DictationUsageSnapshot(days: [])
    private var tracking: NSTrackingArea?
    private var selectedIndex = 0

    nonisolated override var isFlipped: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
    }

    convenience init() { self.init(frame: .zero) }
    required init?(coder: NSCoder) { nil }

    func update(_ snapshot: DictationUsageSnapshot) {
        self.snapshot = snapshot
        selectedIndex = max(0, snapshot.days.count - 1)
        refreshAccessibility()
        onSelection?(snapshot.days.last)
        needsDisplay = true
    }

    private var plot: NSRect {
        NSRect(x: 44, y: 8, width: max(1, bounds.width - 48), height: max(1, bounds.height - 35))
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let tracking = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self)
        addTrackingArea(tracking)
        self.tracking = tracking
    }

    override func mouseMoved(with event: NSEvent) {
        guard !snapshot.days.isEmpty else { return }
        let point = convert(event.locationInWindow, from: nil)
        let fraction = max(0, min(0.999, (point.x - plot.minX) / plot.width))
        selectedIndex = Int(fraction * CGFloat(snapshot.days.count))
        onSelection?(snapshot.days[selectedIndex])
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        selectedIndex = max(0, snapshot.days.count - 1)
        onSelection?(snapshot.days.last)
        needsDisplay = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    private func refreshAccessibility() {
        let russian = language == .russian
        setAccessibilityLabel(russian ? (showsSpeechTime ? "Время речи по дням, минуты" : "Символы по дням")
            : (showsSpeechTime ? "Speaking time by day, minutes" : "Characters by day"))
        setAccessibilityValue(snapshot.days.map {
            "\($0.usage.day): \($0.usage.characterCount) \(russian ? "символов" : "characters"), \(Int($0.usage.audioSeconds.rounded())) \(russian ? "секунд речи" : "seconds of speech")"
        }.joined(separator: "; "))
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard !snapshot.days.isEmpty else { return }
        let plot = plot
        if snapshot.totalDictations == 0 {
            let title = localizedText("Первые данные появятся после диктовки", "Your first dictation will appear here", language: language) as NSString
            let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.secondaryLabelColor]
            let size = title.size(withAttributes: attributes)
            title.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2), withAttributes: attributes)
            return
        }
        let values = snapshot.days.map { showsSpeechTime ? $0.usage.audioSeconds / 60 : Double($0.usage.characterCount) }
        let peak = max(showsSpeechTime ? 1 : 2, values.max() ?? 0)
        let power = pow(10, floor(log10(peak)))
        let maximum = ceil(peak / power) * power
        let locale = Locale(identifier: language == .russian ? "ru_RU" : "en_US")
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.maximumFractionDigits = showsSpeechTime && maximum < 10 ? 1 : 0
        for fraction in [CGFloat(0), 0.5, 1] {
            let y = plot.maxY - plot.height * fraction
            let line = NSBezierPath()
            line.move(to: NSPoint(x: plot.minX, y: y))
            line.line(to: NSPoint(x: plot.maxX, y: y))
            line.lineWidth = 0.5
            NSColor.separatorColor.withAlphaComponent(0.3).setStroke()
            line.stroke()
            let value = maximum * Double(fraction)
            let scaled = value >= 1_000 ? value / 1_000 : value
            formatter.maximumFractionDigits = value >= 1_000 || showsSpeechTime ? 1 : 0
            let suffix = value >= 1_000 ? (language == .russian ? "к" : "k") : ""
            let label = "\(formatter.string(from: NSNumber(value: scaled)) ?? "0")\(suffix)" as NSString
            let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular), .foregroundColor: NSColor.secondaryLabelColor]
            let size = label.size(withAttributes: attributes)
            label.draw(at: NSPoint(x: plot.minX - size.width - 10, y: y - size.height / 2), withAttributes: attributes)
        }
        let slotWidth = plot.width / CGFloat(values.count)
        let barWidth = min(32, slotWidth * 0.54)
        let dayFormatter = DateFormatter()
        dayFormatter.locale = locale
        dayFormatter.calendar = calendar
        dayFormatter.dateFormat = values.count == 7 ? "EEE" : "d"
        for (index, slot) in snapshot.days.enumerated() {
            let center = plot.minX + slotWidth * (CGFloat(index) + 0.5)
            let height = plot.height * CGFloat(values[index] / maximum)
            if height > 0 {
                NSColor.systemPurple.withAlphaComponent(index == selectedIndex ? 1 : 0.7).setFill()
                let rect = NSRect(x: center - barWidth / 2, y: plot.maxY - max(1, height), width: barWidth, height: max(1, height))
                NSBezierPath(roundedRect: rect, xRadius: min(5, barWidth / 2), yRadius: min(5, barWidth / 2)).fill()
            }
            if values.count == 7 || (index % 7 == 0 && index < values.count - 3) || index == values.count - 1 {
                let title = dayFormatter.string(from: slot.date).replacingOccurrences(of: ".", with: "").lowercased() as NSString
                let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11, weight: index == values.count - 1 ? .medium : .regular), .foregroundColor: NSColor.secondaryLabelColor]
                let size = title.size(withAttributes: attributes)
                title.draw(at: NSPoint(x: center - size.width / 2, y: plot.maxY + 10), withAttributes: attributes)
            }
        }
    }
}
