import SwiftUI

// MARK: - Surfaces the little people can walk on

/// Collects the frames of the Overview cards. Each card is a "building" whose roof (top edge) is walkable.
struct WalkSurfaceKey: PreferenceKey {
    static var defaultValue: [Anchor<CGRect>] = []
    static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) {
        value.append(contentsOf: nextValue())
    }
}

extension View {
    /// Marks this view as a rooftop the Overview walkers can stroll on.
    func walkSurface() -> some View {
        anchorPreference(key: WalkSurfaceKey.self, value: .bounds) { [$0] }
    }

    /// Adds the tiny 2D townsfolk that walk along the tops of every `walkSurface()` inside this view.
    func overviewWalkers() -> some View {
        overlayPreferenceValue(WalkSurfaceKey.self) { anchors in
            GeometryReader { geo in
                OverviewWalkers(rects: anchors.map { geo[$0] })
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - View

struct OverviewWalkers: View {
    let rects: [CGRect]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sim = WalkerSim()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            let night = DayPhase(date: tl.date) == .night
            let people = sim.advance(to: t, rects: rects, phase: DayPhase(date: tl.date))
            Canvas { ctx, _ in
                for p in people { drawWalker(&ctx, p, night: night) }
            }
        }
    }
}

// MARK: - Simulation

enum WalkerKind {
    case person, cat, dog

    static func random() -> WalkerKind {
        let roll = Double.random(in: 0..<1)
        return roll < 0.5 ? .person : roll < 0.75 ? .cat : .dog
    }

    var speedRange: ClosedRange<CGFloat> {
        switch self {
        case .person: return 13...24
        case .cat: return 16...30
        case .dog: return 20...34
        }
    }
}

struct WalkerSnapshot {
    var foot: CGPoint        // bottom-centre of the sprite
    var facingRight: Bool
    var frame: Int           // 0 stride · 1 standing · 2 passing
    var kind: WalkerKind
    var look: WalkerLook
    var bubble: String?
    var wag: Bool            // dogs wag, cats flick their tail
}

struct WalkerLook {
    var hair: Color, skin: Color, shirt: Color, pants: Color, shoes: Color
    var fur: Color, furDark: Color, eye: Color

    static func random() -> WalkerLook {
        let hair = ["#2b1d16", "#5a3825", "#e8c66a", "#1d1d2b", "#b5532f", "#e9e3f5", "#7b5cff", "#ff8fb1"]
        let skin = ["#ffdcc0", "#f1c29b", "#d79e74", "#a8704a", "#7a4e33"]
        let shirt = ["#ef4444", "#3b82f6", "#22c55e", "#f59e0b", "#a855f7", "#ec4899", "#14b8a6", "#f8fafc"]
        let pants = ["#1e3a8a", "#334155", "#3f2d20", "#111827", "#4b5563"]
        // fur, darker accent (ears / stripes), eye
        let coats: [(String, String, String)] = [
            ("#f59e42", "#c76d1c", "#1a1a1a"), // ginger
            ("#2a2a30", "#111114", "#ffd84a"), // black
            ("#f3f1ec", "#c9c3b8", "#1a1a1a"), // white
            ("#8b8f99", "#5d6170", "#9be15d"), // grey
            ("#a0673a", "#6b4224", "#1a1a1a"), // brown
            ("#e3b061", "#b98535", "#1a1a1a"), // golden
        ]
        let coat = coats.randomElement()!
        return WalkerLook(hair: Color(hex: hair.randomElement()!), skin: Color(hex: skin.randomElement()!),
                          shirt: Color(hex: shirt.randomElement()!), pants: Color(hex: pants.randomElement()!),
                          shoes: Color(hex: "#1a1a1a"),
                          fur: Color(hex: coat.0), furDark: Color(hex: coat.1), eye: Color(hex: coat.2))
    }
}

/// A small, stateful crowd simulation. Not observed by SwiftUI — the TimelineView pulls a snapshot every frame.
final class WalkerSim {
    private enum Mode {
        case walk
        case idle(until: Double)
        case hop(from: Int, fromX: CGFloat, to: Int, toX: CGFloat, start: Double)
    }

    private struct Walker {
        var kind: WalkerKind
        var surface: Int
        var x: CGFloat              // offset from the surface's minX
        var dir: CGFloat            // +1 right, -1 left
        var speed: CGFloat
        var mode: Mode = .walk
        var stride: Double = 0
        var look = WalkerLook.random()
        var seed = Int.random(in: 0..<1000)
        var bubble: (text: String, until: Double)? = nil
    }

    private var walkers: [Walker] = []
    private var last: Double?

    private static let margin: CGFloat = 7
    private static let hopDuration = 0.55
    private static let hopHeight: CGFloat = 16

    func advance(to t: Double, rects: [CGRect], phase: DayPhase) -> [WalkerSnapshot] {
        let usable = rects.indices.filter { rects[$0].width > 40 }
        guard !usable.isEmpty else { return [] }

        let dt = min(max(t - (last ?? t), 0), 0.1)
        last = t

        spawnIfNeeded(rects: rects, usable: usable)

        for i in walkers.indices {
            if walkers[i].surface >= rects.count || rects[walkers[i].surface].width <= 40 {
                walkers[i].surface = usable.randomElement()!
                walkers[i].mode = .walk
            }
            step(&walkers[i], t: t, dt: dt, rects: rects, phase: phase)
        }
        return walkers.map { snapshot($0, t: t, rects: rects) }
    }

    private func spawnIfNeeded(rects: [CGRect], usable: [Int]) {
        let target = min(max(5, usable.count + 2), 13)
        while walkers.count < target {
            // Wider buildings attract more people.
            let weights = usable.map { rects[$0].width }
            var pick = CGFloat.random(in: 0..<weights.reduce(0, +))
            var surface = usable[0]
            for (k, w) in zip(usable, weights) { if pick < w { surface = k; break }; pick -= w }
            let width = rects[surface].width - Self.margin * 2
            // Make sure the first few always include at least one cat and one dog.
            let kind: WalkerKind = walkers.count == 1 ? .cat : walkers.count == 2 ? .dog : .random()
            walkers.append(Walker(kind: kind,
                                  surface: surface,
                                  x: Self.margin + .random(in: 0...max(1, width)),
                                  dir: Bool.random() ? 1 : -1,
                                  speed: .random(in: kind.speedRange)))
        }
    }

    private func step(_ w: inout Walker, t: Double, dt: Double, rects: [CGRect], phase: DayPhase) {
        let rect = rects[w.surface]
        let lo = Self.margin, hi = rect.width - Self.margin
        if let b = w.bubble, t > b.until { w.bubble = nil }

        switch w.mode {
        case .idle(let until):
            w.x = min(max(w.x, lo), hi)
            if t >= until {
                w.mode = .walk
                if Double.random(in: 0..<1) < 0.4 { w.dir *= -1 }
            }

        case .hop(_, _, let to, let toX, let start):
            if t - start >= Self.hopDuration {
                w.surface = to
                w.x = toX
                w.mode = .walk
            }

        case .walk:
            w.x += w.dir * w.speed * dt
            w.stride += Double(w.speed) * dt / 5

            if w.x <= lo || w.x >= hi {
                w.x = min(max(w.x, lo), hi)
                if let next = neighbour(of: w.surface, goingRight: w.dir > 0, rects: rects), Double.random(in: 0..<1) < 0.65 {
                    let nr = rects[next]
                    w.mode = .hop(from: w.surface, fromX: w.x, to: next,
                                  toX: w.dir > 0 ? Self.margin + 4 : nr.width - Self.margin - 4, start: t)
                } else {
                    w.dir *= -1
                    w.mode = .idle(until: t + .random(in: 0.4...1.6))
                }
            } else if Double.random(in: 0..<1) < 0.06 * dt {
                // Stop for a moment, maybe say something.
                w.mode = .idle(until: t + .random(in: 1.5...4))
                if Bool.random() { w.bubble = (bubbleText(phase, w.kind), t + 2.6) }
            }
        }
    }

    /// The card next door on the same row, if the gap is small enough to hop.
    private func neighbour(of s: Int, goingRight: Bool, rects: [CGRect]) -> Int? {
        let r = rects[s]
        return rects.indices.first { k in
            guard k != s, rects[k].width > 40, abs(rects[k].minY - r.minY) < 6 else { return false }
            let gap = goingRight ? rects[k].minX - r.maxX : r.minX - rects[k].maxX
            return gap >= 0 && gap < 44
        }
    }

    private func bubbleText(_ phase: DayPhase, _ kind: WalkerKind) -> String {
        switch kind {
        case .cat: return (phase == .night ? ["z", "♥", "…"] : ["♥", "…", "♪", "?"]).randomElement()!
        case .dog: return (phase == .night ? ["z", "♥", "!"] : ["!", "♥", "♪", "!!"]).randomElement()!
        case .person: break
        }
        switch phase {
        case .morning: return ["☕", "♪", "☀", "!"].randomElement()!
        case .afternoon: return ["💡", "♪", "!", "✎"].randomElement()!
        case .evening: return ["♪", "…", "★", "✓"].randomElement()!
        case .night: return ["z", "★", "…", "☾"].randomElement()!
        }
    }

    private func snapshot(_ w: Walker, t: Double, rects: [CGRect]) -> WalkerSnapshot {
        let bubble = w.bubble?.text
        let wagSpeed = w.kind == .dog ? 9.0 : 2.0
        let wag = Int(t * wagSpeed + Double(w.seed)) % 2 == 0
        switch w.mode {
        case .hop(let from, let fromX, let to, let toX, let start):
            let a = CGPoint(x: rects[from].minX + fromX, y: rects[from].minY)
            let b = CGPoint(x: rects[to].minX + toX, y: rects[to].minY)
            let u = CGFloat(min(max((t - start) / Self.hopDuration, 0), 1))
            let x = a.x + (b.x - a.x) * u
            let lift = w.kind == .cat ? Self.hopHeight * 1.3 : Self.hopHeight
            let y = a.y + (b.y - a.y) * u - lift * 4 * u * (1 - u)
            return WalkerSnapshot(foot: CGPoint(x: x, y: y), facingRight: w.dir > 0, frame: 0, kind: w.kind, look: w.look, bubble: bubble, wag: wag)
        case .idle:
            let r = rects[w.surface]
            return WalkerSnapshot(foot: CGPoint(x: r.minX + w.x, y: r.minY), facingRight: w.dir > 0, frame: 1, kind: w.kind, look: w.look, bubble: bubble, wag: wag)
        case .walk:
            let r = rects[w.surface]
            let cycle = [0, 1, 2, 1][Int(w.stride) % 4]
            return WalkerSnapshot(foot: CGPoint(x: r.minX + w.x, y: r.minY), facingRight: w.dir > 0, frame: cycle, kind: w.kind, look: w.look, bubble: bubble, wag: wag)
        }
    }
}

// MARK: - Pixel sprites

private let pixel: CGFloat = 2.5

/// Person, 6 × 11, facing right. h hair · s skin · k eye · c shirt · p pants · b shoes
private let personBody = [
    "..hhh.",
    ".hhhhh",
    ".hssks",
    "..sss.",
    ".cccc.",
    "cccccc",
    "s.cc.s",
    ".pppp.",
]
private let personLegs: [[String]] = [
    [".p..p.", "p....p", "b....b"],   // stride
    [".p..p.", ".p..p.", ".b..b."],   // standing
    ["..pp..", "..pp..", "..bb.."],   // passing
]

/// Cat, 12 × 7, facing right. f fur · d dark fur · e eye · n nose · t tail
private func catRows(frame: Int, tailUp: Bool) -> [String] {
    let body = [
        tailUp ? "t........d.d" : ".........d.d",
        "t........fff",
        tailUp ? ".........fef" : "t........fef",
        ".tfdfffdfffn",
        "..fffffffff.",
    ]
    let legs: [[String]] = [
        ["..f.f...f.f.", ".f...f.f...f"],
        ["..f.f...f.f.", "..f.f...f.f."],
        ["...ff....ff.", "...ff....ff."],
    ]
    return body + legs[frame]
}

/// Dog, 13 × 8, facing right. f fur · d dark fur (ear) · e eye · n nose · r collar · t tail
private func dogRows(frame: Int, wag: Bool) -> [String] {
    let body = [
        wag ? "t.......dfff." : "........dfff.",
        "t.......ffefn",
        wag ? "........rfff." : "t.......rfff.",
        ".tfffffffff..",
        "..fffffffff..",
        "..fffffffff..",
    ]
    let legs: [[String]] = [
        ["..f.f..f.f...", ".f...f.f...f."],
        ["..ff....ff...", "..ff....ff..."],
        ["...ff...ff...", "...ff...ff..."],
    ]
    return body + legs[frame]
}

private func drawWalker(_ ctx: inout GraphicsContext, _ w: WalkerSnapshot, night: Bool) {
    let rows: [String]
    switch w.kind {
    case .person: rows = personBody + personLegs[w.frame]
    case .cat: rows = catRows(frame: w.frame, tailUp: w.wag)
    case .dog: rows = dogRows(frame: w.frame, wag: w.wag)
    }
    let cols = rows[0].count
    let width = CGFloat(cols) * pixel
    let originX = (w.foot.x - width / 2).rounded()
    let originY = (w.foot.y - CGFloat(rows.count) * pixel + 1).rounded()

    // Soft contact shadow on the roof
    ctx.fill(Path(ellipseIn: CGRect(x: w.foot.x - width / 2 - 1, y: w.foot.y - 1.5, width: width + 2, height: 3)), with: .color(.black.opacity(0.3)))

    if night && w.kind == .person {
        let hand = CGPoint(x: w.foot.x + (w.facingRight ? 7 : -7), y: originY + 6.5 * pixel)
        let lantern = Color(hex: "#ffcf7a")
        ctx.fill(Path(ellipseIn: CGRect(x: hand.x - 12, y: hand.y - 12, width: 24, height: 24)), with: .color(lantern.opacity(0.28)))
        ctx.fill(Path(CGRect(x: hand.x - 1.5, y: hand.y - 1, width: 3, height: 4)), with: .color(lantern))
    }

    let look = w.look
    for (r, row) in rows.enumerated() {
        for (c, ch) in row.enumerated() where ch != "." {
            let color: Color
            switch (w.kind, ch) {
            case (.person, "h"): color = look.hair
            case (.person, "s"): color = look.skin
            case (.person, "c"): color = look.shirt
            case (.person, "p"): color = look.pants
            case (.person, "b"): color = look.shoes
            case (.person, "k"): color = Color(hex: "#111111")
            case (_, "f"), (_, "t"): color = look.fur
            case (_, "d"): color = look.furDark
            case (_, "e"): color = look.eye
            case (.cat, "n"): color = Color(hex: "#ff8fa3")
            case (_, "n"): color = Color(hex: "#151515")
            case (_, "r"): color = Color(hex: "#e11d48")
            default: color = look.fur
            }
            let col = w.facingRight ? c : cols - 1 - c
            ctx.fill(Path(CGRect(x: originX + CGFloat(col) * pixel, y: originY + CGFloat(r) * pixel, width: pixel, height: pixel)),
                     with: .color(color))
        }
    }

    if let text = w.bubble {
        let bw: CGFloat = text.count > 1 ? 22 : 18
        let bubble = CGRect(x: w.foot.x - bw / 2, y: originY - 21, width: bw, height: 16)
        ctx.fill(Path(roundedRect: bubble, cornerRadius: 5), with: .color(.white.opacity(0.94)))
        var tail = Path()
        tail.move(to: CGPoint(x: w.foot.x - 2, y: bubble.maxY))
        tail.addLine(to: CGPoint(x: w.foot.x + 2, y: bubble.maxY))
        tail.addLine(to: CGPoint(x: w.foot.x, y: bubble.maxY + 3))
        tail.closeSubpath()
        ctx.fill(tail, with: .color(.white.opacity(0.94)))
        ctx.draw(Text(text).font(.system(size: 10, weight: .bold)).foregroundColor(Color(hex: "#222533")),
                 at: CGPoint(x: bubble.midX, y: bubble.midY))
    }
}
