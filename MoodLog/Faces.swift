import SwiftUI
import WidgetKit

/// The ways to draw the moods, picked in Settings.
enum FaceStyle: String {
    case shapes, soft, lines, characters
    case fruit          // only in Fruit Stand

    static let choices: [FaceStyle] = [.shapes, .soft, .lines, .characters]
}

/// A mood's face on its level's color. Drawn here, so it's the app's own. The name beside it carries the meaning.
struct FaceView: View {
    let face: Face
    let level: Int
    var size: CGFloat
    var style: FaceStyle?           // these two only for showing one that isn't chosen
    var theme: Theme?
    @AppStorage("faces") private var chosen = FaceStyle.shapes
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var mode

    init(_ face: Face, level: Int, size: CGFloat = 40, style: FaceStyle? = nil, theme: Theme? = nil) {
        self.face = face
        self.level = level
        self.size = size
        self.style = style
        self.theme = theme
    }

    init(_ mood: Mood?, size: CGFloat = 40, style: FaceStyle? = nil) {
        self.init(mood?.face ?? .flat, level: mood?.level ?? 3, size: size, style: style)
    }

    /// The plain face of an average.
    init(average: Double, size: CGFloat = 40) {
        self.init(.near(average), size: size)
    }

    private var chosenStyle: FaceStyle { style ?? chosen }

    var body: some View {
        // On the Lock Screen, and on a tinted or clear Home Screen, a widget has no colors: see-through, with white lines.
        let plain = mode != .fullColor, theme = theme ?? Look.shared.theme, palette = theme.palette(dark: scheme == .dark)
        let style = theme == .fruit ? .fruit : plain && chosenStyle != .shapes ? .lines : chosenStyle
        Group {
            if theme == .moon { MoonView(level: level, size: size, plain: plain) } else {
                Canvas { c, s in
                    Drawing(pen: Pen(c: c, k: s.width / 100), style: style, face: face, level: level, palette: palette, plain: plain).draw()
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Draws in a box of 100 by 100, whatever the real size.
private struct Pen {
    let c: GraphicsContext
    let k: Double

    func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * k, y: y * k) }

    func box(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> CGRect {
        CGRect(x: (x - rx) * k, y: (y - ry) * k, width: 2 * rx * k, height: 2 * ry * k)
    }

    func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ color: Color) {
        c.fill(Path(ellipseIn: box(x, y, rx, ry)), with: .color(color))
    }

    func stroke(_ p: Path, _ width: Double, _ color: Color) {
        c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width * k, lineCap: .round, lineJoin: .round))
    }

    /// A line whose middle hangs `bend` below its ends.
    func arc(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ bend: Double, _ width: Double, _ color: Color) {
        var p = Path()
        p.move(to: at(x1, y1))
        p.addCurve(to: at(x2, y2), control1: at(x1 + (x2 - x1) * 0.18, y1 + (y2 - y1) * 0.18 + bend * 4 / 3),
                   control2: at(x2 - (x2 - x1) * 0.18, y2 - (y2 - y1) * 0.18 + bend * 4 / 3))
        stroke(p, width, color)
    }

    /// An open mouth hanging from `y`, or standing on it when `h` is negative.
    func mouth(_ y: Double, _ w: Double, _ h: Double, _ ink: Color, tongue: Bool) {
        var p = Path()
        p.move(to: at(50 - w, y))
        p.addQuadCurve(to: at(50 + w, y), control: at(50, y + h * 0.12))
        p.addCurve(to: at(50, y + h), control1: at(50 + w, y + h * 0.62), control2: at(50 + w * 0.55, y + h))
        p.addCurve(to: at(50 - w, y), control1: at(50 - w * 0.55, y + h), control2: at(50 - w, y + h * 0.62))
        p.closeSubpath()
        c.fill(p, with: .color(ink))
        stroke(p, 3, ink)
        guard tongue else { return }
        var inside = c
        inside.clip(to: p)
        Pen(c: inside, k: k).oval(50, y + max(h, 0) + 1.5, w * 0.7, w * 0.52, rgb(0xFF8C8C))
    }

    func tear(_ x: Double, _ y: Double, _ r: Double) {
        var p = Path()
        p.move(to: at(x, y - r * 1.9))
        p.addCurve(to: at(x, y + r), control1: at(x + r * 0.7, y - r * 0.7), control2: at(x + r * 1.6, y + r))
        p.addCurve(to: at(x, y - r * 1.9), control1: at(x - r * 1.6, y + r), control2: at(x - r * 0.7, y - r * 0.7))
        c.fill(p, with: .color(rgb(0xCDEBFF)))
    }
}

private struct Drawing {
    let pen: Pen
    let style: FaceStyle
    let face: Face
    let level: Int
    let palette: Palette
    let plain: Bool

