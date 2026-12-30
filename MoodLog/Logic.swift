import Foundation

/// The app's name, in one place: it's a working name.
nonisolated let appName = "Mood Log"

/// Calendar days as text ("2026-12-22"), so an entry keeps its day when you travel.
nonisolated enum Day {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = .current
        c.firstWeekday = Calendar.current.firstWeekday
        return c
    }
    static func string(_ d: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    /// Noon on that day, or the time given ("21:40").
    static func date(_ s: String, time: String = "12:00") -> Date {
        let p = s.split(separator: "-").compactMap { Int($0) }, t = time.split(separator: ":").compactMap { Int($0) }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: t[0], minute: t[1]))!
    }
    static func time(_ d: Date) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour!, c.minute!)
    }
    /// Whether text from outside the app is a real day, so `date` can read it.
    static func isValid(_ s: String) -> Bool {
        s.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}$", options: .regularExpression) != nil && string(date(s)) == s
    }
    static func time(minutes: Int) -> String { String(format: "%02d:%02d", minutes / 60, minutes % 60) }
    static func isValid(time: String) -> Bool {
        time.range(of: "^([01][0-9]|2[0-3]):[0-5][0-9]$", options: .regularExpression) != nil
    }
    static func add(_ n: Int, _ unit: Calendar.Component = .day, to s: String) -> String {
        string(calendar.date(byAdding: unit, value: n, to: date(s))!)
    }
    /// Days from `a` to `b`, negative when `b` is earlier.
    static func between(_ a: String, _ b: String) -> Int {
        calendar.dateComponents([.day], from: date(a), to: date(b)).day!
    }
    /// The day still going on. Until 4 in the morning that's the one before: at 1 a.m. people mean the day they just had.
    static func current(_ now: Date = .now) -> String {
        time(now) < "04:00" ? add(-1, to: string(now)) : string(now)
    }
    /// 1 for Sunday to 7 for Saturday.
    static func weekday(_ s: String) -> Int { calendar.component(.weekday, from: date(s)) }
    /// The weekdays in the order the iPhone's calendar has them.
    static var week: [Int] { (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 } }
}

// MARK: What you log

/// How a mood is drawn. Style.swift has the drawings.
nonisolated enum Face: String, Codable, CaseIterable, Sendable {
    case beam, laugh, smile, wink, calm, soft, flat, sleepy, surprised, worried, frown, cry, angry
}

nonisolated struct Mood: Codable, Hashable, Identifiable, Sendable {
    var id = UUID().uuidString
    var name: String
    var level: Int              // 5 is best, 1 is worst: what averages and colors are made from
    var face: Face
    var archived = false        // kept for old entries, not offered for new ones

    static let levelNames = [1: "Awful", 2: "Bad", 3: "Okay", 4: "Good", 5: "Great"]
    static let starters = [
        Mood(id: "great", name: "Great", level: 5, face: .beam), Mood(id: "good", name: "Good", level: 4, face: .smile),
        Mood(id: "okay", name: "Okay", level: 3, face: .flat), Mood(id: "bad", name: "Bad", level: 2, face: .frown),
        Mood(id: "awful", name: "Awful", level: 1, face: .cry),
    ]
    /// The plain one nearest an average.
    static func near(_ average: Double) -> Mood { starters[5 - min(max(Int(average.rounded()), 1), 5)] }
}

nonisolated struct ActivityGroup: Codable, Hashable, Identifiable, Sendable {
    var id = UUID().uuidString
    var name: String

    static let starters = [
        ActivityGroup(id: "sleep", name: "Sleep"), ActivityGroup(id: "people", name: "People"),
        ActivityGroup(id: "health", name: "Health"), ActivityGroup(id: "free", name: "Free time"),
        ActivityGroup(id: "daily", name: "Day to day"),
    ]
}

