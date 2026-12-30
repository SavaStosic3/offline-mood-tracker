// Checks the app's logic on the Mac. From the folder that holds MoodLog.xcodeproj:
//   swiftc -o "$TMPDIR/moodlog-check" MoodLog/Logic.swift MoodLog/Files.swift MoodLog/Themes.swift MoodLog/Icons.swift scripts/check/main.swift && "$TMPDIR/moodlog-check"
import AppKit

func near(_ a: Double?, _ b: Double) -> Bool { a.map { abs($0 - b) < 0.001 } ?? false }

// Days and times.
assert(Day.add(14, to: "2026-12-18") == "2027-01-01" && Day.add(1, .month, to: "2026-01-31") == "2026-02-28")
assert(Day.between("2026-12-22", "2027-01-01") == 10 && Day.between("2026-12-22", "2026-12-20") == -2)
assert(Day.isValid("2028-02-29") && !Day.isValid("2026-02-29") && !Day.isValid("2026-13-01") && !Day.isValid("../../etc"))
assert(Day.isValid(time: "23:59") && !Day.isValid(time: "24:00") && !Day.isValid(time: "9:00"))
assert(Day.string(Day.date("2026-12-22", time: "00:05")) == "2026-12-22" && Day.time(Day.date("2026-12-22", time: "00:05")) == "00:05")

// Ranges.
let w = Span.week.range("2026-12-22")
assert(Day.weekday(w.lowerBound) == Day.calendar.firstWeekday && Day.between(w.lowerBound, w.upperBound) == 6 && w.contains("2026-12-22"))
assert(Span.month.range("2028-02-10") == "2028-02-01"..."2028-02-29" && Span.year.range("2026-12-22") == "2026-01-01"..."2026-12-31")
assert(Span.month.step(-1, from: "2026-03-31") == "2026-02-01" && Span.year.step(1, from: "2028-02-29") == "2029-01-01")
assert(Span.all.range("2026-12-22", first: "2024-05-01") == "2024-05-01"..."2026-12-22" && Span.all.range("2026-12-22") == "2026-12-22"..."2026-12-22")

// Important days.
let birthday = ImportantDay(name: "Birthday", icon: "gift", day: "1990-03-05", yearly: true)
assert(birthday.next(from: "2026-12-22") == "2027-03-05" && birthday.next(from: "2026-03-05") == "2026-03-05" && birthday.years(to: "2027-03-05") == 37)
assert(birthday.falls(on: "2026-03-05") && !birthday.falls(on: "2026-03-06") && !birthday.falls(on: "1989-03-05"))
let leap = ImportantDay(name: "Leap", icon: "star", day: "2024-02-29", yearly: true)
assert(leap.next(from: "2026-02-01") == "2026-02-28" && leap.next(from: "2028-01-01") == "2028-02-29" && leap.falls(on: "2027-02-28"))
let trip = ImportantDay(name: "Trip", icon: "airplane", day: "2026-06-01")
let soon = ImportantDay(name: "Move", icon: "house", day: "2026-12-24")
assert(trip.next(from: "2026-12-22") == "2026-06-01" && !trip.falls(on: "2027-06-01"))
assert(ImportantDay.sorted([trip, birthday, soon], today: "2026-12-22").map(\.name) == ["Move", "Birthday", "Trip"])
assert(["2026-12-22", "2026-12-23", "2026-12-21", "2027-01-01", "2026-12-12"].map { ImportantDay.distance("2026-12-22", $0) }
       == ["Today", "Tomorrow", "Yesterday", "In 10 days", "10 days ago"])

// Stats. The 20th has two entries, and counts as one day.
func e(_ day: String, _ time: String, _ mood: String, _ acts: [String] = []) -> Entry { Entry(day: day, time: time, mood: mood, activities: acts) }
let log = [e("2026-12-20", "09:00", "great", ["walk", "friends"]), e("2026-12-20", "21:00", "good", ["walk"]),
           e("2026-12-21", "13:00", "awful", ["work"]), e("2026-12-22", "18:00", "good", ["walk", "friends"]),
           e("2026-12-23", "02:00", "bad", ["work"]), e("2026-12-24", "08:00", "okay", ["work"])]
