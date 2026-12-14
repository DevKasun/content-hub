import SwiftUI
import AppKit

// MARK: - Time of day

/// Which scene the Overview shows. Driven purely by the local clock — no network, no weather.
enum DayPhase: String, CaseIterable {
    case morning, afternoon, evening, night

    init(date: Date) {
        // Dev aid: launch with `-OverviewPhase afternoon` (Xcode scheme arguments) to preview a scene.
        if let forced = UserDefaults.standard.string(forKey: "OverviewPhase"), let p = DayPhase(rawValue: forced) {
            self = p
            return
        }
        switch Calendar.current.component(.hour, from: date) {
        case 5..<12: self = .morning
        case 12..<17: self = .afternoon
        case 17..<20: self = .evening
        default: self = .night
        }
    }
}

// MARK: - Colour helpers

private struct RGB {
    var r: Double, g: Double, b: Double

    init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }

    init(_ hex: String) {
        var s = hex
        s.removeAll { $0 == "#" }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        r = Double(v >> 16 & 0xFF) / 255
        g = Double(v >> 8 & 0xFF) / 255
        b = Double(v & 0xFF) / 255
    }

    func mix(_ o: RGB, _ t: Double) -> RGB { RGB(r: r + (o.r - r) * t, g: g + (o.g - g) * t, b: b + (o.b - b) * t) }
    func scaled(_ k: Double) -> RGB { RGB(r: min(1, r * k), g: min(1, g * k), b: min(1, b * k)) }
    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: 1) }
}

/// Every colour the scene needs for one time of day. The landscape is painted in daylight
/// colours and then "lit" (tinted + dimmed) so morning, sunset and moonlight feel consistent.
private struct SceneStyle {
    let sky: [Gradient.Stop]
    let sunPos: CGPoint, sunRadius: CGFloat
    let sunCore: Color, sunGlow: Color, glowSize: CGFloat
    let rays: Double, isMoon: Bool, stars: Bool
    let cloudLight: Color, cloudShade: Color, cloudRim: Color, cloudCount: Int
    let farMtn: [Color], nearMtn: [Color], haze: Color
    let hills: [[Color]]
    let field: Color
    let treeDark: Color, treeMid: Color, treeLight: Color, trunk: Color
    let meadow: [Color]
    let grass: [Color]
    let flower: Color, flowerHeart: Color
    let scrimTop: Double