nonisolated struct Activity: Codable, Hashable, Identifiable, Sendable {
    var id = UUID().uuidString
    var name: String
    var icon: String            // an SF Symbol
    var group: String           // an ActivityGroup's id
    var archived = false

    static let starters: [Activity] = [
        ("sleep", [("Slept well", "moon.stars"), ("Slept okay", "moon"), ("Slept badly", "moon.zzz")]),
        ("people", [("Family", "house"), ("Friends", "person.2"), ("Partner", "heart"), ("Time alone", "person")]),
        ("health", [("Walk", "figure.walk"), ("Workout", "dumbbell"), ("Ate well", "leaf"), ("Fast food", "takeoutbag.and.cup.and.straw"),
                    ("Medicine", "pills"), ("Unwell", "facemask")]),
        ("free", [("Reading", "book"), ("Music", "music.note"), ("Movies and TV", "tv"), ("Games", "gamecontroller"),
                  ("Outdoors", "tree"), ("Creative", "paintpalette"), ("Rest", "sofa")]),
        ("daily", [("Work", "briefcase"), ("Study", "graduationcap"), ("Cleaning", "bubbles.and.sparkles"), ("Cooking", "frying.pan"),
                   ("Shopping", "cart"), ("Travel", "airplane")]),
    ].flatMap { group, list in list.map { Activity(id: "starter:" + $0.0.lowercased(), name: $0.0, icon: $0.1, group: group) } }
}

nonisolated struct Entry: Codable, Hashable, Identifiable, Sendable {
    var id = UUID().uuidString
    var day: String             // "2026-12-22"
    var time: String            // "21:40"
    var mood: String            // a Mood's id
    var activities: [String] = []
    var note = ""
    var photos: [String] = []   // names of files, see Files

    /// One made at this moment. After midnight it's the last of the day before, unless `day` says otherwise.
    // ponytail: saved as 11:59 PM, which sorts right and fits every export. Needs a field of its own if the real time ever matters.
    static func now(mood: String = "", on day: String? = nil, _ now: Date = .now) -> Entry {
        let current = Day.current(now), day = day ?? current
        return Entry(day: day, time: day == current && day != Day.string(now) ? "23:59" : Day.time(now), mood: mood)
    }

    static func newestFirst(_ a: Entry, _ b: Entry) -> Bool { (a.day, a.time, a.id) > (b.day, b.time, b.id) }
}

nonisolated extension Entry {
    /// Files from before there were photos don't mention them.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), day: try c.decode(String.self, forKey: .day), time: try c.decode(String.self, forKey: .time),
                  mood: try c.decode(String.self, forKey: .mood), activities: try c.decode([String].self, forKey: .activities),
                  note: try c.decode(String.self, forKey: .note), photos: try c.decodeIfPresent([String].self, forKey: .photos) ?? [])
    }
}

/// A birthday, a trip, an anniversary.
nonisolated struct ImportantDay: Codable, Hashable, Identifiable, Sendable {
    var id = UUID().uuidString
    var name: String
    var icon: String
    var day: String
    var yearly = false

    /// Its date in the year `n` years on. One on February 29 falls on the 28th in other years.
    private func anniversary(_ n: Int) -> String { Day.add(n, .year, to: day) }
    /// Which anniversary falls in the year of `d`, 0 for the day itself.
    func years(to d: String) -> Int { Int(d.prefix(4))! - Int(day.prefix(4))! }

    func falls(on d: String) -> Bool { d == day || (yearly && d > day && anniversary(years(to: d)) == d) }

    /// The next time it comes, today included. One that doesn't repeat keeps its own date.
    func next(from today: String) -> String {
        guard yearly, day < today else { return day }
        let n = years(to: today), this = anniversary(n)
        return this >= today ? this : anniversary(n + 1)
    }

    /// Those still to come, soonest first, then the past ones, latest first.
    static func sorted(_ all: [ImportantDay], today: String) -> [ImportantDay] {
        let dated = all.map { ($0, $0.next(from: today)) }
        return dated.filter { $0.1 >= today }.sorted { ($0.1, $0.0.name) < ($1.1, $1.0.name) }.map(\.0)
            + dated.filter { $0.1 < today }.sorted { ($0.1, $0.0.name) > ($1.1, $1.0.name) }.map(\.0)
    }

    static func distance(_ from: String, _ to: String) -> String {
        switch Day.between(from, to) {
        case 0: "Today"
        case 1: "Tomorrow"
        case -1: "Yesterday"
        case let n where n > 0: "In \(n.formatted()) days"
        case let n: "\((-n).formatted()) days ago"
        }
    }
}