    private enum Eyes { case open, happy, squeezed, closed, wink, wide, sad }
    private enum Mouth { case grin, smile, small, flat, yawn, gasp, wavy, frown, wail }
    private enum Brows { case none, worried, angry }

    /// What each face is made of. A style may have its own idea.
    private var parts: (eyes: Eyes, mouth: Mouth, brows: Brows) {
        switch face {
        case .beam: (style == .soft || style == .lines || style == .fruit ? .happy : .open, .grin, .none)
        case .laugh: (.squeezed, .grin, .none)
        case .smile: (.open, .smile, .none)
        case .wink: (.wink, .smile, .none)
        case .calm: (.closed, .small, .none)
        case .soft: (.open, .small, .none)
        case .flat: (.open, .flat, .none)
        case .sleepy: (.closed, .yawn, .none)
        case .surprised: (.wide, .gasp, .none)
        case .worried: (.open, .wavy, .worried)
        case .frown: (.open, .frown, style == .soft ? .worried : .none)
        case .cry where style == .fruit: (.squeezed, .wavy, .none)        // sour
        case .cry: (style == .soft ? .closed : .sad, style == .soft ? .wail : .frown, .none)
        case .angry: (.open, .frown, .angry)
        }
    }

    /// Where a style puts things, and how big.
    private struct Plan {
        var apart: Double, eyes: Double                             // the eyes: from the middle, and from the top
        var lid: Double, lidWidth: Double                           // half a closed eye, and its line
        var mouth: Double, wide: Double, bend: Double, line: Double // a straight mouth's height; half a smile, its depth and line
        var grin: (up: Double, wide: Double, deep: Double)
        var brow: Double                                            // above the eyes
    }

    private var plan: Plan {
        switch style {
        case .soft: Plan(apart: 21, eyes: 48, lid: 8, lidWidth: 6, mouth: 61, wide: 9, bend: 6.5, line: 5.4, grin: (6, 12, 19), brow: 16)
        case .shapes:
            // The slump and the cloud have their room lower down.
            Plan(apart: 13, eyes: down + 43, lid: 6, lidWidth: 5.6, mouth: down + 64, wide: 15, bend: 8, line: 6, grin: (8, 16, 18), brow: 14)
        case .lines: Plan(apart: 16, eyes: 40.5, lid: 7, lidWidth: 7.5, mouth: 66, wide: 21, bend: 12, line: 7.5, grin: (8, 21, 22), brow: 16)
        case .characters: Plan(apart: 17, eyes: 41, lid: 10, lidWidth: 5.6, mouth: 71, wide: 15, bend: 8, line: 5.6, grin: (7, 19, 21), brow: 0)
        case .fruit:
            Plan(apart: level == 3 ? 9.5 : 11.5, eyes: [5: 55, 4: 51, 3: 62, 2: 56][level] ?? 52, lid: 4.6, lidWidth: 3.8,
                 mouth: [5: 70, 4: 64, 3: 72, 2: 69][level] ?? 67, wide: 9.5, bend: 5.5, line: 3.8, grin: (7, 11, 11), brow: 10)
        }
    }

    private var down: Double { level == 2 ? 9 : level == 1 ? 8 : 0 }

    private var fill: Color { rgb(palette.mood(level).fill) }

    /// The line faces are drawn in the level's own color.
    private var ink: Color {
        if plain { return .white }
        let (fill, ink) = palette.mood(level)
        switch style {
        case .lines: return rgb(palette.stroke(level))
        case .characters where Palette.contrast(ink, 0xFFFFFF) < 4: return rgb(Palette.mix(fill, 0, 0.75))       // the eyes are white already
        default: return rgb(ink)
        }
    }

