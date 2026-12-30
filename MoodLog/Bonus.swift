import SwiftUI

// What only the bonus themes have: moons, fruit, awnings and scales.

/// The better the mood, the fuller the moon. It waxes and wanes when the level changes.
struct MoonView: View {
    let level: Int
    let size: CGFloat
    let plain: Bool         // without colors, in some widgets

    var body: some View {
        let p = Theme.moon.palette(dark: true), lit = Lit(edge: [5: -1, 4: -0.56, 3: 0, 2: 0.56][level] ?? 1)
        ZStack {
            Circle().fill(plain ? .white.opacity(0.12) : rgb(p.line).opacity(0.35))
            Circle().strokeBorder((plain ? .white : rgb(p.ink)).opacity(level == 1 ? 0.75 : 0.3), lineWidth: max(0.8, size * 0.012))
            lit.fill(plain ? .white : rgb(p.ink))
            if size > 30, !plain { Seas().fill(rgb(0xDED4BB)).clipShape(lit) }
        }
        .frame(width: size, height: size)
        .animation(.smooth, value: level)
    }

    /// The sunlit part. `edge` is where the shadow ends: -1 on the left for a full moon, 1 on the right for a new one.
    nonisolated private struct Lit: Shape {
        var edge: Double
        var animatableData: Double { get { edge } set { edge = newValue } }

        func path(in box: CGRect) -> Path {
            let r = box.width / 2, turn = stride(from: -90.0, through: 90, by: 5).map { $0 * .pi / 180 }
            func at(_ a: Double, _ wide: Double) -> CGPoint { CGPoint(x: box.midX + r * wide * cos(a), y: box.midY + r * sin(a)) }
            var p = Path()
            p.addLines(turn.map { at($0, 1) } + turn.reversed().map { at($0, edge) })
            p.closeSubpath()
            return p
        }
    }

    nonisolated private struct Seas: Shape {
        func path(in box: CGRect) -> Path {
            let r = box.width / 2
            var p = Path()
            for (x, y, w, h) in [(-0.32, -0.38, 0.27, 0.2), (-0.05, -0.52, 0.16, 0.12), (0.3, -0.3, 0.2, 0.17), (0.46, -0.04, 0.15, 0.17),
                                 (-0.52, 0.02, 0.16, 0.27), (0.12, -0.06, 0.12, 0.08), (-0.22, 0.42, 0.14, 0.1), (0.62, -0.36, 0.08, 0.11)] {
                p.addEllipse(in: CGRect(x: box.midX + (x - w) * r, y: box.midY + (y - h) * r, width: 2 * w * r, height: 2 * h * r))
            }
            return p
        }
    }
}

/// An orange, a strawberry, a pear, a plum or a lemon, in a box of 100 by 100. Its face goes on top.
struct Fruit {
    let c: GraphicsContext
    let k: Double
    let level: Int
    let fill: Color
    let plain: Bool

    private static let green = 0x2F8A4A, wood = 0x6B4423

    /// A closed curve around the middle: where it starts, then two handles and an end for each piece.
    private func curve(_ n: [Double], _ place: CGAffineTransform = .identity) -> Path {
        func at(_ i: Int) -> CGPoint { CGPoint(x: n[i], y: n[i + 1]) }
        var p = Path()
        p.move(to: at(0))
        for i in stride(from: 2, to: n.count, by: 6) { p.addCurve(to: at(i + 4), control1: at(i), control2: at(i + 2)) }
        return p.applying(place).applying(CGAffineTransform(translationX: 50, y: 52).concatenating(.init(scaleX: k, y: k)))
    }

    private func line(_ n: [Double], _ width: Double, _ color: Color) {
        c.stroke(curve(n), with: .color(color), style: StrokeStyle(lineWidth: width * k, lineCap: .round))
    }

    private func oval(_ rx: Double, _ ry: Double, _ y: Double) -> Path {
        Path(ellipseIn: CGRect(x: (50 - rx) * k, y: (52 + y - ry) * k, width: 2 * rx * k, height: 2 * ry * k))
    }