let s = Summary(log, moods: Mood.starters)
assert(near(s.days["2026-12-20"], 4.5) && near(s.average, (4.5 + 1 + 4 + 2 + 3) / 5))
assert(near(s.byWeekday[1], 4.5) && s.byWeekday[6] == nil && near(s.byPart[.morning], 4) && near(s.byPart[.night], 3) && near(s.byMonth["2026-12"], 2.9))
assert(s.moodCounts == ["great": 1, "good": 2, "awful": 1, "bad": 1, "okay": 1] && s.levelCounts[4] == 2)
assert(s.activityCounts.map(\.id) == ["walk", "work", "friends"] && s.activityCounts[0].count == 3)
assert(s.effects().map(\.id) == ["walk", "work"] && near(s.effects()[0].change, 13 / 3 - 2) && near(s.effects()[1].change, 2 - 13 / 3), "friends has only two entries")
assert(s.pairs.count == 1 && s.pairs[0].a == "friends" && s.pairs[0].b == "walk" && s.pairs[0].count == 2)
assert(s.stability == 41, "jumps of 3.5, 3, 2 and 1 average 2.375 out of 4")
let nothing = Summary([], moods: Mood.starters)
assert(nothing.average == nil && nothing.stability == nil && nothing.effects().isEmpty && nothing.pairs.isEmpty)
assert(Summary([e("2026-12-20", "09:00", "gone")], moods: Mood.starters).average == nil, "a mood that isn't in the list counts for nothing")

let run: Set = ["2026-12-01", "2026-12-02", "2026-12-03", "2026-12-20", "2026-12-21"]
assert(Summary.streaks(run, today: "2026-12-21") == (2, 3) && Summary.streaks(run, today: "2026-12-22") == (2, 3))
assert(Summary.streaks(run, today: "2026-12-23") == (0, 3) && Summary.streaks([], today: "2026-12-23") == (0, 0))

// After midnight, a new entry ends the day before. From 4 in the morning it starts the new one.
let late = Day.date("2026-12-23", time: "01:20"), early = Day.date("2026-12-23", time: "04:00")
assert(Day.current(late) == "2026-12-22" && Day.current(early) == "2026-12-23" && Day.current(Day.date("2026-12-22", time: "23:59")) == "2026-12-22")
assert([Entry.now(late), .now(on: "2026-12-23", late), .now(early)].map { [$0.day, $0.time] } == [["2026-12-22", "23:59"], ["2026-12-23", "01:20"], ["2026-12-23", "04:00"]])
assert(Summary.streaks(["2026-12-21", "2026-12-22", "2026-12-23"], today: Day.current(late)).now == 3, "logged for the new day already")

// Reminders come back every week. A logged day is left out, and one after midnight is about the day before. The 22nd is a Tuesday.
func plan(_ r: Reminder, _ logged: Set<String>, _ time: String) -> [String] {
    r.notices(logged: logged, now: Day.date("2026-12-22", time: time)).map { "\($0.weekday) \($0.date.suffix(2))" + ($0.weekly ? "" : " once") }
}
let daily = Reminder(minutes: 20 * 60 + 30)
assert(plan(daily, [], "12:00") == ["1 27", "2 28", "3 22", "4 23", "5 24", "6 25", "7 26"], "today's is still to come")
assert(plan(daily, ["2026-12-22"], "12:00")[2] == "3 29 once" && plan(daily, ["2026-12-22"], "21:00")[2] == "3 29", "logged, then passed")
assert(plan(Reminder(minutes: 30, days: [3, 4]), ["2026-12-22"], "22:00") == ["3 29", "4 30 once"], "half past midnight on the 23rd is about the 22nd")
assert(plan(Reminder(days: [3], skip: false), ["2026-12-22"], "12:00") == ["3 22"] && plan(Reminder(on: false), [], "12:00").isEmpty)
assert(Reminder.most * 7 <= 64 && Set(Day.week) == Set(1...7) && Day.week[0] == Day.calendar.firstWeekday)
assert([daily, Reminder(days: [2, 3, 4, 5, 6])].map(\.when) == ["Every day", "Monday to Friday"] && Reminder(days: [1]).when == Day.calendar.shortStandaloneWeekdaySymbols[0])
assert([daily, Reminder(minutes: 480), Reminder(text: "Write!")].map(\.title) == ["How was your day?", "How are you?", "Write!"])