// MARK: Stats

nonisolated enum Span: String, CaseIterable, Sendable {
    case week, month, year, all

    /// The week, month or year around `day`. For all time, from `first` to `day`.
    func range(_ day: String, first: String? = nil) -> ClosedRange<String> {
        switch self {
        case .week:
            let start = Day.add(-((Day.weekday(day) - Day.calendar.firstWeekday + 7) % 7), to: day)
            return start...Day.add(6, to: start)
        case .month:
            let start = "\(day.prefix(7))-01"
            return start...Day.add(-1, to: Day.add(1, .month, to: start))
        case .year: return "\(day.prefix(4))-01-01"..."\(day.prefix(4))-12-31"
        case .all: return min(first ?? day, day)...day
        }
    }

    /// The same kind of range, `n` before or after.
    func step(_ n: Int, from day: String) -> String {
        switch self {
        case .week: Day.add(7 * n, to: day)
        case .month: Day.add(n, .month, to: "\(day.prefix(7))-01")
        case .year: Day.add(n, .year, to: "\(day.prefix(4))-01-01")
        case .all: day
        }
    }
}

nonisolated enum DayPart: String, CaseIterable, Sendable {
    case morning, afternoon, evening, night
    init(_ time: String) {
        switch time.prefix(2) {
        case "05"..."11": self = .morning
        case "12"..."16": self = .afternoon
        case "17"..."20": self = .evening
        default: self = .night
        }
    }
}

/// The newest day in the month of `day`, or in the nearest one with entries further that way. `days` is newest first.
nonisolated func nearestMonth(_ day: String, in days: [String], older: Bool) -> String? {
    let month = day.prefix(7)
    if older { return days.first { $0.prefix(7) <= month } }
    guard let near = days.last(where: { $0.prefix(7) >= month }) else { return nil }
    return days.first { $0.prefix(7) == near.prefix(7) }
}

/// The entries with every word of `text` in their note, mood or activities. Capitals and accents don't matter.
nonisolated func search(_ text: String, in data: MoodData) -> [Entry] {
    let words = text.split(whereSeparator: \.isWhitespace)
    guard !words.isEmpty else { return [] }
    let names = Dictionary(data.moods.map { ($0.id, $0.name) } + data.activities.map { ($0.id, $0.name) }) { $1 }
    return data.entries.filter { e in
        let all = ([e.note] + ([e.mood] + e.activities).compactMap { names[$0] }).joined(separator: "\n")
        return words.allSatisfy(all.localizedStandardContains)
    }
}

