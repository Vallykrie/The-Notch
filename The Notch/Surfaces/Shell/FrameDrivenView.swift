import AppKit

/// A layer that animates itself, for the marks on the closed notch that never stop moving.
///
/// A `TimelineView` tick updates the hosting view it lives in, and the whole notch is one hosting
/// view: each frame of a 24pt mark laid out the silhouette, both shoulders and the expanded panel
/// mounted behind them. That layout cost several times what the mark did. A tick here reaches
/// this view's own layer and nothing else.
@MainActor
class FrameDrivenView: NSView {
    /// Seconds per frame, or `nil` for the display's own rate.
    var interval: Double? {
        didSet { if interval != oldValue { applyRate() } }
    }

    /// Holds the last frame on screen and stops ticking.
    var isPaused = false {
        didSet { link?.isPaused = isPaused }
    }

    private var link: CADisplayLink?

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Draws the frame for `now`. Subclasses override this and nothing about the clock.
    func show(at now: Date) {}

    /// Changes the layer without Core Animation easing between the frames.
    func commit(_ changes: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        changes()
        CATransaction.commit()
    }

    /// Decoration: the notch's own hosting view decides what the pointer is over.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stop()
        guard window != nil else { return }
        // From the view, so it follows the view's display and rests while that is asleep.
        let link = displayLink(target: self, selector: #selector(tick))
        self.link = link
        applyRate()
        link.isPaused = isPaused
        link.add(to: .main, forMode: .common)
        show(at: Date())
    }

    /// The link holds on to its target, so this has to be called for the view to go away.
    func stop() {
        link?.invalidate()
        link = nil
    }

    private func applyRate() {
        guard let interval else {
            link?.preferredFrameRateRange = .default
            return
        }
        let rate = Float(1 / interval)
        link?.preferredFrameRateRange = CAFrameRateRange(minimum: rate, maximum: rate, preferred: rate)
    }

    @objc private func tick() {
        show(at: Date())
    }
}