// Search takes every word, wherever it is, whatever its capitals and accents.
var diary = MoodData()
diary.entries = [Entry(day: "2026-12-22", time: "09:00", mood: "good", activities: ["starter:walk"], note: "Café by the river"),
                 Entry(day: "2026-12-21", time: "09:00", mood: "bad", activities: ["starter:work"], note: "Long day")]
assert(["cafe", "RIVER good", "walk cafe"].allSatisfy { search($0, in: diary).map(\.day) == ["2026-12-22"] })
assert(search("day", in: diary).count == 1 && search("walk day", in: diary).isEmpty && search("  ", in: diary).isEmpty && search("starter", in: diary).isEmpty)

// What the widgets get: a single entry's own mood, the average of several, and no notes or activities.
diary.moods.append(Mood(id: "proud", name: "Proud", level: 5, face: .wink))
diary.entries = [Entry(day: "2026-12-22", time: "21:00", mood: "proud", activities: ["starter:walk"], note: "secret"), Entry(day: "2026-12-21", time: "20:00", mood: "good", note: "secret"),
                 Entry(day: "2026-12-21", time: "09:00", mood: "awful"), Entry(day: "2026-01-02", time: "09:00", mood: "bad")]
let glance = Glance(diary, moods: diary.moods.sorted { $0.level > $1.level }, theme: "rose", faces: "soft", today: "2026-12-22")
assert(glance.days == ["2026-12-22": 5, "2026-12-21": 2.5, "2026-01-02": 2] && glance.recent.mapValues(\.id) == ["2026-12-22": "proud", "2026-12-21": "okay"])
assert(glance.last?.mood.id == "proud" && glance.moods.map(\.level) == [5, 4, 3, 2, 1])
let shared = String(decoding: try JSONEncoder().encode(glance), as: UTF8.self)
let read = try JSONDecoder().decode(Glance.self, from: Data(shared.utf8))
assert(!shared.contains("secret") && !shared.contains("walk") && read == glance)
assert(Glance.link("new", mood: "a b&c").absoluteString == "moodlog://new?mood=a%20b%26c")
assert([1, 1.4, 2.5, 4.6, 9].map { Mood.near($0).level } == [1, 1, 3, 5, 5])

// Starters: every id is its own, and every activity has a group.
assert(Set(Activity.starters.map(\.id)).count == Activity.starters.count && Set(Activity.starters.map(\.group)) == Set(ActivityGroup.starters.map(\.id)))

// CSV text.
assert(csvRows("a,\"b, \"\"c\"\"\nd\",\r\n\r\n,x") == [["a", "b, \"c\"\nd", ""], ["", "x"]])
assert(csvRows("\u{FEFF}full_date,mood\n") == [["full_date", "mood"]])

// Daylio's export: old and new columns, both clocks, HTML notes, its own five moods and made-up ones.
let daylio = """
full_date,date,weekday,time,mood,activities,scales,note_title,note
2026-04-12,April 12,Sunday,10:03 PM,rad,"walk | Board games | ","Sleep Quality: 8/10 points","A title","One<br>two &amp; <b>three</b> <3"
2026-04-12,April 12,Sunday,12:00\u{202F}am,meh,"","","",""
2026-04-11,April 11,Saturday,14:03,vaguely ok,"board games","","",""
2026-04-11,April 11,Saturday,14:03,vaguely ok,"board games","","",""
2026-02-30,February 30,Monday,14:03,good,"","","",""
2026-04-10,April 10,Friday,noon,good,"","","",""
"""
var data = MoodData()
let i = try CSVImport(daylio, into: data)
assert(i.found.entries.count == 3 && i.skipped == 2 && i.newMoods == ["vaguely ok"] && i.found.moods.map(\.level) == [3])
let first = i.found.entries[0]
assert(first.time == "22:03" && first.mood == "great" && first.note == "A title\nOne\ntwo & three <3\nSleep Quality: 8/10 points")
assert(i.found.activities.map(\.name) == ["Board games"] && first.activities == ["starter:walk", i.found.activities[0].id])
assert(i.found.entries[1].time == "00:00" && i.found.entries[1].mood == "okay" && i.found.entries[2].activities == [i.found.activities[0].id])
data.merge(i.found)
assert(data.entries.count == 3 && data.entries[0].id == first.id && data.groups.last?.name == "Imported" && data.moods.count == 6)
let again = try CSVImport(daylio, into: data)
assert(again.found.entries.isEmpty, "loading it twice adds nothing")
for bad in ["", "hello", "name,age\nx,1"] { assert((try? CSVImport(bad, into: data)) == nil) }

