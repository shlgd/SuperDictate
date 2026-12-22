import AppKit
import QuartzCore

@MainActor
final class SpotlightPanelSurface: NSView {
    let contentView: NSView
    let usesLiquidGlass: Bool

    init(frame: NSRect, cornerRadius: CGFloat = 26) {
        let content = NSView(frame: NSRect(origin: .zero, size: frame.size))
        content.autoresizingMask = [.width, .height]
        contentView = content
        #if compiler(>=6.2)
        if #available(macOS 26.0, *), !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
            let glass = NSGlassEffectView(frame: NSRect(origin: .zero, size: frame.size))
            glass.style = .regular
            glass.cornerRadius = cornerRadius
            glass.contentView = content
            glass.autoresizingMask = [.width, .height]
            usesLiquidGlass = true
            super.init(frame: frame)
            wantsLayer = true
            layer?.cornerRadius = cornerRadius
            layer?.cornerCurve = .continuous
            layer?.masksToBounds = true
            addSubview(glass)
            NSLayoutConstraint.activate([
                heightAnchor.constraint(equalToConstant: frame.height),
                content.widthAnchor.constraint(equalTo: widthAnchor),
                content.heightAnchor.constraint(equalToConstant: frame.height),
            ])
            return
        }
        #endif
        usesLiquidGlass = false
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = cornerRadius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        let material = NSVisualEffectView(frame: bounds)
        material.material = .hudWindow
        material.blendingMode = .behindWindow
        material.state = .active
        material.autoresizingMask = [.width, .height]
        addSubview(material)
        addSubview(contentView)
    }

    required init?(coder: NSCoder) { nil }
}

@MainActor
enum SpotlightPanelMotion {
    static let arrivalDuration: TimeInterval = 0.18
    static let departureDuration: TimeInterval = 0.12

    private static func transform(for view: NSView, scale: CGFloat) -> CATransform3D {
        let anchor = view.layer?.anchorPoint ?? CGPoint(x: 0.5, y: 0.5)
        var transform = CATransform3DMakeScale(scale, scale, 1)
        transform.m41 = (0.5-anchor.x)*view.bounds.width*(1-scale)
        transform.m42 = (0.5-anchor.y)*view.bounds.height*(1-scale)
        return transform
    }

    private static func animateScale(_ panel: NSPanel, from: CGFloat, to: CGFloat,
                                     duration: TimeInterval, timing: CAMediaTimingFunction) {
        guard let view = panel.contentView, let layer = view.layer else { return }
        let animation = CABasicAnimation(keyPath: "transform")
        animation.fromValue = NSValue(caTransform3D: transform(for: view, scale: from))
        animation.toValue = NSValue(caTransform3D: transform(for: view, scale: to))
        animation.duration = duration
        animation.timingFunction = timing
        if to != 1 {
            animation.fillMode = .forwards
            animation.isRemovedOnCompletion = false
        }
        layer.add(animation, forKey: "spotlight.presentation")
    }

    static func present(_ panel: NSPanel, frame: NSRect) {
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let duration = arrivalDuration
        let timing = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
        panel.contentView?.layer?.removeAnimation(forKey: "spotlight.presentation")
        panel.alphaValue = 0
        panel.setFrame(reduced ? frame : frame.offsetBy(dx: 0, dy: -5), display: false)
        panel.makeKeyAndOrderFront(nil)
        panel.contentView?.layoutSubtreeIfNeeded()
        panel.invalidateShadow()
        if !reduced { animateScale(panel, from: 0.985, to: 1, duration: duration, timing: timing) }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = reduced ? 0.1 : duration
            context.timingFunction = timing
            panel.animator().alphaValue = 1
            panel.animator().setFrame(frame, display: true)
        }
    }

    static func dismiss(_ panel: NSPanel, completion: @escaping @Sendable () -> Void) {
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let timing = CAMediaTimingFunction(controlPoints: 0.4, 0, 0.8, 0.4)
        panel.contentView?.layer?.removeAnimation(forKey: "spotlight.presentation")
        if !reduced { animateScale(panel, from: 1, to: 0.99, duration: departureDuration, timing: timing) }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = reduced ? 0.08 : departureDuration
            context.timingFunction = timing
            panel.animator().alphaValue = 0
        } completionHandler: {
            completion()
        }
    }
}
