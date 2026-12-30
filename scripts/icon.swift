// Draws the app icon: swift scripts/icon.swift (from the folder that holds MoodLog.xcodeproj).
import SwiftUI
import UniformTypeIdentifiers

let s: CGFloat = 1024

/// The flower of a great mood, as in Faces.swift.
struct Flower: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        func circle(_ x: Double, _ y: Double, _ radius: Double) {
            p.addEllipse(in: CGRect(x: r.minX + (x - radius) * r.width, y: r.minY + (y - radius) * r.width,
                                    width: 2 * radius * r.width, height: 2 * radius * r.width))
        }
        circle(0.5, 0.5, 0.37)
        for i in 0..<8 {
            let a = (Double(i) + 0.5) * .pi / 4
            circle(0.5 + 0.34 * sin(a), 0.5 - 0.34 * cos(a), 0.155)
        }
        return p
    }
}

struct Smile: Shape {
    func path(in r: CGRect) -> Path {
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height) }
        var p = Path()
        p.move(to: at(0.335, 0.6))
        p.addCurve(to: at(0.665, 0.6), control1: at(0.4, 0.72), control2: at(0.6, 0.72))
        return p
    }
}

// The same ring and size of symbol as the icons of the other apps, on a color of its own.
let f = s * 0.42
let mark = ZStack {
    LinearGradient(colors: [Color(red: 0.17, green: 0.79, blue: 0.68), Color(red: 0.04, green: 0.55, blue: 0.49)],
                   startPoint: .top, endPoint: .bottom)
    Circle().stroke(.white.opacity(0.3), lineWidth: s * 0.065).padding(s * 0.16)
    Circle().trim(from: 0, to: 0.72).stroke(.white, style: StrokeStyle(lineWidth: s * 0.065, lineCap: .round))
        .rotationEffect(.degrees(-90)).padding(s * 0.16)
    ZStack {
        Flower().fill(.white)
        Group {                                                     // the face is cut out of it
            ForEach([-1.0, 1], id: \.self) { side in
                Capsule().fill(.black).frame(width: f * 0.105, height: f * 0.14).offset(x: side * f * 0.14, y: -f * 0.075)
            }
            Smile().stroke(.black, style: StrokeStyle(lineWidth: f * 0.075, lineCap: .round))
        }
        .blendMode(.destinationOut)
    }
    .compositingGroup().frame(width: f, height: f)
}.frame(width: s, height: s)

MainActor.assumeIsolated {
    let image = ImageRenderer(content: mark).cgImage!
    // App icons have no transparency: redraw without the alpha channel.
    let ctx = CGContext(data: nil, width: Int(s), height: Int(s), bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: s, height: s))
    let url = URL(fileURLWithPath: "MoodLog/Assets.xcassets/AppIcon.appiconset/icon.png")
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(dest))
}