    init(_ phase: DayPhase) {
        let tintHex: String, amount: Double, bright: Double
        switch phase {
        case .morning:
            (tintHex, amount, bright) = ("#ffc6a8", 0.2, 0.96)
            sky = [.init(color: Color(hex: "#79afe9"), location: 0), .init(color: Color(hex: "#b4cdf3"), location: 0.38),
                   .init(color: Color(hex: "#ffd8c6"), location: 0.62), .init(color: Color(hex: "#ffe9d4"), location: 0.8)]
            sunPos = CGPoint(x: 0.76, y: 0.4); sunRadius = 0.045
            sunCore = Color(hex: "#fff7ea"); sunGlow = Color(hex: "#ffc8a6"); glowSize = 7
            rays = 0.6; isMoon = false; stars = false
            cloudLight = Color(hex: "#fff3ec"); cloudShade = Color(hex: "#d6bfd8"); cloudRim = Color(hex: "#ffd6b8"); cloudCount = 6
            scrimTop = 0.34
        case .afternoon:
            (tintHex, amount, bright) = ("#fff3c4", 0.04, 1.03)
            sky = [.init(color: Color(hex: "#0f55cf"), location: 0), .init(color: Color(hex: "#2d84e8"), location: 0.3),
                   .init(color: Color(hex: "#78c0f6"), location: 0.52), .init(color: Color(hex: "#d2efff"), location: 0.68)]
            sunPos = CGPoint(x: 0.32, y: 0.09); sunRadius = 0.05
            sunCore = .white; sunGlow = Color(hex: "#fff6cf"); glowSize = 6
            rays = 1; isMoon = false; stars = false
            cloudLight = .white; cloudShade = Color(hex: "#c2d4ee"); cloudRim = .white; cloudCount = 7
            scrimTop = 0.4
        case .evening:
            (tintHex, amount, bright) = ("#ff6a2c", 0.38, 0.8)
            sky = [.init(color: Color(hex: "#272059"), location: 0), .init(color: Color(hex: "#86407f"), location: 0.25),
                   .init(color: Color(hex: "#e0615a"), location: 0.42), .init(color: Color(hex: "#ff9a48"), location: 0.55),
                   .init(color: Color(hex: "#ffcb6e"), location: 0.66)]
            sunPos = CGPoint(x: 0.62, y: 0.43); sunRadius = 0.075
            sunCore = Color(hex: "#fff1b4"); sunGlow = Color(hex: "#ff8a3a"); glowSize = 6
            rays = 0.7; isMoon = false; stars = false
            cloudLight = Color(hex: "#ffbf8c"); cloudShade = Color(hex: "#9a4d79"); cloudRim = Color(hex: "#ffe3a3"); cloudCount = 6
            scrimTop = 0.3
        case .night:
            (tintHex, amount, bright) = ("#1a2766", 0.62, 0.42)
            sky = [.init(color: Color(hex: "#040919"), location: 0), .init(color: Color(hex: "#0c1640"), location: 0.32),
                   .init(color: Color(hex: "#1c2a66"), location: 0.55), .init(color: Color(hex: "#2a3878"), location: 0.68)]
            sunPos = CGPoint(x: 0.74, y: 0.16); sunRadius = 0.055
            sunCore = Color(hex: "#f7f3e4"); sunGlow = Color(hex: "#9fb3ff"); glowSize = 5
            rays = 0; isMoon = true; stars = true
            cloudLight = Color(hex: "#384584"); cloudShade = Color(hex: "#1f2858"); cloudRim = Color(hex: "#a8b8f0"); cloudCount = 4
            scrimTop = 0.18
        }

        let tint = RGB(tintHex)
        func lit(_ hex: String) -> Color { RGB(hex).mix(tint, amount).scaled(bright).color }

        farMtn = [lit("#6f98cf"), lit("#a9c8ea")]
        nearMtn = [lit("#4a8296"), lit("#83b7ad")]
        haze = lit("#cfe6f5")
        hills = [[lit("#86c96c"), lit("#62ae57")], [lit("#5eb44c"), lit("#3f983c")], [lit("#4aa43a"), lit("#2f862e")]]
        field = lit("#b2e07a")
        treeDark = lit("#1d5427"); treeMid = lit("#2f7a33"); treeLight = lit("#6cb64b"); trunk = lit("#4a3426")
        meadow = [lit("#93d651"), lit("#3e9628")]
        grass = [lit("#2d7a22"), lit("#4fa82e"), lit("#86cf48"), lit("#b4ea6a")]
        flower = lit("#ffffff"); flowerHeart = lit("#ffd54a")
    }
}

// MARK: - Public view

/// Animated anime-style meadow behind the Overview: clouds drift, grass and flowers ripple in the
/// wind, the trees sway, and the sky follows the time of day (sunrise, bright sun, sunset, full moon).
///
/// Drop your own artwork into Assets.xcassets named `overview-morning`, `overview-afternoon`,
/// `overview-evening` or `overview-night` and it replaces the drawn landscape for that time.
struct LiveSkyBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.everyMinute) { ctx in
            let phase = DayPhase(date: ctx.date)
            ZStack {
                SkyScene(phase: phase, animated: !reduceMotion)
                    .id(phase)
                    .transition(.opacity)
            }
            .animation(.easeInOut(duration: 2.5), value: phase)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Scene

private struct SkyScene: View {
    let phase: DayPhase
    let animated: Bool

    var body: some View {
        let style = SceneStyle(phase)
        let art = NSImage(named: "overview-\(phase.rawValue)")

        ZStack {
            if let art {
                Color.clear
                    .overlay(Image(nsImage: art).resizable().aspectRatio(contentMode: .fill))
                    .clipped()
            }

            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !animated)) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate
                ZStack {
                    if art == nil {
                        Canvas { ctx, size in drawWorld(&ctx, size, style, t) }
                    }
                    Canvas { ctx, size in drawParticles(&ctx, size, phase, t) }
                }
            }

            // Dim the whole scene a little so cards and data stay in front.
            Color.black.opacity(0.2)

