import Foundation

/// The looks to pick from in Settings, the first one to start with. Each has a light and a dark side. No UI in here.
nonisolated enum Theme: String, CaseIterable, Sendable {
    case sage, plain, harbor, rose, dusk
    case moon, fruit                // the bonus ones, which draw the moods their own way

    var name: String { self == .fruit ? "Fruit Stand" : rawValue.capitalized }
    var bonus: Bool { self == .moon || self == .fruit }
    /// Without cards: what's on them is on the page itself, with lines between.
    var flat: Bool { self == .plain || self == .moon }

    func palette(dark: Bool) -> Palette { dark ? Self.dark[self]! : Self.light[self]! }

    // The moods go from Great to Awful, each as its color and the color of the face on it.
    private static let light: [Theme: Palette] = [
        .sage: Palette(page: 0xE9F0E6, card: 0xFFFFFF, ink: 0x22332A, sub: 0x5B6C61, line: 0xDBE5D8, accent: 0x3D6B4F, onAccent: 0xFFFFFF,
                       moods: [(0x467B59, 0xFFFFFF), (0xA3C6A0, 0x1F3A29), (0xEAD9A0, 0x4B3D12), (0xE2B088, 0x4D290F), (0xC98370, 0x3F130A)]),
        .plain: Palette(page: 0xFFFFFF, card: 0xFFFFFF, ink: 0x111111, sub: 0x6D6D6D, line: 0xDEDEDE, accent: 0x111111, onAccent: 0xFFFFFF, moods: bright),
        .harbor: Palette(page: 0xEAF1F6, card: 0xFFFFFF, ink: 0x17324D, sub: 0x546B80, line: 0xD6E1EA, accent: 0x1F5A8C, onAccent: 0xFFFFFF,
                         moods: [(0x1F5A8C, 0xFFFFFF), (0x5B97C6, 0x0B2540), (0x98C1DE, 0x17324D), (0xBFD5E5, 0x17324D), (0xCED5DB, 0x44525F)]),
        .rose: Palette(page: 0xF8ECEA, card: 0xFFFDFC, ink: 0x3B2029, sub: 0x7C616C, line: 0xEEDCDA, accent: 0x96405A, onAccent: 0xFFFFFF,
                       moods: [(0xA94A66, 0xFFFFFF), (0xE29AA8, 0x4A1526), (0xF3D0C4, 0x5A2F22), (0xCDB8C1, 0x40303A), (0xA08D99, 0x2A1C25)]),
        .dusk: Palette(page: 0xE6EAF0, card: 0xFFFFFF, ink: 0x1D2531, sub: 0x5C6879, line: 0xD3DAE3, accent: 0xA8481C, onAccent: 0xFFFFFF, moods: soft),
        .moon: night,
        .fruit: Palette(page: 0xFBD3CE, card: 0xFFFFFF, ink: 0x3B1730, sub: 0x6B4A61, line: 0xE9DDE5, accent: 0x22652F, onAccent: 0xFFFFFF, moods: stand),
    ]
    private static let dark: [Theme: Palette] = [
        .sage: Palette(page: 0x141B16, card: 0x1F2922, ink: 0xE9F0E6, sub: 0x9DAFA2, line: 0x35433A, accent: 0x93C5A0, onAccent: 0x12261A,
                       moods: [(0x6FAE87, 0x10291B), (0xA9CBA6, 0x1F3A29), (0xEAD9A0, 0x4B3D12), (0xE2B088, 0x4D290F), (0xCF8B78, 0x3F130A)]),
        .plain: Palette(page: 0x000000, card: 0x000000, ink: 0xF5F5F5, sub: 0xA0A0A0, line: 0x333333, accent: 0xF5F5F5, onAccent: 0x111111, moods: bright),
        // On dark, the brighter the blue the better the day, or the bad ones would shine the most.
        .harbor: Palette(page: 0x0F1A26, card: 0x18283A, ink: 0xE6EEF5, sub: 0x93A8BB, line: 0x2D4157, accent: 0x7DB5E3, onAccent: 0x0B2236,
                         moods: [(0x9CD0F7, 0x0B2540), (0x5B97C6, 0x0B2540), (0x3C6E98, 0xFFFFFF), (0x355570, 0xDBE8F2), (0x465460, 0xD5DEE6)]),
        .rose: Palette(page: 0x1F1519, card: 0x2E2026, ink: 0xF6E9EA, sub: 0xB99FA8, line: 0x4A363F, accent: 0xE39AAD, onAccent: 0x3B1020,
                       moods: [(0xD66A88, 0x33101C), (0xF0B3BF, 0x4A1526), (0xF3D0C4, 0x5A2F22), (0xB39CA8, 0x2F2028), (0x7F6A76, 0xFFFFFF)]),
        .dusk: Palette(page: 0x1B222D, card: 0x28313F, ink: 0xEEF1F5, sub: 0xA3AFBF, line: 0x3E495A, accent: 0xF3C78B, onAccent: 0x2B1F0F, moods: soft),
        .moon: night,
        .fruit: Palette(page: 0x2B1318, card: 0x38243A, ink: 0xFFF3EA, sub: 0xD9C6D6, line: 0x4B3566, accent: 0xFBD62B, onAccent: 0x3B1730, moods: stand),
    ]
    private static let bright = [(0x4FAE8B, 0x0D2F24), (0xA5D6B7, 0x173A2A), (0xF2DA8A, 0x4A3A08), (0xF0AE7D, 0x4F2408), (0xE2857B, 0x4A100B)]
    private static let soft = [(0x86CDB0, 0x12352A), (0xBCDCA6, 0x25401A), (0xF2DC9A, 0x4A3A08), (0xEEB18A, 0x4F2408), (0xE28E8C, 0x4A100B)]
    private static let stand = [(0xF27A1A, 0x3B1730), (0xEF5C62, 0x3B1730), (0xC3CC3F, 0x3B1730), (0x7A4DB0, 0xFFF0E4), (0xFBD62B, 0x3B1730)]
    /// Moon is dark on both sides.
    private static let night = Palette(page: 0x1B2440, card: 0x1B2440, ink: 0xF3ECDA, sub: 0xBDB9B2, line: 0x465070, accent: 0xF3ECDA, onAccent: 0x1B2440,
                                       moods: [(0xF3ECDA, 0x1B2440), (0xC6C2BB, 0x1B2440), (0x9A9DA8, 0x1B2440), (0x6A7392, 0xFFFFFF), (0x465172, 0xFFFFFF)])
}

