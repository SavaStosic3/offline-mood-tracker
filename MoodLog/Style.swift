import SwiftUI

/// Light, dark, or whatever the iPhone is set to.
enum Appearance: String, CaseIterable {
    case system, light, dark
    var scheme: ColorScheme? { Look.shared.theme == .moon || self == .dark ? .dark : self == .light ? .light : nil }
}

/// The theme on screen. A view that uses one of its colors or fonts is drawn again when it changes.
@Observable
final class Look {
    static let shared = Look()
    var theme = Theme(rawValue: UserDefaults.standard.string(forKey: "theme") ?? "") ?? .sage {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "theme") }
    }
}

/// The theme's colors, by the names they have in `Palette`.
extension ShapeStyle where Self == Color {
    static var page: Color { themed(\.page) }
    static var card: Color { themed(\.card) }
    static var ink: Color { themed(\.ink) }
    static var sub: Color { themed(\.sub) }
    static var line: Color { themed(\.line) }
    static var accent: Color { themed(\.accent) }
    static var onAccent: Color { themed(\.onAccent) }
    static var track: Color { themed(\.track) }
}

/// Each mood level has one color everywhere.
func color(_ level: Int) -> Color { themed { $0.mood(level).fill } }

private func themed(_ pick: (Palette) -> Int) -> Color {
    let t = Look.shared.theme
    return sided(light: pick(t.palette(dark: false)), dark: pick(t.palette(dark: true)))
}

/// Not on the main actor, because iOS asks for the side from any thread.
nonisolated func sided(light: Int, dark: Int) -> Color {
    Color(uiColor: UIColor { UIColor(rgb($0.userInterfaceStyle == .dark ? dark : light)) })
}

/// The system's text sizes in the theme's font. They stand in for SwiftUI's own of the same names, so `.font(.headline)` follows the theme.
extension Font {
    static var largeTitle: Font { themed(.largeTitle, 34) }
    static var title: Font { themed(.title, 28) }
    static var title2: Font { themed(.title2, 22) }
    static var title3: Font { themed(.title3, 20) }
    static var headline: Font {
        let font = themed(.headline, 17)
        return Look.shared.theme.bonus ? font : font.weight(.semibold)
    }
    static var body: Font { themed(.body, 17) }
    static var subheadline: Font { themed(.subheadline, 15) }
    static var footnote: Font { themed(.footnote, 13) }
    static var caption: Font { themed(.caption, 12) }
    static var caption2: Font { themed(.caption2, 11) }

    /// Bold, unless the theme's titles are fine as they are.
    func strong() -> Font { Look.shared.theme.bonus ? self : bold() }

    private static func themed(_ style: TextStyle, _ size: CGFloat) -> Font {
        let title = size > 17 || style == .headline
        return switch Look.shared.theme {
        case .moon: .custom("Hoefler Text", size: title ? size * 1.2 : size + 1, relativeTo: style)
        case .fruit: .custom(title ? "Futura-CondensedExtraBold" : "Futura-Medium", size: title ? size * 1.2 : size, relativeTo: style)
        case .harbor: .custom("Avenir Next", size: size, relativeTo: style)
        case .rose where title: .system(style, design: .serif)
        case .sage: .system(style, design: .rounded)
        default: .system(style)
        }
    }
}

extension View {
    /// The theme's buttons and font, for everything in here.
    func themed() -> some View { fontDesign(Look.shared.theme == .sage ? .rounded : nil).tint(.accent) }

    /// A screen's title and background.
    func page(_ title: String) -> some View { modifier(PageLook(title: title)) }
}

private struct PageLook: ViewModifier {
    let title: String
    @Environment(\.stall) private var stall

    func body(content: Content) -> some View {
        let fruit = Look.shared.theme == .fruit
        content.scrollContentBackground(.hidden)
            .safeAreaInset(edge: .top, spacing: 0) { if fruit { Awning(stall: stall) } }
            .background(fruit ? stall.page : .page)
            .toolbarBackground(fruit ? .hidden : .automatic, for: .navigationBar)       // the awning has its own
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
}

/// A screen of cards.
struct Page<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) { (self.title, self.content) = (title, content()) }

    var body: some View {
        Form { content }
            .page(title)
            .toolbar { ToolbarItem(placement: .principal) { Text(title).font(.headline).foregroundStyle(.ink).lineLimit(1).accessibilityAddTraits(.isHeader) } }
    }
}

/// Rows on a card, with a title above and a note below if there are any.
struct Card<Content: View>: View {
    let title, note: String
    @ViewBuilder let content: Content

    init(_ title: String = "", note: String = "", @ViewBuilder content: () -> Content) { (self.title, self.note, self.content) = (title, note, content()) }