            // Light shade behind the greeting so the header text stays readable.
            LinearGradient(stops: [.init(color: .black.opacity(style.scrimTop), location: 0),
                                   .init(color: .black.opacity(0), location: 0.35)],
                           startPoint: .top, endPoint: .bottom)
        }
    }
}

// MARK: - Helpers

/// Cheap deterministic pseudo-random number in 0..<1.
@inline(__always) private func rnd(_ i: Int, _ salt: Double) -> Double {
    let v = sin(Double(i) * 12.9898 + salt * 78.233) * 43758.5453
    return v - floor(v)
}

@inline(__always) private func wrap(_ v: Double, _ m: Double) -> Double {
    let r = v.truncatingRemainder(dividingBy: m)
    return r < 0 ? r + m : r
}

private func circle(_ c: CGPoint, _ r: CGFloat) -> CGRect { CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2) }

private typealias Peak = (x: Double, height: Double, width: Double)

private func ridgeY(_ u: Double, base: Double, peaks: [Peak], h: Double) -> Double {
    var y = base
    for p in peaks {
        let k = max(0, 1 - abs(u - p.x) / p.width)
        let shoulder = k * k * (3 - 2 * k)               // rounded flanks
        y -= p.height * h * (0.65 * shoulder + 0.35 * k)  // with a slightly pointed summit
    }
    return y + sin(u * 41) * h * 0.003
}

/// Foreground meadow edge: a gentle slope rising toward the right, like a hillside you're sitting on.
private func meadowY(_ u: Double, h: Double) -> Double {
    let y0 = h * 0.8, yc = h * 0.71, y1 = h * 0.68
    return (1 - u) * (1 - u) * y0 + 2 * u * (1 - u) * yc + u * u * y1
}

// MARK: - World