    func draw() {
        let (eyes, mouth, brows) = parts, p = plan
        if style == .fruit { Fruit(c: pen.c, k: pen.k, level: level, fill: fill, plain: plain).draw() } else {
            pen.c.fill(body, with: .color(plain ? .white.opacity(0.25) : fill.opacity(style == .lines ? 0.28 : 1)))
        }
        if style == .soft, [.beam, .laugh, .smile, .wink, .calm, .soft].contains(face) {
            let blush = rgb(0xFF8FA0).opacity(0.7)
            for x in [19.0, 81] { pen.oval(x, 62, 7.5, 4.8, blush) }
        }
        for side in [-1.0, 1] {                                     // left, then right: 1 points away from the nose there
            let x = 50 + side * p.apart
            if style == .characters { eyeball(x, side, eyes) } else { eye(x, side, eyes, p) }
            if brows != .none, style != .characters {
                let y = p.eyes - p.brow, tilt = brows == .worried ? 2.5 : -3.5
                pen.arc(x - side * p.lid * 0.9, y - tilt, x + side * p.lid * 0.9, y + tilt, brows == .worried ? -1 : 0, p.lidWidth * 0.85, ink)
            }
        }
        draw(mouth, p)
        if face == .cry {
            if style == .soft { pen.tear(26, 68, 5.6); pen.tear(74, 68, 5.6) }
            if style == .characters { pen.tear(19, 70, 6) }
        }
    }

    private var body: Path {
        let k = pen.k
        guard style == .shapes else { return Path(ellipseIn: pen.box(50, 50, 50, 50)) }
        var p = Path()
        switch level {
        case 5:                                                     // a flower
            p.addEllipse(in: pen.box(50, 50, 37, 37))
            for i in 0..<8 {
                let a = (Double(i) + 0.5) * .pi / 4
                p.addEllipse(in: pen.box(50 + 34 * sin(a), 50 - 34 * cos(a), 15.5, 15.5))
            }
        case 4: p.addEllipse(in: pen.box(50, 50, 48, 48))
        case 2:                                                     // a slump
            p.move(to: pen.at(50, 9))
            p.addCurve(to: pen.at(98, 74), control1: pen.at(80, 9), control2: pen.at(97, 42))
            p.addCurve(to: pen.at(76, 93), control1: pen.at(99, 87), control2: pen.at(90, 93))
            p.addLine(to: pen.at(24, 93))
            p.addCurve(to: pen.at(2, 74), control1: pen.at(10, 93), control2: pen.at(1, 87))
            p.addCurve(to: pen.at(50, 9), control1: pen.at(3, 42), control2: pen.at(20, 9))
        case 1:                                                     // a rain cloud
            for (x, y, r) in [(23.0, 65.0, 22.0), (42, 41, 27), (70, 47, 23), (80, 66, 19)] { p.addEllipse(in: pen.box(x, y, r, r)) }
            p.addRoundedRect(in: pen.box(50, 67, 49, 20), cornerSize: CGSize(width: 20 * k, height: 20 * k))
        default: p.addRoundedRect(in: pen.box(50, 50, 45, 45), cornerSize: CGSize(width: 30 * k, height: 30 * k), style: .continuous)
        }
        return p
    }

    private func eye(_ x: Double, _ side: Double, _ eyes: Eyes, _ p: Plan) {
        let y = p.eyes
        func line(_ bend: Double, tilt: Double = 0) {
            pen.arc(x - side * p.lid, y - tilt, x + side * p.lid, y + tilt, bend, p.lidWidth, ink)
        }
        switch eyes {
        case .happy: line(-p.lid)
        case .closed: line(p.lid * 0.7)
        case .wink where side > 0: line(-p.lid * 0.5)
        case .squeezed:                                             // > <
            var v = Path()
            v.move(to: pen.at(x + side * p.lid * 0.8, y - p.lid * 0.8))
            v.addLine(to: pen.at(x - side * p.lid * 0.8, y))
            v.addLine(to: pen.at(x + side * p.lid * 0.8, y + p.lid * 0.8))
            pen.stroke(v, p.lidWidth, ink)
        case .sad: if style == .lines { line(0, tilt: 3.5) } else { line(3.5, tilt: 2) }
        default:
            let big = eyes == .wide ? 1.25 : 1
            switch style {
            case .lines: pen.arc(x, y - 3.5 * big, x, y + 3.5 * big, 0, 8.5 * big, ink)
            case .soft:
                pen.oval(x, y, 6.6 * big, 8.6 * big, ink)
                pen.oval(x + 2, y - 3.4 * big, 2.3 * big, 2.6 * big, .white)
            case .fruit: pen.oval(x, y, 2.7 * big, 3.5 * big, ink)
            default: pen.oval(x, y, 5 * big, 6.6 * big, ink)
            }
        }
    }

