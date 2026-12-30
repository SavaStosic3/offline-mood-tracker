import SwiftUI

/// Every entry, newest first, a card a day.
struct EntriesView: View {
    let store: Store
    @State private var editing: Entry?
    @State private var searching = false
    @State private var top: String?             // the day at the top of the screen, or `start`
    private let start = "start"                 // what's above the days: a prompt until today has an entry, and past years

    var body: some View {
        let today = Day.current()
        let byDay = Dictionary(grouping: store.data.entries, by: \.day)     // each keeps the newest-first order
        let days = byDay.keys.sorted(by: >)
        let past = (1...20).map { (years: $0, day: Day.add(-$0, .year, to: today)) }.filter { byDay[$0.day] != nil }.prefix(3)
        let header = byDay[today] == nil || !past.isEmpty
        let month = top.flatMap { $0 == start ? nil : $0 } ?? today           // the day on top stands for its month
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 14) {
                    if let error = store.error { Text(error).foregroundStyle(.red) }
                    if header {
                        VStack(spacing: 14) {
                            if byDay[today] == nil { prompt(today, first: days.isEmpty) }
                            if !past.isEmpty { yearsAgo(past.map { ($0.years, $0.day, byDay[$0.day]!) }) }
                        }
                        .id(start)
                    }
                    ForEach(days, id: \.self) { day in DayCard(store: store, day: day, entries: byDay[day]!, big: day == today && Look.shared.theme == .moon) { editing = $0 } }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 16)
            }
            .scrollPosition(id: $top, anchor: .top)
            .contentMargins(.top, 10, for: .scrollContent)
            .contentMargins(.bottom, 90, for: .scrollContent)       // room for the add button
            .overlay(alignment: .bottomTrailing) {
                Button { editing = .now() } label: {
                    Image(systemName: "plus").font(.title2.weight(.semibold)).foregroundStyle(.onAccent)
                        .frame(width: 58, height: 58)
                        .background(Circle().fill(.tint).shadow(color: .black.opacity(0.25), radius: 6, y: 3))
                }
                .accessibilityLabel("New entry")
                .padding(20)
            }
            .page("Entries")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    // The month on screen. Its arrows scroll to the nearest month with entries.
                    Stepping(span: .month, day: Binding(get: { month }, set: { to in
                        let day = nearestMonth(to, in: days, older: to < month)
                        let home = to > month && (day == nil || day!.prefix(7) == today.prefix(7))      // back at the top
                        withAnimation { top = home && header ? start : day ?? top }
                    }), oldest: days.last ?? today)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(width: 250)
                    .id("\(month.prefix(7)) \(days.last ?? "")")       // the bar keeps showing the old month without this
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Search", systemImage: "magnifyingglass") { searching = true } }
            }
            .sheet(item: $editing) { EditorView(store: store, entry: $0) }
            .sheet(isPresented: $searching) { SearchView(store: store) }
        }
    }

    /// This date in earlier years. Tap one to go to its day.
    private func yearsAgo(_ past: [(years: Int, day: String, entries: [Entry])]) -> some View {
        VStack(spacing: 0) {
            ForEach(past, id: \.day) { p in
                let moods = p.entries.compactMap { store.mood($0.mood) }
                let note = p.entries.first { !$0.note.isEmpty }?.note ?? p.entries.flatMap(\.activities).compactMap { store.activity($0)?.name }.joined(separator: ", ")
                Button { withAnimation { top = p.day } } label: {
                    HStack(spacing: 12) {
                        FaceView(moods.first, size: 38).frame(width: EntryRow.face)
                        VStack(alignment: .leading, spacing: 2) {
                            Text((p.years == 1 ? "A year ago" : "\(p.years) years ago") + (Day.current() == Day.string(.now) ? " today" : "")).font(.subheadline.weight(.semibold))
                            Text(([moods.map(\.name).joined(separator: ", "), note]).filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.footnote).foregroundStyle(.sub).lineLimit(2).multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.sub.opacity(0.6)).accessibilityHidden(true)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 11).contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    private func prompt(_ today: String, first: Bool) -> some View {
        VStack(spacing: 4) {
            Text(today == Day.string(.now) ? "How are you?" : "How was your day?").font(.title2.strong()).accessibilityAddTraits(.isHeader)
            Text(dayTitle(today)).font(.subheadline).foregroundStyle(.sub)
            ForEach(store.important(on: today)) { ImportantLabel(day: $0, on: today).padding(.top, 8) }
            MoodGrid(moods: store.moods(), selection: nil) { editing = .now(mood: $0.id) }.padding(.top, 14)
            if first {
                Text("Pick a mood to make your first entry. Everything stays on this iPhone.")
                    .font(.footnote).foregroundStyle(.sub).multilineTextAlignment(.center).padding(.top, 12)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 18)
        .card()
    }
}

/// As round as the system's own cards, which got rounder in iOS 26.
private let cardCorner: CGFloat = if #available(iOS 26, *) { 26 } else { 16 }

extension View {
    /// A rounded card. A flat theme has none, only a line below.
    func card() -> some View {
        frame(maxWidth: .infinity)
            .foregroundStyle(.ink)
            .background(.card)
            .clipShape(.rect(cornerRadius: cardCorner, style: .continuous))
            .overlay(alignment: .bottom) { if Look.shared.theme.flat { Color.line.frame(height: 1).padding(.horizontal, -16).offset(y: 7) } }
    }
}

/// Finds entries by a word in the note, a mood or an activity.
struct SearchView: View {
    let store: Store
    @State private var text = ""
    @State private var typing = true
    @State private var editing: Entry?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let found = search(text, in: store.data)
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 14) {
                    if !found.isEmpty { Text(count(found.count, "entry", "entries")).font(.footnote).foregroundStyle(.sub) }
                    ForEach(found) { e in DayCard(store: store, day: e.day, entries: [e]) { editing = $0 } }
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
            }
            .scrollDismissesKeyboard(.immediately)
            .overlay {
                Group {
                    if text.allSatisfy(\.isWhitespace) {
                        ContentUnavailableView("Search your diary", systemImage: "magnifyingglass", description: Text("Try a word from a note, a mood or an activity. With several words, an entry needs them all."))
                    } else if found.isEmpty {
                        ContentUnavailableView.search(text: text)
                    }
                }
                .foregroundStyle(.ink, .sub)
            }
            .searchable(text: $text, isPresented: $typing, placement: .navigationBarDrawer(displayMode: .always), prompt: "Notes, moods, activities")
            .onChange(of: typing) { if !typing { dismiss() } }       // its ✕ closes the page too
            .page("Search")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(item: $editing) { EditorView(store: store, entry: $0) }
        }
    }
}

/// One day's entries. Several get a band in the day's average color, and a line from face to face.
struct DayCard: View {
    let store: Store
    let day: String
    let entries: [Entry]
    var big = false             // the only entry of the day in the middle, under a big moon
    let edit: (Entry) -> Void
    @State private var deleting: String?

    var body: some View {
        let several = entries.count > 1, big = big && !several
        VStack(alignment: .leading, spacing: 0) {
            if several {
                let level = Int((Summary(entries, moods: store.data.moods).average ?? 3).rounded())
                HStack(spacing: 12) {
                    Circle().strokeBorder(color(level), lineWidth: 3).frame(width: 13, height: 13).frame(width: EntryRow.face)
                    Text(dayTitle(day)).font(.footnote.weight(.semibold)).foregroundStyle(.ink).fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(color(level).opacity(Look.shared.theme.flat ? 0 : 0.2))
            }
            ForEach(store.important(on: day)) { ImportantLabel(day: $0, on: day, gap: 21).padding(.horizontal, 23).padding(.top, 12) }
            ForEach(entries) { e in
                VStack(spacing: 0) {
                    Button { edit(e) } label: {
                        EntryRow(store: store, entry: e, date: several ? nil : dayTitle(day), big: big).padding(.horizontal, 14).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .overlay(alignment: .topTrailing) {
                        Menu {
                            Button("Edit", systemImage: "pencil") { edit(e) }
                            Button("Delete", systemImage: "trash", role: .destructive) { deleting = e.id }.tint(.red)
                        } label: {
                            Image(systemName: "ellipsis").font(.subheadline.weight(.semibold)).foregroundStyle(Color.sub)
                                .frame(width: 44, height: 44).contentShape(.rect)
                        }
                        .accessibilityLabel("Edit or delete")
                        .confirmationDialog("Delete this entry?", isPresented: Binding { deleting == e.id } set: { if !$0 { deleting = nil } }, titleVisibility: .visible) {
                            Button("Delete entry", role: .destructive) { withAnimation { store.delete(e) } }
                        }
                        .padding(.trailing, 4)
                    }
                    if !e.photos.isEmpty {
                        PhotoGrid(store: store, entry: e).padding(.leading, big ? 14 : 14 + EntryRow.face + 12).padding(.trailing, 14).padding(.bottom, 14)
                    }
                }
                .background(alignment: .topLeading) {
                    if e.id != entries.last?.id {       // down to the next face
                        Capsule().fill(Color.line).frame(width: 3)
                            .padding(.top, 13 + EntryRow.face + 7).padding(.bottom, -6).padding(.leading, 14 + EntryRow.face / 2 - 1.5)
                    }
                }
            }
        }
        .card()
    }
}

/// An entry beside its mood's face.
struct EntryRow: View {
    let store: Store
    let entry: Entry
    var date: String?
    var big = false
    static let face: CGFloat = 46

    var body: some View {
        let mood = store.mood(entry.mood), acts = entry.activities.compactMap(store.activity)
        let time = Day.date(entry.day, time: entry.time).formatted(date: .omitted, time: .shortened)
        let side = big ? HorizontalAlignment.center : .leading
        (big ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))) {
            FaceView(mood, size: big ? 136 : Self.face)
            VStack(alignment: side, spacing: 6) {
                VStack(alignment: side, spacing: 1) {
                    if let date { Text(date).font(.footnote).foregroundStyle(.sub).fixedSize(horizontal: false, vertical: true) }
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(mood?.name ?? "").font(.title3.strong()).foregroundStyle(.ink)
                        Text(time).font(.footnote).foregroundStyle(Color.sub).monospacedDigit()
                    }
                }
                .padding(.trailing, big ? 0 : 34)         // the menu's place
                if !acts.isEmpty {
                    // One text, so it wraps like a sentence. The hard spaces keep a symbol, its name and the dot on one line.
                    let gap = Look.shared.theme == .moon ? "\u{202F}" : "\u{A0}"      // Hoefler Text's own is three spaces wide
                    acts.enumerated().reduce(Text("")) { text, a in
                        let name = a.element.name.replacingOccurrences(of: " ", with: gap)
                        let dot = Text(a.offset < acts.count - 1 ? "\(gap)• " : "").foregroundStyle(.sub.opacity(0.6))
                        return Text("\(text)\(Text(Image(systemName: a.element.icon).symbolRenderingMode(.monochrome)).foregroundStyle(Color.accent))\(gap)\(name)\(dot)")
                    }
                    .font(.subheadline).foregroundStyle(.ink).lineSpacing(5)
                }
                if !entry.note.isEmpty { Text(entry.note).font(.subheadline).foregroundStyle(Color.ink).lineLimit(8).padding(.top, 2) }
            }
            .frame(maxWidth: .infinity, minHeight: Self.face, alignment: big ? .center : .leading)
        }
        .padding(.vertical, 13)
        .multilineTextAlignment(big ? .center : .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([date ?? "", mood?.name ?? "", time, acts.map(\.name).formatted(.list(type: .and)), entry.note].filter { !$0.isEmpty }.joined(separator: ", "))
    }
}

/// The moods as faces with names, five in a row.
struct MoodGrid: View {
    let moods: [Mood]
    let selection: String?
    let pick: (Mood) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: 5), spacing: 12) {
            ForEach(moods) { m in
                Button { pick(m) } label: {
                    VStack(spacing: 5) {
                        FaceView(m, size: 46)
                            .opacity(selection?.isEmpty != false || m.id == selection ? 1 : 0.55)
                            .padding(4)
                            .overlay { if m.id == selection { Circle().stroke(.tint, lineWidth: 3) } }
                        Text(m.name).font(.caption.weight(m.id == selection ? .bold : .medium)).foregroundStyle(m.id == selection ? .ink : .sub).multilineTextAlignment(.center)
                            .lineLimit(m.name.contains(" ") ? 2 : 1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity).contentShape(.rect)
                }
                .choice(m.name, on: m.id == selection)
            }
        }
    }
}