private func drawWorld(_ ctx: inout GraphicsContext, _ size: CGSize, _ s: SceneStyle, _ t: Double) {
    let w = size.width, h = size.height
    guard w > 0, h > 0 else { return }

    // Sky
    ctx.fill(Path(CGRect(origin: .zero, size: size)),
             with: .linearGradient(Gradient(stops: s.sky), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))

    if s.stars { drawStars(&ctx, w, h, t) }
    drawSun(&ctx, w, h, s, t)

    // Big anime cumulus clouds drifting behind the mountains
    let span = w + 900
    for i in 0..<s.cloudCount {
        let depth = 0.6 + rnd(i, 2) * 0.7
        let scale = h * 0.07 * depth
        let x = wrap(rnd(i, 3) * span + t * (2.5 + depth * 4), span) - 450
        let y = h * (0.16 + rnd(i, 1) * 0.22)
        drawCumulus(&ctx, CGPoint(x: x, y: y), scale, seed: i, s)
    }
    // A few small wisps higher up
    for i in 0..<4 {
        let x = wrap(rnd(i, 13) * span + t * 6, span) - 450
        let y = h * (0.05 + rnd(i, 14) * 0.1)
        let sc = h * 0.02
        var p = Path()
        for j in 0..<4 {
            let jx = x + (Double(j) - 1.5) * sc * 2.2 + rnd(i * 4 + j, 15) * sc
            p.addEllipse(in: CGRect(x: jx - sc * 1.8, y: y - sc * 0.22 + Double(j % 2) * sc * 0.25, width: sc * 3.6, height: sc * 0.45))
        }
        ctx.fill(p, with: .color(s.cloudLight.opacity(0.55)))
    }

    // Distant mountains
    let farPeaks: [Peak] = [(0.06, 0.06, 0.12), (0.19, 0.11, 0.08), (0.255, 0.15, 0.06), (0.42, 0.06, 0.14),
                            (0.66, 0.08, 0.12), (0.86, 0.11, 0.09), (0.97, 0.06, 0.1)]
    fillRidge(&ctx, w, h, base: h * 0.5, peaks: farPeaks, top: s.farMtn[0], bottom: s.farMtn[1], topY: h * 0.33)
    let nearPeaks: [Peak] = [(0.12, 0.045, 0.1), (0.3, 0.035, 0.12), (0.55, 0.05, 0.13), (0.78, 0.06, 0.1), (0.94, 0.04, 0.1)]
    fillRidge(&ctx, w, h, base: h * 0.545, peaks: nearPeaks, top: s.nearMtn[0], bottom: s.nearMtn[1], topY: h * 0.46)

    // Horizon haze
    ctx.fill(Path(CGRect(x: 0, y: h * 0.47, width: w, height: h * 0.12)),
             with: .linearGradient(Gradient(colors: [s.haze.opacity(0), s.haze.opacity(0.35), s.haze.opacity(0)]),
                                   startPoint: CGPoint(x: 0, y: h * 0.47), endPoint: CGPoint(x: 0, y: h * 0.59)))

    // Rolling green valley with fields and tree clumps
    let hillSpecs: [(base: Double, amp: Double, f: Double, slope: Double)] = [(0.565, 0.018, 2.2, 0.0), (0.615, 0.026, 1.6, -0.02), (0.675, 0.03, 1.2, -0.03)]
    for (k, spec) in hillSpecs.enumerated() {
        let yAt: (Double) -> Double = { u in
            h * (spec.base + spec.slope * (u - 0.5)) - h * spec.amp * sin(u * .pi * 2 * spec.f + Double(k) * 1.7)
        }
        var hill = Path()
        hill.move(to: CGPoint(x: 0, y: h))
        var x = 0.0
        while x <= w + 10 { hill.addLine(to: CGPoint(x: x, y: yAt(x / w))); x += 10 }
        hill.addLine(to: CGPoint(x: w, y: h))
        hill.closeSubpath()
        let topY = h * (spec.base - spec.amp - 0.02)
        ctx.fill(hill, with: .linearGradient(Gradient(colors: s.hills[k]), startPoint: CGPoint(x: 0, y: topY), endPoint: CGPoint(x: 0, y: topY + h * 0.12)))

        if k < 2 {
            // Field patches
            var fields = Path()
            for i in 0..<9 {
                let u = rnd(i + k * 20, 21)
                let fy = yAt(u) + h * (0.012 + rnd(i, 22) * 0.02)
                let fw = w * (0.04 + rnd(i, 23) * 0.05)
                fields.addEllipse(in: CGRect(x: u * w - fw / 2, y: fy, width: fw, height: h * 0.008))
            }
            ctx.fill(fields, with: .color(s.field.opacity(0.25)))
            // Tree clumps along the crest
            var dark = Path(), light = Path()
            let n = k == 0 ? 14 : 10
            for i in 0..<n {
                let u = rnd(i + k * 40, 31)
                let cx = u * w
                let cy = yAt(u) + h * 0.004
                let r = h * (k == 0 ? 0.008 : 0.013) * (0.7 + rnd(i, 32) * 0.6)
                for j in 0..<4 {
                    let c = CGPoint(x: cx + (Double(j) - 1.5) * r * 0.9, y: cy - r * (0.4 + rnd(i * 4 + j, 33) * 0.6))
                    dark.addEllipse(in: circle(c, r))
                    if j % 2 == 0 { light.addEllipse(in: circle(CGPoint(x: c.x - r * 0.25, y: c.y - r * 0.3), r * 0.5)) }
                }
            }
            ctx.fill(dark, with: .color(s.treeDark))
            ctx.fill(light, with: .color(s.treeMid))
        }
    }

    // Right-hand tree trunk standing on the meadow
    let trunkX = w * 0.955
    var trunk = Path()
    trunk.move(to: CGPoint(x: trunkX, y: h * 0.72))
    trunk.addLine(to: CGPoint(x: trunkX + w * 0.012, y: h * 0.3))
    trunk.addLine(to: CGPoint(x: w + 10, y: h * 0.22))
    trunk.addLine(to: CGPoint(x: w + 10, y: h * 0.72))
    trunk.closeSubpath()
    ctx.fill(trunk, with: .color(s.trunk))
    var bark = Path()
    bark.move(to: CGPoint(x: trunkX + w * 0.006, y: h * 0.72))
    bark.addLine(to: CGPoint(x: trunkX + w * 0.014, y: h * 0.32))
    bark.addLine(to: CGPoint(x: trunkX + w * 0.022, y: h * 0.31))
    bark.addLine(to: CGPoint(x: trunkX + w * 0.016, y: h * 0.72))
    bark.closeSubpath()
    ctx.fill(bark, with: .color(.black.opacity(0.22)))

    // Foreground meadow + grass blowing in the wind
    var meadow = Path()
    meadow.move(to: CGPoint(x: 0, y: h))
    meadow.addLine(to: CGPoint(x: 0, y: meadowY(0, h: h)))
    meadow.addQuadCurve(to: CGPoint(x: w, y: h * 0.68), control: CGPoint(x: w * 0.5, y: h * 0.71))
    meadow.addLine(to: CGPoint(x: w, y: h))
    meadow.closeSubpath()
    ctx.fill(meadow, with: .linearGradient(Gradient(colors: s.meadow), startPoint: CGPoint(x: 0, y: h * 0.68), endPoint: CGPoint(x: 0, y: h)))
    drawGrass(&ctx, w, h, s, t)

    // Tree shade falling across the near grass, like sitting under a tree
    ctx.fill(Path(CGRect(x: 0, y: h * 0.84, width: w, height: h * 0.16)),
             with: .linearGradient(Gradient(colors: [s.treeDark.opacity(0), s.treeDark.opacity(0.75)]),
                                   startPoint: CGPoint(x: 0, y: h * 0.84), endPoint: CGPoint(x: 0, y: h)))

    // Framing trees in the top corners, swaying gently
    drawFoliage(&ctx, w, h, s, t, right: false)
    drawFoliage(&ctx, w, h, s, t, right: true)
}