    var body: some View {
        Section { content.rows() } header: {
            if !title.isEmpty { Text(title).font(.headline).foregroundStyle(.ink).textCase(nil) }
        } footer: {
            if !note.isEmpty { Text(note).font(.footnote).foregroundStyle(.sub) }
        }
    }
}

extension View {
    /// What's on a card. `Card` does this itself.
    func rows() -> some View {
        font(.body).foregroundStyle(.ink).buttonStyle(RowButton()).toggleStyle(SwitchToggleStyle(tint: .track))
            .listRowBackground(Color.card)
    }
}

/// A button in a row, in the theme's color and not the color of the text around it.
private struct RowButton: PrimitiveButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        Button(configuration).foregroundStyle(!enabled ? AnyShapeStyle(.sub.opacity(0.6)) : configuration.role == .destructive ? AnyShapeStyle(.red) : AnyShapeStyle(.tint))
    }
}

extension View {
    /// For the buttons you pick one or more of: moods, activities, icons, themes and days.
    func choice(_ name: String, on: Bool) -> some View {
        buttonStyle(.plain).accessibilityLabel(name).accessibilityAddTraits(on ? .isSelected : [])
    }
}

nonisolated func rgb(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
}

/// "3.8": an average level.
func score(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(1))) }

/// An activity's or important day's symbol. A letter goes without the circle of its SF Symbol: it's drawn in one already.
struct IconGlyph: View {
    let icon: String

    var body: some View {
        if icon.count == 8, icon.hasSuffix(".circle") { Text(icon.prefix(1).uppercased()) } else { Image(systemName: icon) }
    }
}

/// An activity's or important day's symbol in a circle, filled when it's chosen.
struct IconTile: View {
    let icon: String
    var on = false
    var size: CGFloat = 30

    var body: some View {
        Circle().fill(on ? AnyShapeStyle(.tint) : AnyShapeStyle(.line.opacity(0.6)))
            .frame(width: size, height: size)
            // An overlay, so the lines between rows don't line up with a letter.
            .overlay {
                IconGlyph(icon: icon).font(.system(size: size * 0.45, weight: .semibold))
                    .foregroundStyle(on ? AnyShapeStyle(.onAccent) : AnyShapeStyle(.tint))
            }
            .accessibilityHidden(true)
    }
}

/// A thick rounded bar filled to `progress`.
struct Bar<Fill: ShapeStyle>: View {
    let progress: Double
    let color: Fill
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.18))
                Capsule().fill(color).frame(width: g.size.width * min(max(progress, 0), 1))
            }
        }
        .frame(height: height)
        .animation(.snappy, value: progress)
        .accessibilityHidden(true)
    }
}

/// "‹ December 2026 ›": steps through weeks, months or years, up to the one with today in it.
struct Stepping: View {
    let span: Span
    @Binding var day: String
    var future = false
    var oldest = ""             // no going back past this day

    var body: some View {
        let last = !future && span.range(day).contains(Day.string(.now)), first = span.range(day).lowerBound <= oldest
        HStack(spacing: 0) {
            arrow("chevron.left", "Previous \(span.rawValue)") { day = span.step(-1, from: day) }.disabled(first).opacity(first ? 0.3 : 1)
            Text(spanTitle(span, day)).font(.headline).foregroundStyle(.ink).multilineTextAlignment(.center).frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader)
            arrow("chevron.right", "Next \(span.rawValue)") { day = span.step(1, from: day) }.disabled(last).opacity(last ? 0.3 : 1)
        }
    }

    private func arrow(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icon).fontWeight(.semibold).frame(width: 44, height: 32).contentShape(.rect) }
            .buttonStyle(.borderless).foregroundStyle(.tint).accessibilityLabel(label)
    }
}

func spanTitle(_ span: Span, _ day: String) -> String {
    let r = span.range(day), from = Day.date(r.lowerBound), to = Day.date(r.upperBound)
    switch span {
    case .week: return (from..<to).formatted(.interval.month(.abbreviated).day())
    case .month: return from.formatted(.dateTime.month(.wide).year())
    case .year: return from.formatted(.dateTime.year())
    case .all: return "All time"
    }
}

/// "Today, December 22", "Friday, December 18", with the year when it isn't this one.
func dayTitle(_ day: String) -> String {
    let d = Day.date(day), today = Day.string(.now), f = Date.FormatStyle.dateTime.month(.wide).day()
    let name = day == today ? "Today" : day == Day.add(-1, to: today) ? "Yesterday" : d.formatted(.dateTime.weekday(.wide))
    return "\(name), \(d.formatted(day.prefix(4) == today.prefix(4) ? f : f.year()))"
}

func count(_ n: Int, _ one: String, _ many: String) -> String { "\(n.formatted()) \(n == 1 ? one : many)" }
