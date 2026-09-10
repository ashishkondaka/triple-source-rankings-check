import AppKit
import QuartzCore

/// The layer tree for one display.
///
/// The whole effect is a *reveal*: the overlay starts as an opaque black
/// surface covering the screen, then the two halves hinge away and fade,
/// uncovering the real desktop underneath. Nothing is screen-captured, so the
/// app never needs Screen Recording permission.
final class FoldScene {
    let root = CALayer()

    private let backdrop = CALayer()
    private let stage = CALayer()
    private let leftPanel = CAGradientLayer()
    private let rightPanel = CAGradientLayer()
    private let leftShade = CAGradientLayer()
    private let rightShade = CAGradientLayer()
    private let leftEdge = CALayer()
    private let rightEdge = CALayer()
    private let creaseGlow = CAGradientLayer()
    private let creaseLine = CAGradientLayer()

    private var size: CGSize = .zero
    private var style: FoldStyle = .unfoldOpen

    init() {
        build()
    }

    // MARK: - Construction

    private func build() {
        root.masksToBounds = true
        root.backgroundColor = NSColor.clear.cgColor

        backdrop.backgroundColor = NSColor.black.cgColor

        // Panels are near-black with a faint vertical gradient so the two
        // halves read as physical surfaces rather than flat voids.
        for panel in [leftPanel, rightPanel] {
            panel.colors = [
                NSColor(calibratedRed: 0.043, green: 0.047, blue: 0.059, alpha: 1).cgColor,
                NSColor(calibratedRed: 0.016, green: 0.020, blue: 0.031, alpha: 1).cgColor
            ]
            panel.startPoint = CGPoint(x: 0.5, y: 1)
            panel.endPoint = CGPoint(x: 0.5, y: 0)
            panel.isDoubleSided = true
        }

        // Shading that deepens as a panel turns away from the light.
        leftShade.startPoint = CGPoint(x: 1, y: 0.5)
        leftShade.endPoint = CGPoint(x: 0, y: 0.5)
        rightShade.startPoint = CGPoint(x: 0, y: 0.5)
        rightShade.endPoint = CGPoint(x: 1, y: 0.5)
        for shade in [leftShade, rightShade] {
            shade.colors = [
                NSColor(white: 0, alpha: 0.85).cgColor,
                NSColor(white: 0, alpha: 0).cgColor
            ]
            shade.locations = [0, 1]
            shade.opacity = 0
        }

        // The bright hairline along each half of the crease.
        for edge in [leftEdge, rightEdge] {
            edge.backgroundColor = NSColor(white: 1, alpha: 0.92).cgColor
            edge.opacity = 0
        }

        // Soft bloom either side of the hinge.
        creaseGlow.startPoint = CGPoint(x: 0, y: 0.5)
        creaseGlow.endPoint = CGPoint(x: 1, y: 0.5)
        creaseGlow.colors = [
            NSColor(white: 1, alpha: 0).cgColor,
            NSColor(white: 1, alpha: 0.30).cgColor,
            NSColor(white: 1, alpha: 0).cgColor
        ]
        creaseGlow.locations = [0, 0.5, 1]
        creaseGlow.opacity = 0

        creaseLine.startPoint = CGPoint(x: 0, y: 0.5)
        creaseLine.endPoint = CGPoint(x: 1, y: 0.5)
        creaseLine.colors = [
            NSColor(white: 1, alpha: 0).cgColor,
            NSColor(white: 1, alpha: 1).cgColor,
            NSColor(white: 1, alpha: 0).cgColor
        ]
        creaseLine.locations = [0, 0.5, 1]
        creaseLine.opacity = 0

        leftPanel.addSublayer(leftShade)
        leftPanel.addSublayer(leftEdge)
        rightPanel.addSublayer(rightShade)
        rightPanel.addSublayer(rightEdge)

        stage.addSublayer(leftPanel)
        stage.addSublayer(rightPanel)
        stage.addSublayer(creaseGlow)
        stage.addSublayer(creaseLine)

        root.addSublayer(backdrop)
        root.addSublayer(stage)
    }

    // MARK: - Layout