/// Makes an entry, or changes one.
struct EditorView: View {
    let store: Store
    @State private var entry: Entry
    @State private var photos: [String: Data] = [:]         // added here and not saved yet
    @State private var adding = false
    @State private var deleting = false
    @FocusState private var writing: Bool
    private let original: Entry
    private let new: Bool
    @Environment(\.dismiss) private var dismiss

    init(store: Store, entry: Entry) {
        self.store = store
        original = entry
        new = !store.data.entries.contains { $0.id == entry.id }
        _entry = State(initialValue: entry)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { page in form(page) }
        }
        .environment(\.stall, .pick)
    }

    private func form(_ page: ScrollViewProxy) -> some View {
        let today = Day.string(.now), current = Day.current()
        return Page(!new ? "Edit entry" : Look.shared.theme == .fruit ? "Pick of the day" : "New entry") {
            Card(note: new && current != today && entry.day == current ? "It's after midnight, so this counts for the day you just had, as its last entry. Pick Today if it's for the new one." : "") {
                if Look.shared.theme == .moon { FaceView(.flat, level: store.mood(entry.mood)?.level ?? 1, size: 150).frame(maxWidth: .infinity).padding(.vertical, 8) }
                MoodGrid(moods: store.moods(with: original.mood), selection: entry.mood) { entry.mood = $0.id }.padding(.vertical, 6)
                DatePicker("When", selection: Binding(get: { Day.date(entry.day, time: entry.time) },
                                                      set: { entry.day = Day.string($0); entry.time = Day.time($0) }), in: ...Date.now)
                    .labelsHidden().frame(maxWidth: .infinity)     // "When" has no room beside them in large text
                if new && current != today {
                    Picker("Which day", selection: Binding(get: { entry.day }, set: { let e = Entry.now(on: $0); entry.day = e.day; entry.time = e.time })) {
                        Text("Yesterday").tag(current)
                        Text("Today").tag(today)
                    }
                    .pickerStyle(.segmented)
                }
            }
            ForEach(store.data.groups) { g in
                let acts = store.data.activities.filter { $0.group == g.id && (!$0.archived || original.activities.contains($0.id)) }
                if !acts.isEmpty { Card(g.name) { grid(acts) } }
            }
            Card("Note") {
                TextField("Anything to remember?", text: $entry.note, axis: .vertical).lineLimit(4...8).focused($writing).id("note")
            }
            PhotosSection(store: store, entry: $entry, added: $photos, adding: $adding)
            Card {
                NavigationLink { ActivitiesView(store: store) } label: { Label("Edit activities", systemImage: "square.grid.2x2") }
                NavigationLink { MoodsView(store: store) } label: { Label("Edit moods", systemImage: "face.smiling") }
            }
            if !new {
                Card {
                    Button("Delete entry", role: .destructive) { deleting = true }
                        .confirmationDialog("Delete this entry?", isPresented: $deleting, titleVisibility: .visible) {
                            Button("Delete entry", role: .destructive) { store.delete(entry); dismiss() }
                        }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        // A growing note would otherwise slide behind the keyboard. Past eight lines it scrolls by itself.
        .onChange(of: entry.note) { page.scrollTo("note", anchor: .bottom) }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
            if writing { withAnimation { page.scrollTo("note", anchor: .bottom) } }       // the time has a keyboard too
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    entry.note = entry.note.trimmingCharacters(in: .whitespacesAndNewlines)
                    entry.activities.removeAll { store.activity($0) == nil }     // deleted from "Edit activities" meanwhile
                    store.save(entry, added: photos)
                    dismiss()
                }
                .disabled(store.mood(entry.mood) == nil || adding)
            }
        }
        .interactiveDismissDisabled(entry != original || adding)
    }

    private func grid(_ acts: [Activity]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 4, alignment: .top)], spacing: 12) {
            ForEach(acts) { a in
                let on = entry.activities.contains(a.id)
                Button {
                    if on { entry.activities.removeAll { $0 == a.id } } else { entry.activities.append(a.id) }
                } label: {
                    VStack(spacing: 5) {
                        IconTile(icon: a.icon, on: on, size: 46)
                        Text(a.name).font(.caption.weight(on ? .bold : .regular)).multilineTextAlignment(.center).lineLimit(a.name.contains(" ") ? 2 : 1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity).contentShape(.rect)
                }
                .choice(a.name, on: on)
            }
        }
        .padding(.vertical, 6)
    }
}