/// One of the reminders you set up.
nonisolated struct Reminder: Codable, Hashable, Identifiable, Sendable {
    var id = UUID().uuidString
    var minutes = 20 * 60 + 30  // half past eight, in minutes after midnight
    var days = Set(1...7)       // 1 for Sunday to 7 for Saturday
    var text = ""
    var skip = true             // on days that are logged
    var on = true

    /// Each can take seven of the 64 notifications that iOS keeps for an app.
    static let most = 8

    var time: String { Day.time(minutes: minutes) }
    var title: String { text.isEmpty ? (4 * 60..<17 * 60 ~= minutes ? "How are you?" : "How was your day?") : text }
    var when: String {
        if days.count == 7 { return "Every day" }
        if days == Set(2...6) { return "Monday to Friday" }
        return Day.week.filter(days.contains).map { Day.calendar.shortStandaloneWeekdaySymbols[$0 - 1] }.joined(separator: ", ")
    }

    /// What to ask iOS for: one notification for each weekday, which comes back every week by itself. If its next day is
    /// logged, that one is left out and only the one a week later is planned, until the app is opened and plans again.
    func notices(logged: Set<String>, now: Date = .now) -> [(weekday: Int, date: String, weekly: Bool)] {
        guard on else { return [] }
        let today = Day.string(now)
        return days.sorted().map { weekday in
            var date = Day.add((weekday - Day.weekday(today) + 7) % 7, to: today)
            if Day.date(date, time: time) <= now { date = Day.add(7, to: date) }
            let done = skip && logged.contains(Day.current(Day.date(date, time: time)))
            return (weekday, done ? Day.add(7, to: date) : date, !done)
        }
    }
}

/// The numbers behind the stats page, for some of the entries.
nonisolated struct Summary: Sendable {
    let entries: [Entry]
    private let levels: [String: Int]           // by mood id
    let days: [String: Double]                  // the average level of each logged day

    init(_ entries: [Entry], moods: [Mood]) {
        self.entries = entries
        let levels = Dictionary(moods.map { ($0.id, $0.level) }) { $1 }
        self.levels = levels
        days = Self.averages(entries, levels) { $0.day }
    }

    private static func averages<K: Hashable>(_ es: [Entry], _ levels: [String: Int], by key: (Entry) -> K) -> [K: Double] {
        Dictionary(grouping: es, by: key).compactMapValues { mean($0.compactMap { levels[$0.mood] }.map(Double.init)) }
    }
    private static func mean(_ v: [Double]) -> Double? { v.isEmpty ? nil : v.reduce(0, +) / Double(v.count) }

    /// Each logged day counts once, however many entries it has.
    var average: Double? { Self.mean(Array(days.values)) }
    var byWeekday: [Int: Double] {
        Dictionary(grouping: days, by: { Day.weekday($0.key) }).compactMapValues { Self.mean($0.map(\.value)) }
    }
    var byPart: [DayPart: Double] { Self.averages(entries, levels) { DayPart($0.time) } }
    var byMonth: [String: Double] {
        Dictionary(grouping: days, by: { String($0.key.prefix(7)) }).compactMapValues { Self.mean($0.map(\.value)) }
    }

    var moodCounts: [String: Int] { Dictionary(entries.map { ($0.mood, 1) }, uniquingKeysWith: +) }
    var levelCounts: [Int: Int] { Dictionary(entries.compactMap { levels[$0.mood] }.map { ($0, 1) }, uniquingKeysWith: +) }

    /// How often each activity was logged, most first.
    var activityCounts: [(id: String, count: Int)] {
        Dictionary(entries.flatMap { Set($0.activities) }.map { ($0, 1) }, uniquingKeysWith: +)
            .map { (id: $0.key, count: $0.value) }.sorted { ($1.count, $0.id) < ($0.count, $1.id) }
    }

    /// How much higher or lower the average mood is in entries with an activity than in those without it.
    /// Needs a few entries of each, or one good day would decide it.
    func effects() -> [(id: String, change: Double)] {
        let rated = entries.compactMap { e in levels[e.mood].map { (acts: Set(e.activities), level: Double($0)) } }
        let total = rated.reduce(0) { $0 + $1.level }
        var sums: [String: (sum: Double, count: Int)] = [:]
        for r in rated { for a in r.acts { sums[a, default: (0, 0)].sum += r.level; sums[a]!.count += 1 } }
        return sums.compactMap { id, s in
            let others = rated.count - s.count
            guard s.count > 2, others > 2 else { return nil }
            return (id: id, change: s.sum / Double(s.count) - (total - s.sum) / Double(others))
        }
        .sorted { ($1.change, $0.id) < ($0.change, $1.id) }
    }

    struct Pair: Identifiable, Sendable {
        let a: String, b: String, count: Int
        var id: [String] { [a, b] }
    }

    /// Activities logged in the same entry at least twice, most first.
    var pairs: [Pair] {
        var counts: [[String]: Int] = [:]
        for e in entries {
            let acts = Set(e.activities).sorted()
            for i in acts.indices { for j in acts.indices where j > i { counts[[acts[i], acts[j]], default: 0] += 1 } }
        }
        return counts.filter { $0.value > 1 }.map { Pair(a: $0.key[0], b: $0.key[1], count: $0.value) }
            .sorted { ($1.count, $0.a, $0.b) < ($0.count, $1.a, $1.b) }
    }

    /// 100 when every logged day had the same mood, 0 when each one jumped from end to end of the scale.
    var stability: Int? {
        let v = days.sorted { $0.key < $1.key }.map(\.value)
        guard v.count > 2, let jump = Self.mean(zip(v, v.dropFirst()).map { abs($0 - $1) }) else { return nil }
        return Int((100 * (1 - jump / 4)).rounded())
    }

    /// Days in a row with an entry: now, and the longest ever. Today not being logged yet doesn't end the streak.
    static func streaks(_ days: Set<String>, today: String) -> (now: Int, longest: Int) {
        var longest = 0, run = 0, last: String?
        for d in days.sorted() {
            run = last.map { Day.add(1, to: $0) == d } == true ? run + 1 : 1
            longest = max(longest, run)
            last = d
        }
        return (last.map { $0 >= Day.add(-1, to: today) } == true ? run : 0, longest)
    }
}

