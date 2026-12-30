import SwiftUI
import WidgetKit

@main
struct MoodWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        WeekWidget()
        MonthWidget()
        PixelsWidget()
    }
}

/// What the app last shared, seen at one moment.
nonisolated struct Moment: TimelineEntry {
    let date: Date
    let glance: Glance
    var today: String { Day.current(date) }
    /// Today's newest entry.
    var logged: Glance.Last? { glance.last.flatMap { $0.day >= today ? $0 : nil } }
    var streak: Int { Summary.streaks(Set(glance.days.keys), today: today).now }
    var question: String { today == Day.string(date) ? "How are you?" : "How was your day?" }

    /// The average of some days, each logged one counting once.
    func average(_ days: [String]) -> Double? {
        let v = days.compactMap { glance.days[$0] }
        return v.isEmpty ? nil : v.reduce(0, +) / Double(v.count)
    }
}

nonisolated struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Moment { Moment(date: .now, glance: .sample()) }

    /// The gallery shows made-up days until there's a week of real ones.
    func getSnapshot(in context: Context, completion: @escaping (Moment) -> Void) {
        let g = Glance.load()
        completion(Moment(date: .now, glance: context.isPreview && g.days.count < 7 ? .sample() : g))
    }

    /// The app asks for a new one when something changes. By itself it only changes at midnight, and at 4, when a new day starts.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Moment>) -> Void) {
        let now = Date.now, g = Glance.load()
        let turns = [0, 4].compactMap { Day.calendar.nextDate(after: now, matching: DateComponents(hour: $0, minute: 0), matchingPolicy: .nextTime) }
        completion(Timeline(entries: ([now] + turns.sorted()).map { Moment(date: $0, glance: g) }, policy: .atEnd))
    }
}

private func widget(_ kind: String, _ name: String, _ about: String, _ sizes: [WidgetFamily], opens page: String,
                    @ViewBuilder _ view: @escaping (Moment) -> some View) -> some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: Provider()) { m in
        Themed(m, content: view)
            .privacySensitive()
            .widgetURL(Glance.link(page))
    }
    .configurationDisplayName(name)
    .description(about)
    .supportedFamilies(sizes)
}

/// In the app's theme. A tinted or clear Home Screen and the Lock Screen have colors of their own.
private struct Themed<Content: View>: View {
    let content: Content
    @Environment(\.widgetRenderingMode) private var mode

    init(_ m: Moment, @ViewBuilder content: (Moment) -> Content) {
        Look.shared.theme = m.glance.theme.flatMap(Theme.init) ?? .sage
        self.content = content(m)
    }

    var body: some View {
        if mode == .fullColor { content.themed().foregroundStyle(.ink).transformEnvironment(\.colorScheme) { if Look.shared.theme == .moon { $0 = .dark } } } else { content.tint(.accent) }
    }
}

private extension Moment {
    func face(_ mood: Mood?, _ size: CGFloat) -> some View {
        FaceView(mood, size: size, style: FaceStyle(rawValue: glance.faces)).widgetAccentable()
    }
}

private extension View {
    func plainBackground() -> some View { containerBackground(Color.card, for: .widget) }
}

/// The streak, in a pill.
private struct Streak: View {
    let days: Int

    var body: some View {
        if days > 1 {
            HStack(spacing: 3) {
                Image(systemName: "flame.fill")
                Text(days.formatted()).monospacedDigit()
            }
            .font(.caption.weight(.bold)).foregroundStyle(.tint)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(.tint.opacity(0.15), in: .capsule)
            .accessibilityElement().accessibilityLabel("\(days) days in a row")
        }
    }
}

// MARK: Mood

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        widget("today", "Mood", "Log a mood with one tap, and see today's.", [.systemSmall, .systemMedium, .accessoryCircular, .accessoryInline], opens: "new") { TodayView(m: $0) }
    }
}