    private var body: Path {
        switch level {
        case 5: oval(37, 37, 3)
        case 4: curve([0, -24, 10, -31, 33, -28, 33, -9, 33, 12, 13, 37, 0, 37, -13, 37, -33, 12, -33, -9, -33, -28, -10, -31, 0, -24])
        case 2: oval(33, 36, 2)
        case 1: curve([-45, 2, -41, -3, -38, -5, -34, -11, -26, -24, -14, -29, 0, -29, 14, -29, 26, -24, 34, -11, 38, -5, 41, -3, 45, 2,
                       41, 7, 38, 9, 34, 14, 26, 26, 14, 31, 0, 31, -14, 31, -26, 26, -34, 14, -38, 9, -41, 7, -45, 2], .init(rotationAngle: -0.14))
        default: curve([0, -34, 9, -34, 12, -27, 13, -18, 14, -8, 29, -2, 29, 15, 29, 30, 16, 37, 0, 37, -16, 37, -29, 30, -29, 15,
                        -29, -2, -14, -8, -13, -18, -12, -27, -9, -34, 0, -34])
        }
    }

    private func leaf(_ x: Double, _ y: Double, _ turn: Double, _ size: Double) {
        let place = CGAffineTransform(scaleX: size, y: size).concatenating(.init(rotationAngle: turn * .pi / 180)).concatenating(.init(translationX: x, y: y))
        c.fill(curve([0, 0, 4, -12, 16, -16, 27, -12, 23, -2, 12, 4, 0, 0], place), with: .color(paint(Self.green)))
    }

    private func paint(_ hex: Int) -> Color { plain ? .white.opacity(0.6) : rgb(hex) }

    func draw() {
        if plain { c.fill(body, with: .color(.white.opacity(0.25))) } else {
            // The shade is what's left of the fruit when its light side is laid over it, a little up and to the left.
            c.fill(body, with: .color(fill))
            c.fill(body, with: .color(.black.opacity(0.14)))
            var light = c
            light.clip(to: body)
            light.fill(body.applying(.init(translationX: -7 * k, y: -4 * k)), with: .color(fill))
        }
        switch level {
        case 5:
            line([0, -32, 0, -34, 0, -38, 0, -40], 4, paint(Self.wood))
            leaf(0, -33, 0, 1.05)
            if !plain { line([-22, -14, -19, -20, -14, -24, -8, -26], 5, .white.opacity(0.4)) }
        case 4:
            if !plain {
                for (x, y) in [(-20.0, -9.0), (20, -10), (-24, 6), (24, 5), (-14, 22), (14, 21), (0, 29), (0, -12)] {
                    c.fill(Path(ellipseIn: CGRect(x: (50 + x - 1.7) * k, y: (52 + y - 2.7) * k, width: 3.4 * k, height: 5.4 * k)), with: .color(rgb(0xFFE3A3)))
                }
            }
            line([0, -28, 0, -31, 0, -35, 0, -38], 4, paint(Self.green))
            c.fill(curve([0, -22, -6, -18, -14, -17, -21, -20, -15, -24, -12, -29, -14, -35, -7, -34, -3, -31, 0, -27, 3, -31, 7, -34, 14, -35,
                          12, -29, 15, -24, 21, -20, 14, -17, 6, -18, 0, -22]), with: .color(paint(Self.green)))
        case 2:
            if !plain { line([-3, -33, -12, -24, -13, -16, -11, -10], 3.5, .black.opacity(0.2)) }
            line([-2, -34, -2, -36, -2, -40, -2, -42], 4, paint(Self.wood))
            leaf(-1, -37, 6, 0.8)
        case 1: if !plain { line([-24, -12, -19, -17, -14, -20, -9, -21], 5, .white.opacity(0.5)) }
        default:
            line([0, -33, 0, -39, 2, -42, 5, -45], 4, paint(Self.wood))
            leaf(3, -38, 18, 0.85)
        }
    }
}

// MARK: Fruit Stand

private struct StallKey: EnvironmentKey { static let defaultValue = Stall.entries }

extension EnvironmentValues {
    /// Which of the stand's stalls this page is.
    var stall: Stall {
        get { self[StallKey.self] }
        set { self[StallKey.self] = newValue }
    }
}