// Our own CSV reads back the same.
let ours = try CSVImport(csv(data), into: MoodData())
assert(ours.skipped == 0 && ours.found.entries.map { [$0.day, $0.time, $0.note] } == data.entries.map { [$0.day, $0.time, $0.note] })
assert(csv(data).contains("2026-04-12,April 12,Sunday,22:03,\"Great\",\"Walk | Board games\",\"\","))

// The sample diary the README points to.
let sample = try CSVImport(String(contentsOfFile: "docs/sample.csv", encoding: .utf8), into: MoodData())
assert(sample.found.entries.count > 100 && sample.skipped == 0 && sample.found.moods.isEmpty && sample.found.activities.isEmpty)

// Exports.
data.important = [birthday]
let json = try JSONEncoder().encode(data)
let back = try MoodData.export(json)
assert(back == data)
var other = MoodData()
other.moods[0].name = "Fantastic"
other.merge(back)
assert(other.entries == data.entries && other.moods[0].name == "Great" && other.activities.count == data.activities.count && other.important == [birthday])
var fewer = data                // a deleted starter and a new group order survive moving to a new phone
fewer.activities.removeAll { $0.id == "starter:friends" }
fewer.groups.reverse()
var fresh = MoodData()
fresh.merge(fewer, whole: true)
assert(fewer.activities.count == data.activities.count - 1 && fresh == fewer)
var daylioOnly = MoodData()
daylioOnly.merge(i.found)
assert(daylioOnly.moods.count == 6 && daylioOnly.groups.count > 1, "a CSV never replaces the starters")
let text = String(decoding: json, as: UTF8.self)
for (from, to) in [("2026-04-12", "2026-04-32"), ("22:03", "22:63"), ("\"version\":1", "\"version\":2"), ("\"moods\"", "\"mods\"")] {
    assert((try? MoodData.export(Data(text.replacingOccurrences(of: from, with: to).utf8))) == nil, "\(to) is refused")
}
assert((try? MoodData.export(Data("{}".utf8))) == nil)

// Files: what's saved comes back, and a damaged list is set aside without hiding an entry.
let folder = FileManager.default.temporaryDirectory.appending(path: "moodlog-check-\(UUID().uuidString)")
defer { try? FileManager.default.removeItem(at: folder) }
let files = Files(folder: folder)
let none = try files.load()
assert(none.data == MoodData() && none.damaged.isEmpty)
try files.save(data.moods, "moods")
try files.save(data.groups, "groups")
try files.save(data.activities, "activities")
try files.save(data.important, "important")
try files.save(data.entries, "log-2026-04")
let saved = try files.load()
assert(saved.data == data)
try Data("oops".utf8).write(to: folder.appending(path: "moods.json"))
try Data("oops".utf8).write(to: folder.appending(path: "activities.json"))
let hurt = try files.load()
assert(Set(hurt.damaged) == ["moods", "activities"] && hurt.data.entries == data.entries)
assert(hurt.data.entries.allSatisfy { e in hurt.data.moods.contains { $0.id == e.mood } } && hurt.data.moods.contains { $0.name == "Unknown mood" })
let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
assert(names.count { $0.contains("damaged") } == 2)
var shelved = MoodData()
for i in shelved.moods.indices { shelved.moods[i].archived = true }
shelved.repair()
assert(!shelved.moods[0].archived, "there's always a mood to pick")

// A file that can't be opened, as when the iPhone is locked, is left alone.
let month = folder.appending(path: "log-2026-04.json")
try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: month.path)
assert((try? files.load()) == nil && FileManager.default.fileExists(atPath: month.path))
try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: month.path)
let reopened = try files.load()
assert(reopened.data.entries == data.entries)

// Photos. They're made smaller, and an entry from before there were any still loads.
let icon = try Data(contentsOf: URL(filePath: "MoodLog/Assets.xcassets/AppIcon.appiconset/icon.png")), photo = kept(icon)!
assert(shrunk(photo, to: 300).map { max($0.width, $0.height) } == 300 && photo.starts(with: [0xFF, 0xD8]) && kept(Data("no".utf8)) == nil)
let before = #"{"id":"1","day":"2026-12-22","time":"09:00","mood":"good","activities":[],"note":""}"#
let plain = try JSONDecoder().decode(Entry.self, from: Data(before.utf8))
assert(plain.photos.isEmpty)