private struct TodayView: View {
    let m: Moment
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        switch family {
        case .accessoryInline:
            Label(m.logged.map { l in l.mood.name + (m.streak > 1 ? " · \(m.streak) days in a row" : " today") } ?? m.question, systemImage: "face.smiling")
                .containerBackground(.clear, for: .widget)
        case .accessoryCircular:
            Group {
                if let l = m.logged {
                    m.face(l.mood, 50).accessibilityElement().accessibilityLabel("Today: \(l.mood.name)")
                } else {
                    ZStack { AccessoryWidgetBackground(); Image(systemName: "plus").font(.title2.weight(.semibold)) }.accessibilityElement().accessibilityLabel("Log your mood")
                }
            }
            .containerBackground(.clear, for: .widget)
        case .systemSmall: small
        default: medium
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top) {
                if let l = m.logged {
                    m.face(l.mood, 62)
                } else {
                    HStack(spacing: -9) { ForEach(m.glance.moods.prefix(3)) { m.face($0, 40) } }
                }
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            if let l = m.logged {
                Text(l.mood.name).font(.title2.bold())
                Text("Today, \(clock(l))").font(.caption.weight(.medium)).foregroundStyle(.sub)
            } else {
                Text(m.question).font(.headline).minimumScaleFactor(0.8)
                Text("Tap to log it").font(.caption.weight(.semibold)).foregroundStyle(.tint)
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) { if m.logged != nil { Streak(days: m.streak) } }      // the three faces need the room
        .accessibilityElement(children: .combine)
        .containerBackground(for: .widget) { glow }
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(m.logged == nil ? m.question : "How are you now?").font(.headline)
                    Text(m.logged.map { "\($0.mood.name) at \(clock($0))" } ?? Day.date(m.today).formatted(.dateTime.weekday(.wide).month(.wide).day()))
                        .font(.caption).foregroundStyle(.sub)
                }
                Spacer()
                Streak(days: m.streak)
            }
            Spacer(minLength: 6)
            HStack(spacing: 0) {
                ForEach(m.glance.moods) { mood in
                    Link(destination: Glance.link("new", mood: mood.id)) {
                        VStack(spacing: 5) {
                            m.face(mood, 46)
                            Text(mood.name).font(.caption2.weight(.semibold)).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .accessibilityLabel("Log \(mood.name)")
                }
            }
        }
        .lineLimit(1)
        .containerBackground(for: .widget) { glow }
    }

    private func clock(_ l: Glance.Last) -> String { Day.date(l.day, time: l.time).formatted(date: .omitted, time: .shortened) }

    /// Today's color, coming in from the corner with the face.
    private var glow: some View {
        Color.card.overlay {
            if let l = m.logged {
                let strong = scheme == .dark ? 0.08 : 0.2      // more would make the names hard to read
                LinearGradient(colors: [color(l.mood.level).opacity(strong), color(l.mood.level).opacity(strong / 5)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
    }
}

// MARK: Last 7 days

struct WeekWidget: Widget {
    var body: some WidgetConfiguration {
        widget("week", "Last 7 days", "How each day went, and the average.", [.systemMedium, .accessoryRectangular], opens: "stats") { WeekView(m: $0) }
    }
}

private struct WeekView: View {
    let m: Moment
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let days = (0..<7).reversed().map { Day.add(-$0, to: m.today) }, average = m.average(days)
        Group {
            if family == .accessoryRectangular {
                HStack(spacing: 0) {
                    ForEach(days, id: \.self) { d in
                        VStack(spacing: 3) {
                            letter(d)
                            if let mood = m.glance.recent[d] { m.face(mood, 20) } else { Circle().fill(.primary.opacity(0.15)).frame(width: 20, height: 20) }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .containerBackground(.clear, for: .widget)
            } else {
                VStack(spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("Last 7 days").font(.headline)
                        Spacer()
                        if let average {
                            if let before = m.average(days.map { Day.add(-7, to: $0) }), score(before) != score(average) {
                                Image(systemName: average > before ? "arrow.up" : "arrow.down").font(.caption.weight(.bold)).foregroundStyle(.sub)
                            }
                            Text(score(average)).font(.headline).monospacedDigit()
                            Text("out of 5").font(.caption).foregroundStyle(.sub)
                        }
                    }
                    HStack(alignment: .bottom, spacing: 0) { ForEach(days, id: \.self) { column($0).frame(maxWidth: .infinity) } }
                }
                .plainBackground()
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Last 7 days: " + (average.map { "\(score($0)) out of 5" } ?? "nothing logged"))
    }

    private func letter(_ d: String) -> some View {
        Text(Day.calendar.veryShortStandaloneWeekdaySymbols[Day.weekday(d) - 1]).font(.system(size: 10, weight: d == m.today ? .heavy : .semibold))
            .foregroundStyle(d == m.today ? AnyShapeStyle(.tint) : AnyShapeStyle(.sub))
    }

    /// The better the day, the higher its face.
    private func column(_ d: String) -> some View {
        VStack(spacing: 4) {
            GeometryReader { g in
                let size = min(g.size.width - 6, 32)
                VStack {
                    Spacer(minLength: 0)
                    if let mood = m.glance.recent[d] {
                        let level = m.glance.days[d] ?? Double(mood.level)
                        m.face(mood, size)
                            .frame(height: size + (g.size.height - size) * (level - 1) / 4, alignment: .top)
                            .background(Capsule().fill(color(mood.level).opacity(0.25)))
                    } else {
                        Circle().fill(.primary.opacity(0.08)).frame(width: size, height: size)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            letter(d)
        }
    }
}

// MARK: Month

struct MonthWidget: Widget {
    var body: some WidgetConfiguration {
        widget("month", "Month", "This month's moods on a calendar.", [.systemSmall, .systemLarge], opens: "calendar") { MonthView(m: $0) }
    }
}

private struct MonthView: View {
    let m: Moment
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        let large = family == .systemLarge, range = Span.month.range(m.today), first = Day.calendar.firstWeekday
        let days = (0...Day.between(range.lowerBound, range.upperBound)).map { Day.add($0, to: range.lowerBound) }
        let blanks = (Day.weekday(range.lowerBound) - first + 7) % 7, rows = (blanks + days.count + 6) / 7
        let average = m.average(days), logged = days.count { m.glance.days[$0] != nil }
        VStack(spacing: large ? 10 : 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Day.date(m.today).formatted(large ? .dateTime.month(.wide).year() : .dateTime.month(.wide))).font(large ? .title3.bold() : .subheadline.bold())
                Spacer(minLength: 0)
                if let average {
                    Text(score(average)).font(large ? .headline : .subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(large ? .ink : .sub)
                    if large { Text("out of 5").font(.caption).foregroundStyle(.sub) }
                }
            }
            .lineLimit(1).minimumScaleFactor(0.8)
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    Text(Day.calendar.veryShortStandaloneWeekdaySymbols[(first - 1 + i) % 7]).font(.system(size: large ? 11 : 8, weight: .semibold)).foregroundStyle(.sub)
                        .frame(maxWidth: .infinity)
                }
            }
            GeometryReader { g in
                let w = g.size.width / 7, h = g.size.height / Double(rows)
                ForEach(Array(days.enumerated()), id: \.element) { i, d in
                    let at = blanks + i
                    cell(d, large, min(w, h - (large ? 13 : 0)) - (large ? 5 : 3)).position(x: (Double(at % 7) + 0.5) * w, y: (Double(at / 7) + 0.5) * h)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("This month: \(count(logged, "day", "days")) logged" + (average.map { ", \(score($0)) out of 5" } ?? ""))
        .plainBackground()
    }

    @ViewBuilder private func cell(_ d: String, _ large: Bool, _ size: CGFloat) -> some View {
        let today = d == m.today
        if large {
            VStack(spacing: 1) {
                if let mood = m.glance.recent[d] { m.face(mood, size) }
                else if d <= m.today { Circle().fill(.primary.opacity(0.08)).frame(width: size, height: size) }
                else { Circle().strokeBorder(.primary.opacity(0.1), lineWidth: 1.5).frame(width: size, height: size) }
                Text("\(Int(d.suffix(2))!)").font(.system(size: 10, weight: today ? .heavy : .medium)).monospacedDigit()
                    .foregroundStyle(today ? AnyShapeStyle(.tint) : AnyShapeStyle(.sub))
            }
        } else {
            Circle().fill(m.glance.days[d].map { pixel($0, mode) } ?? .primary.opacity(d <= m.today ? 0.13 : 0.06)).widgetAccentable().frame(width: size, height: size)
                .overlay { if today { Circle().stroke(.tint, lineWidth: 1.5).padding(-1.75) } }
        }
    }
}

// MARK: Pixels

/// A day's color. Tinted and clear Home Screens only keep how solid it is, so there better days are more solid.
private func pixel(_ average: Double, _ mode: WidgetRenderingMode) -> Color {
    mode == .fullColor ? color(Int(average.rounded())) : .white.opacity(0.2 + 0.16 * average)
}

struct PixelsWidget: Widget {
    var body: some WidgetConfiguration {
        widget("pixels", "Pixels", "Every day as a square in its mood's color.", [.systemMedium, .systemLarge], opens: "stats") { PixelsView(m: $0) }
    }
}

private struct PixelsView: View {
    let m: Moment
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        let year = family == .systemLarge
        // Half a year as weeks side by side, or twelve months side by side.
        let start = year ? Day.add(-11, .month, to: Span.month.range(m.today).lowerBound) : Day.add(-26 * 7, to: Span.week.range(m.today).lowerBound)
        let logged = m.glance.days.keys.count { (start...m.today).contains($0) }
        VStack(spacing: year ? 10 : 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(year ? "Last 12 months" : "Last 6 months").font(year ? .title3.bold() : .headline)
                Spacer()
                Text("\(count(logged, "day", "days")) logged").font(.caption).foregroundStyle(.sub)
            }
            .lineLimit(1)
            Canvas { c, size in
                let columns = year ? 12 : 27, rows = year ? 31 : 7, w = size.width / Double(columns), h = (size.height - 13) / Double(rows), gap = year ? 2.0 : 2.5
                for x in 0..<columns {
                    let first = year ? Day.add(x, .month, to: start) : Day.add(7 * x, to: start)
                    let days = year ? Day.between(first, Day.add(1, .month, to: first)) : 7
                    for y in 0..<days {
                        let day = Day.add(y, to: first)
                        guard day <= m.today else { break }
                        let box = CGRect(x: Double(x) * w + gap / 2, y: Double(y) * h + gap / 2, width: w - gap, height: h - gap)
                        c.fill(Path(roundedRect: box, cornerRadius: min(box.width, box.height) * 0.28, style: .continuous),
                               with: .color(m.glance.days[day].map { pixel($0, mode) } ?? .primary.opacity(0.08)))
                    }
                    // A month's letter under the week it starts in.
                    let last = Day.add(6, to: first)
                    guard year || last.suffix(2) <= "07" else { continue }
                    let name = Day.calendar.veryShortStandaloneMonthSymbols[Int((year ? first : last).dropFirst(5).prefix(2))! - 1]
                    c.draw(Text(name).font(.system(size: 10, weight: .semibold)).foregroundStyle(.sub), at: CGPoint(x: (Double(x) + 0.5) * w, y: size.height - 5))
                }
            }
            .widgetAccentable()
        }
        .accessibilityElement()
        .accessibilityLabel("\(year ? "Last 12 months" : "Last 6 months"): \(count(logged, "day", "days")) logged")
        .plainBackground()
    }
}