    /// Positions everything for `size`. The hinge moves with the style: the
    /// outer edges for `unfoldOpen`, the centre crease for `creaseFlatten`.
    func layout(size: CGSize, style: FoldStyle) {
        self.size = size
        self.style = style

        let width = size.width
        let height = size.height
        let half = (width / 2).rounded()

        withoutAnimation {
            root.frame = CGRect(origin: .zero, size: size)
            backdrop.frame = root.bounds
            stage.frame = root.bounds

            var perspective = CATransform3DIdentity
            perspective.m34 = -1.0 / 1500.0
            stage.sublayerTransform = perspective

            leftPanel.bounds = CGRect(x: 0, y: 0, width: half, height: height)
            rightPanel.bounds = CGRect(x: 0, y: 0, width: width - half, height: height)

            switch style {
            case .unfoldOpen:
                leftPanel.anchorPoint = CGPoint(x: 0, y: 0.5)
                leftPanel.position = CGPoint(x: 0, y: height / 2)
                rightPanel.anchorPoint = CGPoint(x: 1, y: 0.5)
                rightPanel.position = CGPoint(x: width, y: height / 2)
            case .creaseFlatten:
                leftPanel.anchorPoint = CGPoint(x: 1, y: 0.5)
                leftPanel.position = CGPoint(x: half, y: height / 2)
                rightPanel.anchorPoint = CGPoint(x: 0, y: 0.5)
                rightPanel.position = CGPoint(x: half, y: height / 2)
            }

            leftShade.frame = leftPanel.bounds
            rightShade.frame = rightPanel.bounds

            let hairline: CGFloat = 2
            leftEdge.frame = CGRect(x: half - hairline, y: 0, width: hairline, height: height)
            rightEdge.frame = CGRect(x: 0, y: 0, width: hairline, height: height)

            let glowWidth: CGFloat = min(280, width * 0.25)
            creaseGlow.frame = CGRect(x: width / 2 - glowWidth / 2, y: 0, width: glowWidth, height: height)
            creaseLine.frame = CGRect(x: width / 2 - 3, y: 0, width: 6, height: height)
        }
    }

    /// Re-runs layout at the current size — the hinge edge moves when the
    /// style changes, so a re-pose alone is not enough.
    func relayout(style: FoldStyle) {
        guard size != .zero else { return }
        layout(size: size, style: style)
    }

    // MARK: - Poses

    /// The covered state the overlay sits in between sleep and the transition.
    func setInitialPose(style: FoldStyle) {
        let start = FoldScene.angles(for: style).first ?? 0
        withoutAnimation {
            root.removeAllAnimations()
            for layer in [backdrop, stage, leftPanel, rightPanel, leftShade, rightShade,
                          leftEdge, rightEdge, creaseGlow, creaseLine] {
                layer.removeAllAnimations()
            }

            root.opacity = 1
            backdrop.opacity = 1
            leftPanel.opacity = 1
            rightPanel.opacity = 1

            setRotation(leftPanel, degrees: start)
            setRotation(rightPanel, degrees: -start)

            switch style {
            case .unfoldOpen:
                stage.setValue(1.0, forKeyPath: "transform.scale")
                leftShade.opacity = 0
                rightShade.opacity = 0
                leftEdge.opacity = 0
                rightEdge.opacity = 0
                creaseGlow.opacity = 0
                creaseLine.opacity = 0.5
            case .creaseFlatten:
                stage.setValue(1.06, forKeyPath: "transform.scale")
                leftShade.opacity = 0.6
                rightShade.opacity = 0.6
                leftEdge.opacity = 0.8
                rightEdge.opacity = 0.8
                creaseGlow.opacity = 0.25
                creaseLine.opacity = 0.9
            }
        }
    }

    // MARK: - Animation