// An export with photos goes to a new phone whole, whether the app or a computer zipped it.
let ids = [UUID().uuidString, UUID().uuidString]
for id in ids { try files.save(photo: photo, id) }
data.entries[0].photos = ids
data.entries[1].photos = [UUID().uuidString, "../moods"]       // one that's lost, and one that isn't a photo
let made = try files.export(data, name: "Export")
defer { try? FileManager.default.removeItem(at: made.deletingLastPathComponent()) }
let zipped = try Data(contentsOf: made), packed = Zip(zipped)!
assert(Zip.looksLike(zipped) && packed.names == Set(ids.map { $0 + ".jpg" } + ["diary.json"]) && packed.file(ids[0] + ".jpg") == photo && packed.file("moods.json") == nil)
let moved = try MoodData.export(packed.file("diary.json")!)
assert(moved.entries[0] == data.entries[0] && moved.entries[1].photos.count == 1)
let phone = Files(folder: folder.appending(path: "phone")), wanted = Set(moved.entries.flatMap(\.photos))
let without = try phone.unpack(wanted, from: nil), with = try phone.unpack(wanted, from: packed), copy = try Data(contentsOf: phone.photo(ids[1]))
assert(without.isEmpty && with == Set(ids) && copy == photo)
phone.delete(photos: [ids[0]])
let left = try phone.unpack(wanted, from: nil)
assert(left == [ids[1]])
let process = Process()         // as a computer zips them, here without making them smaller
process.executableURL = URL(filePath: "/usr/bin/zip")
process.arguments = ["-0qrj", folder.appending(path: "own.zip").path, folder.appending(path: "photos").path]
try process.run()
process.waitUntilExit()
let own = try Zip(Data(contentsOf: folder.appending(path: "own.zip")))!
assert(own.file(ids[1] + ".jpg") == photo)
for n in stride(from: 0, to: zipped.count, by: zipped.count / 200) { _ = Zip(zipped.prefix(n))?.file("diary.json") }     // cut short, it's refused and nothing crashes
var broken = zipped
for i in stride(from: zipped.count - 400, to: zipped.count, by: 1) { broken[i] = 0xFF; _ = Zip(broken)?.file("diary.json"); broken[i] = zipped[i] }
// Backups are exports too. The oldest go, but only those the app made there, and a file it didn't make is never replaced.
let shelf = folder.appending(path: "shelf"), noon = Day.date("2026-12-30")
try FileManager.default.createDirectory(at: shelf, withIntermediateDirectories: true)
for name in ["Mood Log backup 2025-01-01 12.00.zip", "Mood Log backup 2027-01-02 12.00.zip"] { try Data("mine".utf8).write(to: shelf.appending(path: name)) }
var kept3: [String] = []
for i in [0, 0, 1, 2, 7] { kept3 = try files.backUp(data, to: shelf, made: kept3, keep: 3, now: Day.date(Day.add(i, to: "2026-12-25"))) }
assert(kept3 == ["2026-12-26", "2026-12-27", "2027-01-01"].map { "Mood Log backup \($0) 12.00.zip" })
assert((try? files.backUp(data, to: shelf, made: kept3, keep: 3, now: Day.date("2027-01-02"))) == nil)
let onShelf = try FileManager.default.contentsOfDirectory(atPath: shelf.path), newest = try Data(contentsOf: shelf.appending(path: kept3[2]))
assert(Set(onShelf) == Set(kept3 + ["Mood Log backup 2025-01-01 12.00.zip", "Mood Log backup 2027-01-02 12.00.zip"]))
assert(Zip(newest)!.file(ids[0] + ".jpg") == photo && Zip(newest)!.file("diary.json").map { try! MoodData.export($0).entries.count } == data.entries.count)
var plan = Backup(every: .week, folder: Data())
assert(plan.isDue("2026-12-30") && !Backup(every: .week).isDue() && !Backup(folder: Data()).isDue())
plan.last = noon
assert(!plan.isDue("2026-12-30") && !plan.isDue("2027-01-05") && plan.isDue("2027-01-06") && plan.isDue("2026-12-01"))
plan.every = .day
assert(!plan.isDue("2026-12-30") && plan.isDue("2026-12-31"))
plan.changed = false
assert(!plan.isDue("2027-12-31"))
// It finds its folder again after a new name, and says so when it's deleted.
plan = Backup(every: .day)
try plan.use(shelf)
let renamed = folder.appending(path: "renamed")
try FileManager.default.moveItem(at: shelf, to: renamed)
try plan.run(data, files)
assert(plan.made.count == 1 && FileManager.default.fileExists(atPath: renamed.appending(path: plan.made[0]).path))
try FileManager.default.removeItem(at: renamed)
assert((try? plan.run(data, files)) == nil && plan.made.count == 1)