private func fillRidge(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double, base: Double, peaks: [Peak], top: Color, bottom: Color, topY: Double) {
    var p = Path()
    p.move(to: CGPoint(x: 0, y: h))
    var x = 0.0
    while x <= w + 6 { p.addLine(to: CGPoint(x: x, y: ridgeY(x / w, base: base, peaks: peaks, h: h))); x += 6 }
    p.addLine(to: CGPoint(x: w, y: h))
    p.closeSubpath()
    ctx.fill(p, with: .linearGradient(Gradient(colors: [top, bottom]), startPoint: CGPoint(x: 0, y: topY), endPoint: CGPoint(x: 0, y: base + h * 0.04)))
}

private func drawStars(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
    for i in 0..<140 {
        let c = CGPoint(x: rnd(i, 1) * w, y: rnd(i, 2) * h * 0.48)
        let r = 0.5 + rnd(i, 3) * 1.3
        let tw = 0.35 + 0.65 * abs(sin(t * (0.4 + rnd(i, 4) * 1.4) + Double(i)))
        ctx.fill(Path(ellipseIn: circle(c, r)), with: .color(.white.opacity(0.9 * tw)))
    }
}

private func drawSun(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double, _ s: SceneStyle, _ t: Double) {
    let c = CGPoint(x: s.sunPos.x * w, y: s.sunPos.y * h)
    let r = s.sunRadius * h
    let breathe = 1 + 0.05 * sin(t * 0.45)
    let gr = r * s.glowSize * breathe
    ctx.fill(Path(ellipseIn: circle(c, gr)),
             with: .radialGradient(Gradient(colors: [s.sunGlow.opacity(0.85), s.sunGlow.opacity(0.3), s.sunGlow.opacity(0)]),
                                   center: c, startRadius: r * 0.8, endRadius: gr))

    if s.rays > 0 {
        let len = max(w, h) * 1.2
        for i in 0..<12 {
            let a = Double(i) * .pi / 6 + t * 0.01 + sin(t * 0.2 + Double(i)) * 0.05
            let spread = 0.025 + rnd(i, 4) * 0.03
            let op = s.rays * 0.1 * (0.55 + 0.45 * sin(t * 0.35 + Double(i) * 1.7))
            var ray = Path()
            ray.move(to: c)
            ray.addLine(to: CGPoint(x: c.x + cos(a - spread) * len, y: c.y + sin(a - spread) * len))
            ray.addLine(to: CGPoint(x: c.x + cos(a + spread) * len, y: c.y + sin(a + spread) * len))
            ray.closeSubpath()
            ctx.fill(ray, with: .radialGradient(Gradient(colors: [s.sunGlow.opacity(op), s.sunGlow.opacity(0)]), center: c, startRadius: r, endRadius: len * 0.6))
        }
    }

    ctx.fill(Path(ellipseIn: circle(c, r)), with: .color(s.sunCore))

    if s.isMoon {
        // Full moon with soft maria
        let maria: [(Double, Double, Double)] = [(-0.3, -0.2, 0.28), (0.25, -0.05, 0.22), (-0.05, 0.35, 0.2), (0.35, 0.4, 0.12), (-0.45, 0.25, 0.1)]
        var m = Path()
        for (dx, dy, rr) in maria { m.addEllipse(in: circle(CGPoint(x: c.x + dx * r, y: c.y + dy * r), rr * r)) }
        ctx.fill(m, with: .color(Color(hex: "#cfcab8").opacity(0.55)))
    } else if s.rays >= 1 {
        // Anime lens flare toward the centre of the view
        let target = CGPoint(x: w * 0.55, y: h * 0.45)
        for (k, f) in [0.35, 0.55, 0.8, 1.05].enumerated() {
            let p = CGPoint(x: c.x + (target.x - c.x) * f, y: c.y + (target.y - c.y) * f)
            let fr = r * [0.35, 0.6, 0.25, 0.9][k]
            ctx.fill(Path(ellipseIn: circle(p, fr)), with: .color(.white.opacity(0.12 + 0.04 * sin(t * 0.6 + Double(k)))))
        }
    }
}

