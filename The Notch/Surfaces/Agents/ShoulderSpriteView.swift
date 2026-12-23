import SwiftUI

/// A mascot on the closed notch, animated without SwiftUI taking part in its frames. See
/// `FrameDrivenView` for why.
///
/// The pictures come from `GlyphCellsView`, the same view every other mascot is drawn with, so
/// this cannot drift from them. A settled state goes round a few dozen poses, so after its first
/// lap nothing is drawn at all.
@MainActor
struct ShoulderSpriteView: NSViewRepresentable {
    let tint: Color
    let pixel: CGFloat
    /// Seconds per frame, or `nil` for the display's own rate.
    let interval: Double?
    /// The sprite at an instant. Called on every frame, so it should only do arithmetic.
    let cells: (Date) -> [AgentActivityGlyph.Cell]

    func makeNSView(context: Context) -> SpriteView {
        SpriteView(sprite: self)
    }

    func updateNSView(_ view: SpriteView, context: Context) {
        view.sprite = self
    }

    static func dismantleNSView(_ view: SpriteView, coordinator: ()) {
        view.stop()
    }

    final class SpriteView: FrameDrivenView {
        var sprite: ShoulderSpriteView {
            didSet {
                interval = sprite.interval
                if sprite.tint != oldValue.tint || sprite.pixel != oldValue.pixel { forgetPictures() }
            }
        }

        private var pictures: [[Mark]: CGImage] = [:]
        private var shown: [Mark]?

        init(sprite: ShoulderSpriteView) {
            self.sprite = sprite
            super.init()
            interval = sprite.interval
        }

        override func viewDidChangeBackingProperties() {
            super.viewDidChangeBackingProperties()
            forgetPictures()
        }

        private func forgetPictures() {
            pictures = [:]
            shown = nil
            if window != nil { show(at: Date()) }
        }

        override func show(at now: Date) {
            let marks = sprite.cells(now).map(Mark.init)
            guard marks != shown, let picture = picture(of: marks) else { return }
            shown = marks
            commit {
                layer?.contentsScale = scale
                layer?.contents = picture
            }
        }

        private var scale: CGFloat {
            window?.backingScaleFactor ?? 2
        }

        private func picture(of marks: [Mark]) -> CGImage? {
            if let picture = pictures[marks] { return picture }
            let pixel = sprite.pixel
            let renderer = ImageRenderer(
                content: GlyphCellsView(cells: marks.map(\.cell), pixel: pixel, pictureScale: scale)
                    .foregroundStyle(sprite.tint)
                    .frame(
                        width: pixel * CGFloat(AgentActivityGlyph.columns),
                        height: pixel * CGFloat(AgentActivityGlyph.rows)
                    )
                    .clipped()
            )
            renderer.scale = scale
            guard let picture = renderer.cgImage else { return nil }
            // A long day of one-off reactions should not be kept for ever.
            if pictures.count >= Theme.Metrics.Agents.shoulderPictureLimit { pictures = [:] }
            pictures[marks] = picture
            return picture
        }
    }

    /// A cell as a key: its brightness in steps too fine to see, so a breath comes back round to
    /// pictures that already exist.
    private struct Mark: Hashable {
        let column: Int
        let row: Int
        let brightness: Int
        let tone: AgentActivityGlyph.Tone

        private static let steps = 64.0

        init(_ cell: AgentActivityGlyph.Cell) {
            column = cell.column
            row = cell.row
            brightness = Int((cell.alpha * Self.steps).rounded())
            tone = cell.tone
        }

        var cell: AgentActivityGlyph.Cell {
            AgentActivityGlyph.Cell(column: column, row: row, alpha: Double(brightness) / Self.steps, tone: tone)
        }
    }
}