var later = data                // loading an older export keeps the photos added since
var older = MoodData.empty
older.entries = [data.entries[0]]
older.entries[0].photos = []
older.entries[0].note = "from the file"
later.merge(older)
assert(later.entries[0].photos == ids && later.entries[0].note == "from the file")

// The arrows on the entries page land on the newest day of a month, and pass over empty months.
let logged = ["2026-12-20", "2026-12-03", "2026-10-31", "2026-10-02", "2026-07-09"]
assert(nearestMonth("2026-11-20", in: logged, older: true) == "2026-10-31")
assert(nearestMonth("2026-08-09", in: logged, older: false) == "2026-10-31")
assert(nearestMonth("2026-12-31", in: logged, older: false) == "2026-12-20")
assert(nearestMonth("2026-06-09", in: logged, older: true) == nil && nearestMonth("2027-01-01", in: logged, older: false) == nil)

// Every theme can be read, in light and dark. 4.5 is the usual floor for text, and 3 for shapes.
assert(Theme.allCases.first == .sage)
for theme in Theme.allCases {
    for dark in [false, true] {
        let p = theme.palette(dark: dark), side = "\(theme) \(dark ? "dark" : "light")"
        for back in [p.page, p.card] {
            for text in [p.ink, p.sub, p.accent] { assert(Palette.contrast(text, back) >= 4.5, side) }
        }
        assert(Palette.contrast(p.onAccent, p.accent) >= 4.5 && Palette.contrast(p.track, 0xFFFFFF) >= 2, side)
        assert(p.moods.count == 5 && p.moods.allSatisfy { Palette.contrast($0.fill, $0.ink) >= 4.5 }, side)
        assert((1...5).allSatisfy { Palette.contrast(p.stroke($0), p.card) >= 3 }, side)
    }
}
// Fruit Stand's pages have colors of their own, with titles and buttons right on them.
for stall in Stall.allCases {
    for (page, p) in [(stall.colors.light, Theme.fruit.palette(dark: false)), (stall.colors.dark, Theme.fruit.palette(dark: true))] {
        for text in [p.ink, p.sub, p.accent] { assert(Palette.contrast(text, page) >= 4.5, "\(stall)") }
    }
}
assert(Theme.allCases.filter(\.bonus) == [.moon, .fruit] && Theme.fruit.name == "Fruit Stand" && Theme.sage.name == "Sage")
// Every icon exists, once, and the ones the app starts with can be picked.
let icons = iconGroups.flatMap(\.icons), symbols = Set(icons.map(\.symbol))
assert(icons.count == symbols.count && iconGroups.last?.icons.map(\.name).joined() == "ABCDEFGHIJKLMNOPQRSTUVWXYZ")
for i in icons { assert(!i.name.isEmpty && NSImage(systemSymbolName: i.symbol, accessibilityDescription: nil) != nil, i.symbol) }
assert(symbols.isSuperset(of: Activity.starters.map(\.icon) + ["star"]))
// Searching them: by any word or its start, all the words typed, the closest first.
assert(searchIcons("Gym").map(\.name) == ["Strength training", "Dumbbell"] && searchIcons(" café").first?.name == "Coffee")
assert(searchIcons("run").first?.name == "Run" && searchIcons("b").first?.symbol == "b.circle" && searchIcons("car").first?.name == "Car")
assert(searchIcons("phone call").map(\.symbol) == ["phone"] && searchIcons("animals").count == 5)
assert(searchIcons("").isEmpty && searchIcons(" - ").isEmpty && searchIcons("qqq").isEmpty)
// Widgets made before there were themes still load.
let unthemed = try JSONDecoder().decode(Glance.self, from: Data(#"{"moods":[],"days":{"2026-12-21":4},"recent":{},"highlight":"teal","faces":"soft"}"#.utf8))
assert(unthemed.theme == nil && unthemed.days.count == 1)

print("All checks passed.")