private func drawCumulus(_ ctx: inout GraphicsContext, _ c: CGPoint, _ s: CGFloat, seed: Int, _ st: SceneStyle) {
    // Puffs: a flat-ish base row plus a few towering puffs in the middle, like summer cumulus.
    var puffs: [(CGPoint, CGFloat)] = []
    let base = 6 + seed % 3
    for k in 0..<base {
        let u = Double(k) / Double(base - 1)
        let r = (0.42 + sin(u * .pi) * 0.22 + rnd(seed * 31 + k, 5) * 0.12) * s
        puffs.append((CGPoint(x: c.x + (u - 0.5) * 2.8 * s, y: c.y - r * 0.55), r))
    }
    let towers = 3 + seed % 3
    for k in 0..<towers {
        let u = (Double(k) + 0.5) / Double(towers)
        let lift = (0.55 + sin(u * .pi) * (0.55 + rnd(seed * 17 + k, 7) * 0.6)) * s
        let r = (0.5 + rnd(seed * 17 + k, 8) * 0.3) * s
        puffs.append((CGPoint(x: c.x + (u - 0.5) * 1.7 * s, y: c.y - lift), r))
    }

    var shade = Path(), light = Path(), rim = Path()
    shade.addEllipse(in: CGRect(x: c.x - 1.7 * s, y: c.y - 0.3 * s, width: 3.4 * s, height: 0.45 * s))
    for (p, r) in puffs {
        shade.addEllipse(in: circle(CGPoint(x: p.x, y: p.y + r * 0.12), r))
        light.addEllipse(in: circle(CGPoint(x: p.x - r * 0.06, y: p.y - r * 0.1), r * 0.88))
        rim.addEllipse(in: circle(CGPoint(x: p.x - r * 0.16, y: p.y - r * 0.26), r * 0.62))
    }
    ctx.fill(shade, with: .color(st.cloudShade))
    ctx.fill(light, with: .color(st.cloudLight))
    ctx.fill(rim, with: .color(st.cloudRim.opacity(0.4)))
}

