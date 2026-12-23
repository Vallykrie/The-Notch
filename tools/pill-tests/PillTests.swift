import SwiftUI

/// The lyric pill stops asking for frames once it has settled. These check that it does, and that
/// everything it used to react to still wakes it: the pointer, a new line, and leaving.
@main
struct PillTests {
    static let fx = NotchFX()
    static var pointer: CGPoint?
    static var frames = 0
    static var failures = 0

    static func check(_ name: String, _ passed: Bool) {
        print(passed ? "ok   \(name)" : "FAIL \(name)")
        if !passed { failures += 1 }
    }

    /// Runs the real run loop, stepping the pill as the canvases do: only while frames are wanted.
    static func run(_ seconds: Double) {
        let end = Date().addingTimeInterval(seconds)
        frames = 0
        while Date() < end {
            if fx.needsLiquidFrames {
                fx.pill.step(to: NotchFX.now, pointer: pointer, reduceMotion: false)
                frames += 1
            }
            RunLoop.main.run(until: Date().addingTimeInterval(1.0 / 120))
        }
    }

    static func drops() -> [CGPoint] {
        fx.pill.blobs(at: NotchFX.now).map(\.center)
    }

    static func furthest(from home: [CGPoint]) -> CGFloat {
        zip(home, drops()).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? .infinity
    }

    static func move(to point: CGPoint) {
        pointer = point
        fx.pointerMoved()
    }

    static func main() {
        fx.pointer = { pointer }
        fx.panelSize = CGSize(width: 960, height: 320)
        fx.setCollapsedSize(CGSize(width: 260, height: 32), animated: false)

        fx.showPill(line: "a line of the song")
        check("draws while it drips", fx.needsLiquidFrames)
        run(4)
        check("comes to rest", fx.pillResting && !fx.needsLiquidFrames)
        let home = drops()
        run(1)
        check("asks for no frames at rest", frames == 0)

        move(to: CGPoint(x: 480, y: 300))
        check("a far pointer leaves it resting", !fx.needsLiquidFrames)
        move(to: CGPoint(x: 480, y: 58))
        check("a near pointer wakes it at once", fx.needsLiquidFrames)
        run(1)
        check("it splashes", furthest(from: home) > 15)
        run(4)
        move(to: CGPoint(x: 500, y: 60))
        check("it answers a move while splashed", fx.needsLiquidFrames)
        move(to: CGPoint(x: 480, y: 310))
        check("it answers the pointer leaving", fx.needsLiquidFrames)
        run(5)
        check("it gathers where it was, and rests", furthest(from: home) < 0.5 && fx.pillResting)

        fx.setPillLine("a different and rather longer line")
        check("a new line wakes it", fx.needsLiquidFrames)
        run(3)
        check("it rests on the new line", fx.pillResting)
        fx.hidePill()
        check("leaving wakes it", fx.needsLiquidFrames)
        run(1.5)
        check("it is gone", !fx.pillActive && !fx.needsLiquidFrames)

        print(failures == 0 ? "PASS" : "\(failures) FAILED")
        exit(failures == 0 ? 0 : 1)
    }
}