// MARK: Spreadsheets

/// The columns of Daylio's own CSV export, so one reader takes both its files and ours.
nonisolated func csv(_ data: MoodData) -> String {
    let moods = Dictionary(data.moods.map { ($0.id, $0.name) }) { $1 }, acts = Dictionary(data.activities.map { ($0.id, $0.name) }) { $1 }
    let english = Date.FormatStyle(locale: Locale(identifier: "en_US"), calendar: Calendar(identifier: .gregorian))
    let quote = { (s: String) in "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
    let rows = data.entries.map { e in
        let d = Day.date(e.day)
        return [e.day, d.formatted(english.month(.wide).day()), d.formatted(english.weekday(.wide)), e.time, quote(moods[e.mood] ?? ""),
                quote(e.activities.compactMap { acts[$0]?.replacingOccurrences(of: "|", with: "/") }.joined(separator: " | ")), quote(""), quote(e.note)]
            .joined(separator: ",")
    }
    return (["full_date,date,weekday,time,mood,activities,note_title,note"] + rows).joined(separator: "\n") + "\n"
}

/// The rows of a CSV file. Quoted cells may hold commas, line breaks and doubled quotes.
nonisolated func csvRows(_ text: String) -> [[String]] {
    var rows: [[String]] = [], row: [String] = [], cell = String.UnicodeScalarView(), quoted = false, wasQuote = false
    func endCell() { row.append(String(cell)); cell = .init() }
    func endRow() { endCell(); if row != [""] { rows.append(row) }; row = [] }
    for c in text.unicodeScalars where c != "\u{FEFF}" {     // scalars, since Swift takes "\r\n" for one character
        if quoted {
            if c == "\"" { quoted = false; wasQuote = true } else { cell.append(c) }
            continue
        }
        switch c {
        case "\"": if wasQuote { cell.append(c) }; quoted = true     // a doubled quote inside a quoted cell
        case ",": endCell()
        case "\n": endRow()
        case "\r": break
        default: cell.append(c)
        }
        wasQuote = false
    }
    if !cell.isEmpty || !row.isEmpty { endRow() }
    return rows
}

/// What a CSV from Daylio, or from this app, adds to `data`: only entries that aren't there yet, and the moods and
/// activities they need.
nonisolated struct CSVImport: Sendable {
    var found = MoodData.empty
    var newMoods: [String] = []
    var skipped = 0             // rows without a day, time or mood

    /// Daylio's own five moods. Any other name says nothing about how good it is.
    private static let daylio = ["rad": 5, "good": 4, "meh": 3, "bad": 2, "awful": 1]

    init(_ text: String, into data: MoodData) throws {
        let rows = csvRows(text)
        let head = (rows.first ?? []).map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        guard ["full_date", "time", "mood"].allSatisfy(head.contains) else {
            throw Unreadable(errorDescription: "This file isn't a \(appName) export or a CSV from Daylio.")
        }
        let key = { (s: String) in s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        var moods = Dictionary(data.moods.map { (key($0.name), $0.id) }) { a, _ in a }
        var acts = Dictionary(data.activities.map { (key($0.name), $0.id) }) { a, _ in a }
        var seen = Set(data.entries.map { [$0.day, $0.time, $0.mood, $0.note] })
        for row in rows.dropFirst() {
            let cell = { (name: String) in
                head.firstIndex(of: name).flatMap { row.indices.contains($0) ? row[$0].trimmingCharacters(in: .whitespacesAndNewlines) : nil } ?? ""
            }
            let day = cell("full_date"), mood = cell("mood")
            guard Day.isValid(day), let time = Self.time(cell("time")), !mood.isEmpty else { skipped += 1; continue }
            if moods[key(mood)] == nil {
                let level = Self.daylio[key(mood)]
                if let level, let own = data.moods.first(where: { $0.level == level && !$0.archived }) {
                    moods[key(mood)] = own.id
                } else {
                    let new = Mood(name: mood, level: level ?? 3, face: .flat)
                    found.moods.append(new)
                    moods[key(mood)] = new.id
                    if level == nil { newMoods.append(mood) }
                }
            }
            var e = Entry(day: day, time: time, mood: moods[key(mood)]!)
            e.note = [cell("note_title"), cell("note"), cell("scales")].map(Self.plain).filter { !$0.isEmpty }.joined(separator: "\n")
            for name in cell("activities").components(separatedBy: "|").map({ $0.trimmingCharacters(in: .whitespaces) }) where !name.isEmpty {
                if acts[key(name)] == nil {
                    let new = Activity(name: name, icon: "tag", group: "imported")
                    found.activities.append(new)
                    acts[key(name)] = new.id
                }
                let id = acts[key(name)]!
                if !e.activities.contains(id) { e.activities.append(id) }
            }
            if seen.insert([e.day, e.time, e.mood, e.note]).inserted { found.entries.append(e) }     // loading a file twice adds nothing
        }
        if !found.activities.isEmpty { found.groups = [ActivityGroup(id: "imported", name: "Imported")] }
    }

    /// "10:04", "10:04 PM" and "10:04 p.m." as "22:04".
    static func time(_ s: String) -> String? {
        guard let m = s.lowercased().firstMatch(of: #/^(\d{1,2})[:.](\d{2})\s*([ap])?/#), var h = Int(m.1), let min = Int(m.2) else { return nil }
        if let half = m.3 { h = h % 12 + (half == "p" ? 12 : 0) }
        return h < 24 && min < 60 ? String(format: "%02d:%02d", h, min) : nil
    }

    /// Daylio writes a note's line breaks and bold text as HTML.
    static func plain(_ s: String) -> String {
        var t = s.replacingOccurrences(of: #"(?i)<br\s*/?>|</(p|div|li)>"#, with: "\n", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)</?(b|i|u|s|strong|em|p|div|span|ul|ol|li|font|h[1-6])(\s[^>]*)?>"#, with: "", options: .regularExpression)
        for (code, char) in [("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&amp;", "&")] {
            t = t.replacingOccurrences(of: code, with: char)
        }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
