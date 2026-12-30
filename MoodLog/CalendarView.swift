import SwiftUI

/// A month of moods, the day you tap, and the days that matter to you.
struct CalendarView: View {
    let store: Store
    @State private var month = Day.string(.now)         // any day in the month on show
    @State private var selected = Day.string(.now)
    @State private var editing: Entry?
    @State private var changing: ImportantDay?

    var body: some View {
        let today = Day.string(.now)
        NavigationStack {
            Page("Calendar") {
                let theme = Look.shared.theme
                Card {
                    VStack(spacing: 10) {
                        Stepping(span: .month, day: $month, future: true)
                        if theme == .moon { dial(today) } else { grid(today) }
                    }
                    .padding(.vertical, 6)
                    .transformEnvironment(\.colorScheme) { if theme == .fruit { $0 = .dark } }
                    .listRowBackground(theme == .fruit ? rgb(0x5B3F8F) : .card)        // a fruit tray
                }
                Card(dayTitle(selected)) {
                    ForEach(store.important(on: selected)) { d in
                        Button { changing = d } label: { ImportantLabel(day: d, on: selected) }
                    }
                    ForEach(store.entries(in: selected...selected)) { e in
                        VStack(spacing: 0) {
                            Button { editing = e } label: { EntryRow(store: store, entry: e).contentShape(.rect) }.buttonStyle(.plain)
                            if !e.photos.isEmpty { PhotoGrid(store: store, entry: e).padding(.leading, EntryRow.face + 12).padding(.bottom, 14) }
                        }
                        .listRowInsets(EdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 14))
                        .swipeActions(allowsFullSwipe: false) { Button("Delete", role: .destructive) { store.delete(e) }.tint(.red) }
                    }
                    if selected <= today {
                        Button { editing = .now(on: selected) } label: { Label("Add entry", systemImage: "plus") }
                    } else if store.important(on: selected).isEmpty {
                        Text("Still to come.").foregroundStyle(.sub)
                    }
                }
                Card("Important days", note: store.data.important.isEmpty ? "Birthdays, anniversaries, trips: they're marked on the calendar, with the days left until each one." : "") {
                    ForEach(ImportantDay.sorted(store.data.important, today: today)) { d in
                        Button { changing = d } label: { row(d, today) }
                            .swipeActions(allowsFullSwipe: false) { Button("Delete", role: .destructive) { store.delete(d) }.tint(.red) }
                    }
                    Button { changing = ImportantDay(name: "", icon: "star", day: selected) } label: { Label("Add important day", systemImage: "plus") }
                }
            }
            .toolbar {
                if selected != today || month.prefix(7) != today.prefix(7) {
                    ToolbarItem(placement: .topBarTrailing) { Button("Today") { month = today; selected = today } }
                }
            }
            .sheet(item: $editing) { EditorView(store: store, entry: $0) }
            .sheet(item: $changing) { ImportantDayEditor(store: store, day: $0) }
        }
    }

    private func grid(_ today: String) -> some View {
        let range = Span.month.range(month), cal = Day.calendar
        let entries = Dictionary(grouping: store.entries(in: range), by: \.day)
        let average = Summary(entries.values.flatMap { $0 }, moods: store.data.moods).days
        let blanks = (Day.weekday(range.lowerBound) - cal.firstWeekday + 7) % 7
        let names = cal.veryShortStandaloneWeekdaySymbols
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4) {
            // One grid, so every id in it has to be different: a repeated one drops a cell.
            ForEach((0..<7).map { "name\((cal.firstWeekday - 1 + $0) % 7)" }, id: \.self) { id in
                Text(names[Int(id.suffix(1))!]).font(.caption2.weight(.semibold)).foregroundStyle(.sub).accessibilityHidden(true)
            }
            ForEach((0..<blanks).map { "blank\($0)" }, id: \.self) { _ in Color.clear.accessibilityHidden(true) }
            ForEach((0...Day.between(range.lowerBound, range.upperBound)).map { Day.add($0, to: range.lowerBound) }, id: \.self) { d in
                cell(d, entries[d] ?? [], average[d], today)
            }
        }
    }

    private func cell(_ d: String, _ entries: [Entry], _ average: Double?, _ today: String) -> some View {
        let important = store.important(on: d)
        return Button { selected = d } label: {
            VStack(spacing: 2) {
                Group {
                    if entries.count == 1 { FaceView(store.mood(entries[0].mood), size: 32) }
                    else if let average { FaceView(average: average, size: 32) }
                    else if d <= today || Look.shared.theme == .fruit { Circle().fill(Color.line).frame(width: 32, height: 32) }
                    else { Circle().strokeBorder(Color.line, lineWidth: 1.5).frame(width: 32, height: 32) }
                }
                .overlay(alignment: .topTrailing) {
                    if let first = important.first {
                        IconGlyph(icon: first.icon).font(.system(size: 9, weight: .bold)).foregroundStyle(.onAccent)
                            .frame(width: 17, height: 17).background(.tint, in: .circle)
                            .overlay { Circle().stroke(Color.card, lineWidth: 1.5) }
                            .offset(x: 6, y: -4)
                    }
                }
                Text("\(Int(d.suffix(2))!)").font(.caption2.weight(d == today ? .bold : .regular)).monospacedDigit()
                    .foregroundStyle(d == today ? AnyShapeStyle(.tint) : AnyShapeStyle(d < today ? .ink : .sub))
            }
            .frame(maxWidth: .infinity).padding(.vertical, 4)
            .background { if d == selected { RoundedRectangle(cornerRadius: 10).fill(.line) } }
            .contentShape(.rect)
        }
        .choice(spoken(d, entries), on: d == selected)
    }

    private func spoken(_ d: String, _ entries: [Entry]) -> String {
        ([Day.date(d).formatted(date: .complete, time: .omitted)] + entries.compactMap { store.mood($0.mood)?.name } + store.important(on: d).map(\.name))
            .joined(separator: ", ")
    }

    /// Moon's month: its days in a ring, to turn with your thumb, and the chosen one in the middle.
    private func dial(_ today: String) -> some View {
        let range = Span.month.range(month), last = Day.between(range.lowerBound, range.upperBound), all = Double(last + 1)
        let entries = Dictionary(grouping: store.entries(in: range), by: \.day)
        let average = Summary(entries.values.flatMap { $0 }, moods: store.data.moods).days
        return GeometryReader { g in
            let mid = g.size.width / 2
            ZStack {
                middle(today, entries[selected] ?? []).frame(width: mid * 1.1, height: mid)
                ForEach(0...last, id: \.self) { i in
                    let d = Day.add(i, to: range.lowerBound), turn = Double(i) / all * 2 * .pi, x = sin(turn), y = -cos(turn)
                    Button { selected = d } label: { moon(average[d], on: d == selected) }
                        .choice(spoken(d, entries[d] ?? []), on: d == selected)
                        .position(x: mid + x * (mid - 17), y: mid + y * (mid - 17))
                    mark(d).position(x: mid + x * (mid - 45), y: mid + y * (mid - 45))
                }
            }
            .contentShape(Ring(width: 44), eoFill: true)      // the page still scrolls from the middle
            .highPriorityGesture(DragGesture(minimumDistance: 4).onChanged { v in
                let i = Int((atan2(v.location.x - mid, mid - v.location.y) / (2 * .pi) * all).rounded())
                selected = Day.add((i + last + 1) % (last + 1), to: range.lowerBound)
            })
        }
        .aspectRatio(1, contentMode: .fit)
        .sensoryFeedback(.selection, trigger: selected)
        .onChange(of: month, initial: true) { if !range.contains(selected) { selected = range.contains(today) ? today : range.lowerBound } }
    }

    private func moon(_ average: Double?, on: Bool) -> some View {
        Group {
            if let average { FaceView(average: average, size: 23) } else { Circle().fill(Color.sub).frame(width: 4, height: 4) }
        }
        .frame(width: 27, height: 32).contentShape(.rect)
        .overlay { if on { Circle().stroke(.tint, lineWidth: 1.2).frame(width: 31, height: 31) } }
    }

    /// Inside the ring: what a day is important for, or its number at the start of a week.
    @ViewBuilder private func mark(_ d: String) -> some View {
        Group {
            if let day = store.important(on: d).first { IconGlyph(icon: day.icon).font(.system(size: 13)).foregroundStyle(.tint) }
            else if d.hasSuffix("-01") || Day.weekday(d) == Day.calendar.firstWeekday {
                Text("\(Int(d.suffix(2))!)").font(.custom("Hoefler Text", fixedSize: 14)).foregroundStyle(.sub)
            }
        }
        .accessibilityHidden(true)
    }

    private func middle(_ today: String, _ entries: [Entry]) -> some View {
        let day = Day.date(selected), moods = entries.compactMap { store.mood($0.mood)?.name }, important = store.important(on: selected).map(\.name)
        let acts = entries.flatMap(\.activities).compactMap { store.activity($0)?.name }
        return VStack(spacing: 2) {
            Text("\(day.formatted(.dateTime.weekday(.wide))) \(day.formatted(.dateTime.day()))").font(.footnote).foregroundStyle(.sub)
            Text(!moods.isEmpty ? moods.joined(separator: ", ") : important.first ?? (selected > today ? "Still to come" : "Nothing logged"))
                .font(moods.isEmpty ? .title3 : .largeTitle).lineLimit(2)
            if !acts.isEmpty { Text(acts.joined(separator: ", ")).font(.subheadline).lineLimit(3) }
        }
        .multilineTextAlignment(.center).minimumScaleFactor(0.5)
        .accessibilityHidden(true)      // the day's card below says it
    }

    private func row(_ d: ImportantDay, _ today: String) -> some View {
        let next = d.next(from: today), n = d.years(to: next)
        return HStack(spacing: 12) {
            IconTile(icon: d.icon, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(d.name).foregroundStyle(Color.ink)
                Text(Day.date(next).formatted(date: .abbreviated, time: .omitted) + (d.yearly && n > 0 ? " · \(count(n, "year", "years"))" : ""))
                    .font(.caption).foregroundStyle(Color.sub)
            }
            Spacer()
            Text(ImportantDay.distance(today, next)).font(.subheadline.weight(.medium)).monospacedDigit()
                .foregroundStyle(next < today ? Color.sub : Color.ink)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// An important day on its own date: "Our anniversary · 3 years".
struct ImportantLabel: View {
    let day: ImportantDay
    let on: String
    var gap: CGFloat = 10

    var body: some View {
        let n = day.years(to: on)
        HStack(spacing: gap) {
            IconTile(icon: day.icon, on: true, size: 28)
            Text(day.name).font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
            if n > 0 { Text(count(n, "year", "years")).font(.caption).foregroundStyle(Color.sub) }
            Spacer()
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

nonisolated private struct Ring: Shape {
    let width: CGFloat

    func path(in box: CGRect) -> Path {
        var p = Path(ellipseIn: box)
        p.addEllipse(in: box.insetBy(dx: width, dy: width))
        return p
    }
}

struct ImportantDayEditor: View {
    let store: Store
    @State var day: ImportantDay
    @State private var deleting = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let new = !store.data.important.contains { $0.id == day.id }
        NavigationStack {
            Page(new ? "New important day" : "Edit important day") {
                Card(note: day.yearly ? "For a birthday or anniversary, use the first one to see how many years it's been." : "") {
                    IconTile(icon: day.icon, on: true, size: 72).frame(maxWidth: .infinity).padding(.vertical, 4)
                    TextField("Name", text: $day.name).multilineTextAlignment(.center).font(.title3.weight(.semibold))
                    DatePicker("Date", selection: Binding(get: { Day.date(day.day) }, set: { day.day = Day.string($0) }), displayedComponents: .date)
                    Toggle("Every year", isOn: $day.yearly)
                    IconLink(selection: $day.icon)
                }
                if !new {
                    Card {
                        Button("Delete important day", role: .destructive) { deleting = true }
                            .confirmationDialog("Delete \(day.name)?", isPresented: $deleting, titleVisibility: .visible) {
                                Button("Delete", role: .destructive) { store.delete(day); dismiss() }
                            }
                    }
                }
            }
            .toolbar { SaveBar(name: $day.name) { store.save(day) } }
        }
    }
}