private func drawGrass(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double, _ s: SceneStyle, _ t: Double) {
    let rows = 7
    var flowers = Path(), hearts = Path()
    for r in 0..<rows {
        let rd = Double(r)
        let drop = h * 0.036 * rd
        let height = h * (0.03 + rd * 0.016)
        let spacing = 5.5 + rd * 1.6
        let bw = 1.4 + rd * 0.7
        var tones = [Path(), Path(), Path(), Path()]
        var x = -spacing * rnd(r, 50)
        var i = 0
        while x < w + 20 {
            let jitterX = x + (rnd(i + r * 977, 51) - 0.5) * spacing
            let base = meadowY(max(0, min(1, jitterX / w)), h: h) + drop + h * 0.006
            let hgt = height * (0.65 + rnd(i + r * 977, 52) * 0.7)
            // Wind: a travelling gust wave plus individual flutter, always leaning a little to the right.
            let gustPhase = jitterX / w * 2 * .pi * 1.1 - t * 0.85
            let gust = pow(max(0, sin(gustPhase)), 2) * 0.9
            let flutter = sin(t * 2.2 + jitterX * 0.05 + rd) * 0.16
            let bend = (0.22 + gust + flutter) * hgt * 0.55
            let tip = CGPoint(x: jitterX + bend, y: base - hgt * (1 - 0.12 * gust))
            var blade = Path()
            blade.move(to: CGPoint(x: jitterX - bw, y: base))
            blade.addQuadCurve(to: tip, control: CGPoint(x: jitterX - bw * 0.3 + bend * 0.3, y: base - hgt * 0.55))
            blade.addQuadCurve(to: CGPoint(x: jitterX + bw, y: base), control: CGPoint(x: jitterX + bw * 0.6 + bend * 0.35, y: base - hgt * 0.5))
            blade.closeSubpath()
            let toneRoll = rnd(i + r * 977, 53)
            let tone = r < 2 ? (toneRoll < 0.5 ? 1 : 2) : (toneRoll < 0.3 ? 0 : toneRoll < 0.7 ? 1 : toneRoll < 0.92 ? 2 : 3)
            tones[tone].addPath(blade)

            if r >= 2 && rnd(i + r * 977, 54) < 0.03 {
                let fc = CGPoint(x: jitterX + bend * 0.55, y: base - hgt * 0.55)
                let pr = 1.3 + rd * 0.35
                for k in 0..<5 {
                    let a = Double(k) / 5 * 2 * .pi
                    flowers.addEllipse(in: circle(CGPoint(x: fc.x + cos(a) * pr, y: fc.y + sin(a) * pr), pr))
                }
                hearts.addEllipse(in: circle(fc, pr * 0.7))
            }
            x += spacing
            i += 1
        }
        for (k, p) in tones.enumerated() { ctx.fill(p, with: .color(s.grass[k])) }
    }
    ctx.fill(flowers, with: .color(s.flower))
    ctx.fill(hearts, with: .color(s.flowerHeart))
}

private func drawFoliage(_ ctx: inout GraphicsContext, _ w: Double, _ h: Double, _ s: SceneStyle, _ t: Double, right: Bool) {
    let count = right ? 34 : 26
    let salt = right ? 60.0 : 70.0
    let reachX = right ? 0.24 : 0.2
    let reachY = right ? 0.34 : 0.2
    let sway = sin(t * 0.8 + salt) * 3
    var dark = Path(), mid = Path(), light = Path()
    for k in 0..<count {
        let u = pow(rnd(k, salt), 1.4)                 // denser toward the corner
        let v = pow(rnd(k, salt + 1), 1.2) * (1 - u * 0.55)
        let fromEdge = u * w * reachX
        let x = right ? w + w * 0.03 - fromEdge : -w * 0.03 + fromEdge
        let y = -h * 0.05 + v * h * reachY
        let r = h * (0.035 + rnd(k, salt + 2) * 0.04)
        let wob = sway * (0.4 + v) + sin(t * 1.6 + Double(k)) * 1.2
        let c = CGPoint(x: x + wob, y: y + sin(t * 1.1 + Double(k)) * 0.8)
        dark.addEllipse(in: circle(c, r))
        mid.addEllipse(in: circle(CGPoint(x: c.x - r * 0.15, y: c.y - r * 0.2), r * 0.72))
        if k % 2 == 0 { light.addEllipse(in: circle(CGPoint(x: c.x - r * 0.32, y: c.y - r * 0.36), r * 0.32)) }
    }
    ctx.fill(dark, with: .color(s.treeDark))
    ctx.fill(mid, with: .color(s.treeMid))
    ctx.fill(light, with: .color(s.treeLight.opacity(0.85)))
}

// MARK: - Particles