extension Stall {
    var page: Color { sided(light: colors.light, dark: colors.dark) }
}

/// Hangs from a rod at the top of a page. What scrolls goes under it.
struct Awning: View {
    let stall: Stall

    var body: some View {
        Canvas { c, s in
            let n = 9, w = s.width / Double(n), r = w / 2
            for i in 0..<n {
                let x = Double(i) * w
                var p = Path(CGRect(x: x, y: 0, width: w, height: s.height - r * 0.8))
                p.addEllipse(in: CGRect(x: x, y: s.height - r * 1.6, width: w, height: r * 1.6))
                c.fill(p, with: .color(i % 2 == 0 ? rgb(stall.colors.stripe) : .white))
            }
            c.fill(Path(CGRect(x: 0, y: 0, width: s.width, height: 5)), with: .color(rgb(stall.colors.rod)))
        }
        .frame(height: 36)
        .shadow(color: .black.opacity(0.2), radius: 2, y: 2)
        .background { stall.page.padding(.bottom, 34).ignoresSafeArea(edges: .top) }        // or cards would come out above it
        .accessibilityHidden(true)
    }
}

/// The average on a kitchen scale, with some fruit on it.
struct Scales: View {
    let average: Double
    let fruit: [Int]        // levels

    var body: some View {
        ZStack(alignment: .top) {
            Canvas { c, s in
                let k = s.width / 260, ink = Color.ink, dark = rgb(0x3B1730)
                func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect { CGRect(x: x * k, y: y * k, width: w * k, height: h * k) }
                func at(_ turn: Double, _ r: Double) -> CGPoint { CGPoint(x: (130 + sin(turn) * r) * k, y: (160 - cos(turn) * r) * k) }
                func turn(_ v: Double) -> Double { (-120 + (v - 1) * 60) * .pi / 180 }
                func line(_ from: CGPoint, _ to: CGPoint, _ width: Double, _ color: Color) {
                    c.stroke(Path { $0.move(to: from); $0.addLine(to: to) }, with: .color(color), style: StrokeStyle(lineWidth: width * k, lineCap: .round))
                }
                c.fill(Path { $0.addLines([(10.0, 58.0), (250, 58), (230, 82), (30, 82)].map { CGPoint(x: $0.0 * k, y: $0.1 * k) }) }, with: .color(.line))
                c.fill(Path(box(122, 80, 16, 14)), with: .color(ink))
                c.fill(Path(roundedRect: box(2, 50, 256, 9), cornerRadius: 2 * k), with: .color(ink))
                c.fill(UnevenRoundedRectangle(topLeadingRadius: 40 * k, topTrailingRadius: 40 * k).path(in: box(42, 92, 176, 134)), with: .color(rgb(0x2F8A4A)))
                c.fill(Path(roundedRect: box(34, 224, 192, 8), cornerRadius: 2 * k), with: .color(ink))
                c.fill(Path(ellipseIn: box(74, 104, 112, 112)), with: .color(.white))
                c.stroke(Path(ellipseIn: box(74, 104, 112, 112)), with: .color(dark), lineWidth: 4 * k)
                for i in 0...16 { line(at(turn(1 + Double(i) / 4), 49), at(turn(1 + Double(i) / 4), i % 4 == 0 ? 42 : 46), i % 4 == 0 ? 3 : 1.5, dark) }
                for v in 1...5 { c.draw(Text("\(v)").font(.custom("Futura-CondensedExtraBold", fixedSize: 16 * k)).foregroundStyle(dark), at: at(turn(Double(v)), 31)) }
                line(at(turn(average) + .pi, 11), at(turn(average), 41), 4, rgb(0xE23B47))
                c.fill(Path(ellipseIn: box(123.5, 153.5, 13, 13)), with: .color(dark))
            }
            HStack(spacing: -9) { ForEach(Array(fruit.enumerated()), id: \.offset) { FaceView(average: Double($0.element), size: 54) } }
        }
        .frame(width: 260, height: 232)
        .accessibilityHidden(true)
    }
}