    /// The characters' eyes are white, with a pupil and a lid.
    private func eyeball(_ x: Double, _ side: Double, _ eyes: Eyes) {
        let y = plan.eyes, r = eyes == .wide ? 18 : 16.5
        if eyes == .squeezed || eyes == .closed || (eyes == .wink && side > 0) {
            if eyes != .squeezed { pen.oval(x, y, r, r, ink.opacity(0.14)) }
            return eye(x, side, eyes, plan)
        }
        pen.oval(x, y, r, r, .white)
        let pupil = face == .beam ? 9.5 : face == .surprised || face == .worried ? 6.5 : 8.0
        let look = ([.frown: 5.5, .cry: 6, .angry: 3.5, .flat: 2, .soft: 1.5, .beam: -1] as [Face: Double])[face] ?? 0
        pen.oval(x, y + look, pupil, pupil, ink)
        pen.oval(x + pupil * 0.35, y + look - pupil * 0.38, pupil * 0.35, pupil * 0.35, .white)
        // The lid: how far it comes down by the nose, and at the outside.
        guard let (near, far) = [.flat: (11.0, 11.0), .worried: (3, 12), .frown: (6, 17), .cry: (7, 22), .angry: (19, 5)][face] else { return }
        var c = pen.c
        c.clip(to: Path(ellipseIn: pen.box(x, y, r + 0.6, r + 0.6)))
        var lid = Path()
        lid.addLines([pen.at(x - side * 20, y - r + near), pen.at(x + side * 20, y - r + far), pen.at(x + side * 20, y - 20), pen.at(x - side * 20, y - 20)])
        c.fill(lid, with: .color(fill))
        var edge = Path()
        edge.addLines([pen.at(x - side * 20, y - r + near), pen.at(x + side * 20, y - r + far)])
        c.stroke(edge, with: .color(ink), lineWidth: 4 * pen.k)
    }

    private func draw(_ mouth: Mouth, _ p: Plan) {
        func curve(_ half: Double, _ y: Double, _ bend: Double) { pen.arc(50 - half, y, 50 + half, y, bend, p.line, ink) }
        switch mouth {
        case .grin: pen.mouth(p.mouth - p.grin.up, p.grin.wide, p.grin.deep, ink, tongue: style != .lines && !plain)
        case .smile: curve(p.wide, p.mouth - p.bend / 2, p.bend)
        case .small: curve(p.wide * 0.65, p.mouth - p.bend * 0.3, p.bend * 0.5)
        case .flat: curve(p.wide * 0.8, p.mouth, 0)
        case .frown: curve(p.wide * 0.87, p.mouth + p.bend * 0.6, -p.bend * 0.8)
        case .wail: pen.mouth(p.mouth + 15, 11, -15, ink, tongue: true)
        case .yawn: pen.oval(50, p.mouth + 1, p.wide * 0.25 + 2.5, p.wide * 0.3 + 3.5, ink)
        case .gasp: pen.oval(50, p.mouth + 2, p.wide * 0.35 + 3, p.wide * 0.4 + 4.5, ink)
        case .wavy:
            let half = max(p.wide * 0.9, 12), y = p.mouth + 2
            var w = Path()
            w.move(to: pen.at(50 - half, y))
            for i in 0..<3 {
                let x = 50 - half + Double(i) * half * 2 / 3
                w.addQuadCurve(to: pen.at(x + half * 2 / 3, y), control: pen.at(x + half / 3, y + (i == 1 ? 1 : -1) * (p.bend * 0.5 + 3)))
            }
            pen.stroke(w, p.line, ink)
        }
    }
}