/// Fruit Stand's pages each have their own color, under an awning: its stripes, and the rod they hang from.
nonisolated enum Stall: CaseIterable, Sendable {
    case entries, pick, stats, calendar, settings

    var colors: (light: Int, dark: Int, stripe: Int, rod: Int) {
        switch self {
        case .entries: (0xFBD3CE, 0x2B1318, 0xE8443F, 0xA82430)
        case .pick: (0xFFDF85, 0x2B1C0A, 0xF27A1A, 0x9A3F04)
        case .stats: (0xDBE8B4, 0x14230F, 0x3F9A50, 0x23632F)
        case .calendar: (0xCBE1F3, 0x101E30, 0x2F74B8, 0x1B4A80)
        case .settings: (0xE2D5F1, 0x1E1431, 0x6A3F9C, 0x432069)
        }
    }
}

/// One side of a theme, as hex colors.
nonisolated struct Palette: Sendable {
    let page, card: Int             // behind everything, and the cards on it
    let ink, sub, line: Int         // text, quieter text, and what's barely there: empty days, tracks, lines
    let accent, onAccent: Int       // buttons, links and ticks, and a symbol on them
    let moods: [(fill: Int, ink: Int)]

    func mood(_ level: Int) -> (fill: Int, ink: Int) { moods[5 - min(max(level, 1), 5)] }

    /// A switch that's on. Its knob is white, so a bright accent is toned down.
    var track: Int { Self.contrast(accent, 0xFFFFFF) < 3 ? Self.mix(accent, page, 0.35) : accent }

    /// A mood's color for thin lines: pulled toward the text's until it stands out on a card.
    func stroke(_ level: Int) -> Int {
        let fill = mood(level).fill, steps = stride(from: 0, through: 1, by: 0.1).map { Self.mix(fill, ink, $0) }
        return steps.first { Self.contrast($0, card) >= 3 } ?? ink
    }

    /// How well one color stands out on another, from 1 to 21. Text needs 4.5.
    static func contrast(_ a: Int, _ b: Int) -> Double {
        let (x, y) = (brightness(a), brightness(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    static func brightness(_ hex: Int) -> Double {
        zip([16, 8, 0], [0.2126, 0.7152, 0.0722]).reduce(0) { sum, c in
            let v = Double(hex >> c.0 & 255) / 255
            return sum + c.1 * (v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4))
        }
    }

    /// `a` with some of `b` in it.
    static func mix(_ a: Int, _ b: Int, _ part: Double) -> Int {
        [16, 8, 0].reduce(0) { $0 | Int((Double(a >> $1 & 255) * (1 - part) + Double(b >> $1 & 255) * part).rounded()) << $1 }
    }
}