    func play(style: FoldStyle, duration: CFTimeInterval, completion: @escaping () -> Void) {
        let angles = FoldScene.angles(for: style)
        let angleKeyTimes: [Double] = [0, 0.13, 1]
        let hinge: [CAMediaTimingFunction] = [
            CAMediaTimingFunction(controlPoints: 0.4, 0, 0.6, 1),
            CAMediaTimingFunction(controlPoints: 0.16, 0.9, 0.18, 1)
        ]

        CATransaction.begin()
        CATransaction.setCompletionBlock(completion)

        add(to: leftPanel, keyPath: "transform.rotation.y",
            values: angles.map { radians($0) }, keyTimes: angleKeyTimes,
            duration: duration, timings: hinge)
        add(to: rightPanel, keyPath: "transform.rotation.y",
            values: angles.map { radians(-$0) }, keyTimes: angleKeyTimes,
            duration: duration, timings: hinge)

        switch style {
        case .unfoldOpen:
            add(to: stage, keyPath: "transform.scale",
                values: [1.0, 1.0, 1.035], keyTimes: [0, 0.13, 1], duration: duration)
            fade(backdrop, values: [1, 1, 0], keyTimes: [0, 0.12, 0.55], duration: duration)
            fade(leftPanel, values: [1, 1, 0.9, 0], keyTimes: [0, 0.5, 0.72, 1], duration: duration)
            fade(rightPanel, values: [1, 1, 0.9, 0], keyTimes: [0, 0.5, 0.72, 1], duration: duration)
            fade(leftShade, values: [0, 0.15, 0.95], keyTimes: [0, 0.15, 1], duration: duration)
            fade(rightShade, values: [0, 0.15, 0.95], keyTimes: [0, 0.15, 1], duration: duration)
            fade(leftEdge, values: [0, 1, 0.55, 0], keyTimes: [0, 0.10, 0.45, 0.95], duration: duration)
            fade(rightEdge, values: [0, 1, 0.55, 0], keyTimes: [0, 0.10, 0.45, 0.95], duration: duration)
            fade(creaseGlow, values: [0, 0.9, 0.22, 0], keyTimes: [0, 0.13, 0.5, 1], duration: duration)
            fade(creaseLine, values: [0.5, 1, 0], keyTimes: [0, 0.13, 0.62], duration: duration)
        case .creaseFlatten:
            add(to: stage, keyPath: "transform.scale",
                values: [1.06, 1.055, 1.0], keyTimes: [0, 0.13, 1], duration: duration)
            fade(backdrop, values: [1, 1, 0], keyTimes: [0, 0.35, 0.9], duration: duration)
            fade(leftPanel, values: [1, 1, 0], keyTimes: [0, 0.55, 1], duration: duration)
            fade(rightPanel, values: [1, 1, 0], keyTimes: [0, 0.55, 1], duration: duration)
            fade(leftShade, values: [0.6, 0.35, 0], keyTimes: [0, 0.5, 1], duration: duration)
            fade(rightShade, values: [0.6, 0.35, 0], keyTimes: [0, 0.5, 1], duration: duration)
            fade(leftEdge, values: [0.8, 1, 0], keyTimes: [0, 0.35, 0.95], duration: duration)
            fade(rightEdge, values: [0.8, 1, 0], keyTimes: [0, 0.35, 0.95], duration: duration)
            fade(creaseGlow, values: [0.25, 0.8, 0], keyTimes: [0, 0.35, 1], duration: duration)
            fade(creaseLine, values: [0.9, 1, 0], keyTimes: [0, 0.5, 0.95], duration: duration)
        }

        CATransaction.commit()
    }

    /// Used by the failsafe teardown: get out of the way quickly.
    func fadeOut(duration: CFTimeInterval, completion: @escaping () -> Void) {
        CATransaction.begin()
        CATransaction.setCompletionBlock(completion)
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = root.opacity
        fade.toValue = 0
        fade.duration = duration
        fade.fillMode = .forwards
        fade.isRemovedOnCompletion = false
        root.add(fade, forKey: "bail")
        CATransaction.commit()
    }

    // MARK: - Helpers

    private static func angles(for style: FoldStyle) -> [Double] {
        switch style {
        // A small counter-flex before the halves swing open.
        case .unfoldOpen: return [0, -4, 92]
        case .creaseFlatten: return [30, 32, 0]
        }
    }

    private func radians(_ degrees: Double) -> Double {
        degrees * .pi / 180
    }

    private func setRotation(_ layer: CALayer, degrees: Double) {
        layer.setValue(radians(degrees), forKeyPath: "transform.rotation.y")
    }

    private func fade(_ layer: CALayer, values: [Double], keyTimes: [Double], duration: CFTimeInterval) {
        add(to: layer, keyPath: "opacity", values: values, keyTimes: keyTimes, duration: duration)
    }

    private func add(to layer: CALayer,
                     keyPath: String,
                     values: [Double],
                     keyTimes: [Double],
                     duration: CFTimeInterval,
                     timings: [CAMediaTimingFunction]? = nil) {
        // Linear key-time arrays must start at 0 and end at 1. Several tracks
        // finish early on purpose (the backdrop is gone well before the panels
        // are), so hold their last value out to the end rather than leaving CA
        // to interpret a short array.
        var values = values
        var keyTimes = keyTimes
        if let last = keyTimes.last, last < 1.0, let lastValue = values.last {
            values.append(lastValue)
            keyTimes.append(1.0)
        }

        let animation = CAKeyframeAnimation(keyPath: keyPath)
        animation.values = values
        animation.keyTimes = keyTimes.map { NSNumber(value: $0) }
        animation.duration = duration
        animation.calculationMode = .linear

        let segments = max(values.count - 1, 1)
        var functions = timings ?? Array(
            repeating: CAMediaTimingFunction(name: .easeInEaseOut),
            count: segments
        )
        while functions.count < segments {
            functions.append(functions.last ?? CAMediaTimingFunction(name: .easeInEaseOut))
        }
        animation.timingFunctions = Array(functions.prefix(segments))
        // The overlay is torn down the moment the transition ends, so holding
        // the final frame is simpler (and flicker-free) versus writing model
        // values back.
        animation.fillMode = .forwards
        animation.isRemovedOnCompletion = false
        layer.add(animation, forKey: keyPath)
    }

    private func withoutAnimation(_ body: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        body()
        CATransaction.commit()
    }
}