private func drawParticles(_ ctx: inout GraphicsContext, _ size: CGSize, _ phase: DayPhase, _ t: Double) {
    let w = size.width, h = size.height
    guard w > 0, h > 0 else { return }

    switch phase {
    case .morning:
        // Petals drifting across on the breeze
        let petal = Color(hex: "#ffd0de")
        let loop = h + 80
        for i in 0..<18 {
            let s = 0.7 + rnd(i, 1) * 0.8
            let y = wrap(rnd(i, 2) * loop + t * (14 + rnd(i, 3) * 16), loop) - 40
            let x = wrap(rnd(i, 4) * w + t * (22 + rnd(i, 5) * 18) + sin(t * 0.8 + Double(i)) * 28, w)
            var pc = ctx
            pc.translateBy(x: x, y: y)
            pc.rotate(by: .radians(t * (0.4 + rnd(i, 6)) + Double(i)))
            pc.scaleBy(x: 1, y: 0.55 + 0.45 * abs(sin(t * 1.3 + Double(i))))
            pc.fill(Path(ellipseIn: CGRect(x: -4.5 * s, y: -2.6 * s, width: 9 * s, height: 5.2 * s)), with: .color(petal.opacity(0.85)))
        }

    case .afternoon:
        // Dandelion seeds carried by the wind
        for i in 0..<22 {
            let rr = 1.2 + rnd(i, 1) * 1.6
            let x = wrap(rnd(i, 4) * w + t * (18 + rnd(i, 3) * 14), w + 40) - 20
            let y = h * (0.3 + rnd(i, 2) * 0.55) + sin(t * 0.6 + Double(i) * 2) * 20
            ctx.fill(Path(ellipseIn: circle(CGPoint(x: x, y: y), rr * 2.6)), with: .color(.white.opacity(0.18)))
            ctx.fill(Path(ellipseIn: circle(CGPoint(x: x, y: y), rr)), with: .color(.white.opacity(0.85)))
        }

    case .evening:
        // Golden motes in the low sun
        let gold = Color(hex: "#ffd38f")
        for i in 0..<24 {
            let rr = 1.3 + rnd(i, 1) * 2
            let x = wrap(rnd(i, 2) * w + t * (6 + rnd(i, 3) * 8), w)
            let y = h * (0.35 + rnd(i, 4) * 0.6) + sin(t * 0.5 + Double(i)) * 16
            let tw = max(0, sin(t * (0.6 + rnd(i, 5)) + Double(i) * 2.3))
            ctx.fill(Path(ellipseIn: circle(CGPoint(x: x, y: y), rr * 3.2)), with: .color(gold.opacity(0.16 * tw)))
            ctx.fill(Path(ellipseIn: circle(CGPoint(x: x, y: y), rr)), with: .color(gold.opacity(0.9 * tw)))
        }

    case .night:
        // An occasional shooting star
        let cycle = 11.0
        let k = Int(floor(t / cycle))
        let prog = wrap(t, cycle)
        if prog < 0.9 {
            let a = 0.35 + rnd(k, 1) * 0.3
            let start = CGPoint(x: w * (0.15 + rnd(k, 2) * 0.6), y: h * (0.04 + rnd(k, 3) * 0.2))
            let dist = w * 0.35 * prog / 0.9
            let head = CGPoint(x: start.x + cos(a) * dist, y: start.y + sin(a) * dist)
            let tail = CGPoint(x: head.x - cos(a) * 140, y: head.y - sin(a) * 140)
            let fade = sin(prog / 0.9 * .pi)
            var streak = Path()
            streak.move(to: tail)
            streak.addLine(to: head)
            ctx.stroke(streak, with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.9 * fade)]), startPoint: tail, endPoint: head),
                       style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        }

        // Fireflies over the meadow
        let glow = Color(hex: "#dcff8f")
        for i in 0..<24 {
            let s = 0.5 + rnd(i, 1)
            let x = rnd(i, 2) * w + sin(t * 0.23 * s + Double(i)) * 70 + sin(t * 0.71 + Double(i) * 2) * 22
            let y = h * (0.62 + rnd(i, 3) * 0.33) + cos(t * 0.29 * s + Double(i)) * 36
            let pulse = pow(max(0, sin(t * 0.9 * s + Double(i) * 3)), 2)
            ctx.fill(Path(ellipseIn: circle(CGPoint(x: x, y: y), 11)), with: .color(glow.opacity(0.25 * pulse)))
            ctx.fill(Path(ellipseIn: circle(CGPoint(x: x, y: y), 2)), with: .color(glow.opacity(0.15 + 0.85 * pulse)))
        }
    }
}

#Preview("Overview background") {
    LiveSkyBackground().frame(width: 1100, height: 700)
}
