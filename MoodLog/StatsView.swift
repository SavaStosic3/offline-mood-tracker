import SwiftUI
import Charts

/// How you've been over a week, a month, a year or all time, one card for each question.
struct StatsView: View {
    let store: Store
    @State private var span = Span.month
    @State private var day = Day.string(.now)       // any day in the range on show
    @State private var allActivities = false

    var body: some View {
        let today = Day.string(.now)
        let range = span.range(span == .all ? today : day, first: store.data.entries.last?.day)
        let s = Summary(store.entries(in: range), moods: store.data.moods)
        NavigationStack {
            Page("Stats") {
                let passed = Day.between(range.lowerBound, min(range.upperBound, today)) + 1
                Card(note: "\(s.days.count.formatted()) of \(count(passed, "day", "days")) logged. A day with several entries counts as their average.") {
                    Picker("Range", selection: $span) {
                        ForEach(Span.allCases, id: \.self) { Text($0.rawValue.capitalized) }
                    }
                    .pickerStyle(.segmented)
                    if span != .all { Stepping(span: span, day: $day) }
                }
                glance(s)
                if let average = s.average {
                    averageCard(s, average)
                    MoodChart(summary: s, range: range)
                    MoodCounts(summary: s, store: store)
                    Card("Average mood by weekday") { FaceColumns(weekdays: s) }
                    Card("Average mood by time of day") {
                        FaceColumns(items: DayPart.allCases.map { ($0.rawValue.capitalized, s.byPart[$0]) })
                    }
                    activities(s)
                    effects(s)
                    PairsCard(summary: s, store: store)
                    if let stability = s.stability {
                        Card("Mood stability", note: "How little your mood changes from one logged day to the next. 100 means it never changed.") {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(alignment: .firstTextBaseline, spacing: 4) {
                                    Text("\(stability)").font(.title2.strong()).monospacedDigit()
                                    Text("out of 100").font(.subheadline).foregroundStyle(.sub)
                                }
                                Bar(progress: Double(stability) / 100, color: .tint)
                            }
                            .padding(.vertical, 4).accessibilityElement(children: .combine)
                        }
                    }
                } else {
                    Card { Text(span == .all ? "Your stats show up here once you've made an entry." : "Nothing logged in this \(span.rawValue).").foregroundStyle(.sub) }
                }
                let year = String((span == .all ? today : day).prefix(4))
                YearInPixels(year: year, days: Summary(store.entries(in: Span.year.range(year + "-01-01")), moods: store.data.moods).days)
            }
        }
    }

    private func glance(_ s: Summary) -> some View {
        let streak = Summary.streaks(store.loggedDays, today: Day.current())
        return Card("At a glance", note: span != .all ? "Streaks count every entry you've made, not only this \(span.rawValue)." : "") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 2), alignment: .leading, spacing: 16) {
                Tile(icon: "flame.fill", value: streak.now, label: streak.now == 1 ? "day in a row" : "days in a row")
                Tile(icon: "trophy.fill", value: streak.longest, label: "longest streak")
                Tile(icon: "square.and.pencil", value: s.entries.count, label: s.entries.count == 1 ? "entry" : "entries")
                Tile(icon: "calendar", value: s.days.count, label: s.days.count == 1 ? "day logged" : "days logged")
            }
            .padding(.vertical, 6)
        }
    }

    private func averageCard(_ s: Summary, _ average: Double) -> some View {
        let before = span == .all ? nil : span.step(-1, from: day)
        let last = before.flatMap { Summary(store.entries(in: span.range($0)), moods: store.data.moods).average }
        return Card("Average mood") {
            let fruit = Look.shared.theme == .fruit
            if fruit { Scales(average: average, fruit: s.entries.prefix(4).compactMap { store.mood($0.mood)?.level }).frame(maxWidth: .infinity).padding(.top, 6).listRowSeparator(.hidden) }
            HStack(spacing: 16) {
                if !fruit { FaceView(average: average, size: 60) }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(score(average)).font(.title.strong()).monospacedDigit()
                        Text("out of 5").font(.subheadline).foregroundStyle(.sub)
                    }
                    if let last, let before {
                        let change = ((average - last) * 10).rounded() / 10
                        HStack(alignment: .firstTextBaseline, spacing: 4) {     // a Label's icon stands too far off in a list
                            Image(systemName: change == 0 ? "equal" : change > 0 ? "arrow.up" : "arrow.down").accessibilityHidden(true)
                            Text(change == 0 ? "The same as \(spanTitle(span, before))"
                                 : "\(score(abs(change))) \(change > 0 ? "higher" : "lower") than \(spanTitle(span, before))")
                        }
                        .font(.caption).foregroundStyle(.sub)
                    }
                }
            }
            .padding(.vertical, 4).accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private func activities(_ s: Summary) -> some View {
        let all = s.activityCounts, top = all.first?.count ?? 1
        if !all.isEmpty {
            Card("Activity count", note: "Tap an activity for its own stats.") {
                ForEach(allActivities ? all : Array(all.prefix(6)), id: \.id) { a in
                    if let act = store.activity(a.id) {
                        NavigationLink { ActivityStatsView(store: store, activity: act) } label: {
                            HStack(spacing: 12) {
                                IconTile(icon: act.icon)
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text(act.name).font(.subheadline)
                                        Spacer()
                                        Text(a.count.formatted()).font(.subheadline).monospacedDigit().foregroundStyle(.sub)
                                    }
                                    Bar(progress: Double(a.count) / Double(top), color: .tint, height: 6)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                if all.count > 6 {
                    Button(allActivities ? "Show fewer" : "Show all \(all.count.formatted())") { withAnimation { allActivities.toggle() } }
                }
            }
        }
    }

    @ViewBuilder private func effects(_ s: Summary) -> some View {
        let all = s.effects().filter { abs($0.change) >= 0.05 }
        let up = all.filter { $0.change > 0 }.prefix(5), down = all.filter { $0.change < 0 }.suffix(5).reversed()
        if !all.isEmpty {
            Card("What goes with better and worse moods", note: "How much higher or lower your mood is in entries with an activity than without it. It needs 3 of each. It shows what goes together, not what causes it.") {
                ForEach(Array(up) + Array(down), id: \.id) { e in
                    if let act = store.activity(e.id) {
                        HStack(spacing: 12) {
                            IconTile(icon: act.icon)
                            Text(act.name).font(.subheadline)
                            Spacer()
                            Text(e.change.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always()))).font(.subheadline.weight(.semibold)).monospacedDigit()
                            Image(systemName: e.change > 0 ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                                .foregroundStyle(color(e.change > 0 ? 5 : 2)).accessibilityHidden(true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

private struct Tile: View {
    let icon: String
    let value: Int
    let label: String

    var body: some View {
        HStack(spacing: 10) {
            IconTile(icon: icon, size: 38)
            VStack(alignment: .leading, spacing: 0) {
                Text(value.formatted()).font(.title2.strong()).monospacedDigit()
                Text(label).font(.caption).foregroundStyle(.sub).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The average mood a day, or a month once the range is longer than about three months. Touch and drag to read a point.
struct MoodChart: View {
    let summary: Summary
    let range: ClosedRange<String>
    @State private var picked: Date?

    var body: some View {
        let monthly = Day.between(range.lowerBound, range.upperBound) > 92
        let points = (monthly ? summary.byMonth.map { (date: Day.date($0.key + "-15"), value: $0.value) }
                      : summary.days.map { (date: Day.date($0.key), value: $0.value) }).sorted { $0.date < $1.date }
        let near = picked.flatMap { p in points.min { abs($0.date.timeIntervalSince(p)) < abs($1.date.timeIntervalSince(p)) } }
        Card("Mood chart", note: "A point for each \(monthly ? "month" : "logged day"). Hold and slide on the chart to read one.") {
            Chart {
                ForEach(points, id: \.date) { p in
                    LineMark(x: .value("Day", p.date), y: .value("Mood", p.value)).interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    if Look.shared.theme.bonus, points.count <= 31 {
                        PointMark(x: .value("Day", p.date), y: .value("Mood", p.value)).symbol { FaceView(average: p.value, size: 16) }
                    } else {
                        PointMark(x: .value("Day", p.date), y: .value("Mood", p.value)).symbolSize(36)
                    }
                }
                .foregroundStyle(.tint)
                if let near {
                    RuleMark(x: .value("Day", near.date)).foregroundStyle(Color.sub.opacity(0.5)).lineStyle(StrokeStyle(lineWidth: 1))
                        .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                            Text("\(near.date.formatted(monthly ? .dateTime.month(.wide).year() : .dateTime.month(.abbreviated).day())) · \(score(near.value))")
                                .font(.caption.weight(.semibold)).monospacedDigit()
                                .padding(.horizontal, 8).padding(.vertical, 4).foregroundStyle(Color.ink).background(Color.line, in: .capsule)
                        }
                }
            }
            .chartXScale(domain: Day.date(range.lowerBound, time: "00:00")...Day.date(range.upperBound, time: "23:59"))
            .chartYScale(domain: 0.7...5.3)
            .chartYAxis {
                AxisMarks(position: .leading, values: [1, 2, 3, 4, 5]) { v in
                    AxisGridLine().foregroundStyle(.line)
                    AxisValueLabel { FaceView(average: Double(v.as(Int.self) ?? 3), size: 18) }
                }
            }
            .chartXSelection(value: $picked)
            .frame(height: 200)
            .padding(.vertical, 6)
        }
    }
}

/// How the entries split over the five levels, then every mood with its count and share.
struct MoodCounts: View {
    let summary: Summary
    let store: Store

    var body: some View {
        let counts = summary.moodCounts, levels = summary.levelCounts, total = Double(max(summary.entries.count, 1))
        let moods = store.data.moods.filter { counts[$0.id] != nil }.sorted { ($1.level, counts[$1.id]!) < ($0.level, counts[$0.id]!) }
        Card("Mood count") {
            GeometryReader { g in
                let shown = [5, 4, 3, 2, 1].filter { levels[$0] != nil }
                HStack(spacing: 2) {
                    ForEach(shown, id: \.self) { l in
                        Rectangle().fill(color(l)).frame(width: max((g.size.width - 2 * Double(shown.count - 1)) * Double(levels[l]!) / total, 1))
                    }
                }
                .clipShape(.rect(cornerRadius: 6))
            }
            .frame(height: 18).padding(.vertical, 6).accessibilityHidden(true)      // the rows below say the same
            ForEach(moods) { m in
                let n = counts[m.id]!
                HStack(spacing: 12) {
                    FaceView(m, size: 30)
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(m.name).font(.subheadline)
                            Spacer()
                            Text("\(n.formatted()) · \((Double(n) / total).formatted(.percent.precision(.fractionLength(0))))")
                                .font(.subheadline).monospacedDigit().foregroundStyle(.sub)
                        }
                        Bar(progress: Double(n) / total, color: color(m.level), height: 6)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// An average for each weekday, or each part of the day, as a face over its number.
struct FaceColumns: View {
    let items: [(label: String, value: Double?)]

    init(items: [(String, Double?)]) { self.items = items.map { (label: $0.0, value: $0.1) } }

    init(weekdays s: Summary) {
        let cal = Day.calendar, by = s.byWeekday
        items = (0..<7).map { i in
            let d = (cal.firstWeekday - 1 + i) % 7
            return (label: cal.shortStandaloneWeekdaySymbols[d], value: by[d + 1])
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 2) {
            ForEach(items, id: \.label) { item in
                VStack(spacing: 5) {
                    if let v = item.value { FaceView(average: v, size: 34) } else { Circle().fill(Color.line).frame(width: 34, height: 34) }
                    Text(item.value.map(score) ?? "–").font(.subheadline.weight(.semibold)).monospacedDigit()
                    Text(item.label).font(.caption2).foregroundStyle(.sub).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(item.label): \(item.value.map(score) ?? "nothing logged")")
            }
        }
        .padding(.vertical, 6)
    }
}

/// The activities that show up in the same entries most.
struct PairsCard: View {
    let summary: Summary
    let store: Store
    var with: Activity? = nil       // only pairs with this one, showing the other half

    var body: some View {
        let pairs = summary.pairs.filter { with == nil || $0.a == with!.id || $0.b == with!.id }.prefix(5)
        if !pairs.isEmpty {
            Card(with == nil ? "Often together" : "Often together with it") {
                ForEach(pairs) { p in
                    let acts = [p.a, p.b].filter { $0 != with?.id }.compactMap(store.activity)
                    HStack(spacing: 8) {
                        ForEach(acts) { IconTile(icon: $0.icon) }
                        Text(acts.map(\.name).joined(separator: " + ")).font(.subheadline)
                        Spacer()
                        Text(count(p.count, "time", "times")).font(.subheadline).monospacedDigit().foregroundStyle(.sub)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// Every day of a year as a small square in its mood's color. Tap one to see which day it is.
struct YearInPixels: View {
    let year: String
    let days: [String: Double]
    @State private var picked: String?

    private static let label = 1.8      // the month letters' column, in squares

    var body: some View {
        Card("\(year) in pixels") {
            VStack(alignment: .leading, spacing: 12) {
                Canvas { c, size in
                    let w = size.width / (31 + Self.label)
                    for m in 1...12 {
                        let first = String(format: "%@-%02d-01", year, m), last = Int(Span.month.range(first).upperBound.suffix(2))!
                        let y = Double(m - 1) * w
                        c.draw(Text(Day.calendar.veryShortStandaloneMonthSymbols[m - 1]).font(.system(size: w * 0.9, weight: .medium)).foregroundStyle(.sub),
                               at: CGPoint(x: w * 0.6, y: y + w / 2))
                        for d in 1...last {
                            let day = String(format: "%@-%02d-%02d", year, m, d), x = (Self.label + Double(d - 1)) * w
                            if let v = days[day] {
                                c.fill(Path(roundedRect: CGRect(x: x + 0.75, y: y + 0.75, width: w - 1.5, height: w - 1.5), cornerRadius: 2),
                                       with: .color(color(Int(v.rounded()))))
                            } else {
                                c.fill(Path(ellipseIn: CGRect(x: x + w * 0.38, y: y + w * 0.38, width: w * 0.24, height: w * 0.24)), with: .color(.sub.opacity(0.35)))
                            }
                            if day == picked {
                                c.stroke(Path(roundedRect: CGRect(x: x, y: y, width: w, height: w), cornerRadius: 2.5), with: .color(.ink), lineWidth: 1.5)
                            }
                        }
                    }
                }
                .aspectRatio((31 + Self.label) / 12, contentMode: .fit)
                .overlay {
                    GeometryReader { g in
                        Color.clear.contentShape(.rect).onTapGesture { at in
                            let w = g.size.width / (31 + Self.label), m = Int(at.y / w) + 1, d = Int(floor(at.x / w - Self.label)) + 1
                            let day = String(format: "%@-%02d-%02d", year, m, max(d, 0))
                            picked = Day.isValid(day) && day != picked ? day : nil
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Year in pixels for \(year), \(count(days.count, "day", "days")) logged. The calendar has each day.")
                if let picked {
                    Text("\(Day.date(picked).formatted(date: .complete, time: .omitted)): \(days[picked].map { "\(score($0)) out of 5" } ?? "nothing logged")")
                        .font(.caption.weight(.semibold))
                }
                HStack(spacing: 0) {
                    ForEach([5, 4, 3, 2, 1], id: \.self) { l in
                        HStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 2).fill(color(l)).frame(width: 10, height: 10)
                            Text(Mood.levelNames[l]!).font(.caption2).foregroundStyle(.sub).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityHidden(true)
            }
            .padding(.vertical, 6)
            .onChange(of: year) { picked = nil }
        }
    }
}

/// One activity over all time: how often, with which moods, on which days and with what else.
struct ActivityStatsView: View {
    let store: Store
    let activity: Activity

    var body: some View {
        let with = store.data.entries.filter { $0.activities.contains(activity.id) }
        let without = store.data.entries.filter { !$0.activities.contains(activity.id) }
        let s = Summary(with, moods: store.data.moods), other = Summary(without, moods: store.data.moods)
        Page(activity.name) {
            Card(note: "Over all time.") {
                HStack(spacing: 14) {
                    IconTile(icon: activity.icon, on: true, size: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(count(with.count, "time", "times")).font(.title3.strong()).monospacedDigit()
                        if let last = with.first { Text("Last: \(dayTitle(last.day))").font(.subheadline).foregroundStyle(.sub) }
                    }
                }
                .padding(.vertical, 4).accessibilityElement(children: .combine)
            }
            Card("Average mood") {
                FaceColumns(items: [("With it", s.average), ("Without it", other.average)])
            }
            MoodCounts(summary: s, store: store)
            Card("Average mood by weekday") { FaceColumns(weekdays: s) }
            PairsCard(summary: s, store: store, with: activity)
        }
    }
}
