import Foundation
import ImageIO
import UniformTypeIdentifiers

nonisolated struct Unreadable: LocalizedError {
    let errorDescription: String?
}

/// Everything in the app but the photos themselves. An export has this as JSON.
nonisolated struct MoodData: Codable, Equatable, Sendable {
    var version = 1
    var moods = Mood.starters
    var groups = ActivityGroup.starters
    var activities = Activity.starters
    var important: [ImportantDay] = []
    var entries: [Entry] = []           // newest first

    static let empty = MoodData(moods: [], groups: [], activities: [])

    /// Reads an export. It comes from outside the app, so its days and times are checked: they name files and drive the calendar.
    static func export(_ json: Data) throws -> MoodData {
        struct Header: Decodable { let version: Int }
        guard let v = try? JSONDecoder().decode(Header.self, from: json).version else {
            throw Unreadable(errorDescription: "This file isn't a \(appName) export or a CSV from Daylio.")
        }
        guard v == 1 else { throw Unreadable(errorDescription: "This export is from a newer version of \(appName). Update the app, then try again.") }
        guard var d = try? JSONDecoder().decode(MoodData.self, from: json) else {
            throw Unreadable(errorDescription: "This export is damaged, so nothing was loaded.")
        }
        guard d.entries.allSatisfy({ Day.isValid($0.day) && Day.isValid(time: $0.time) }), d.important.allSatisfy({ Day.isValid($0.day) }) else {
            throw Unreadable(errorDescription: "This export has a day or time that isn't real, so nothing was loaded.")
        }
        for i in d.entries.indices { d.entries[i].photos.removeAll { UUID(uuidString: $0) == nil } }      // these name files too
        d.repair()
        return d
    }

    /// Adds a file to what's here. The same item in both takes the file's version; nothing else is removed.
    /// A whole export loaded into an untouched app becomes what's here, so the lists keep their order and deleted starters stay deleted.
    mutating func merge(_ b: MoodData, whole: Bool = false) {
        if whole && self == MoodData() {
            self = b
            entries.sort(by: Entry.newestFirst)
            return repair()
        }
        func add<T: Identifiable>(_ new: [T], to old: inout [T]) {
            var at = Dictionary(old.enumerated().map { ($1.id, $0) }) { $1 }
            for x in new {
                if let i = at[x.id] { old[i] = x } else { at[x.id] = old.count; old.append(x) }
            }
        }
        add(b.moods, to: &moods)
        add(b.groups, to: &groups)
        add(b.activities, to: &activities)
        add(b.important, to: &important)
        let photos = Dictionary(entries.map { ($0.id, $0.photos) }) { $1 }
        add(b.entries.map { e in        // an older export doesn't take away photos added since
            var e = e
            e.photos += (photos[e.id] ?? []).filter { !e.photos.contains($0) }
            return e
        }, to: &entries)
        entries.sort(by: Entry.newestFirst)
        repair()
    }

    /// Fills in whatever entries point to that the lists lack, so a lost or damaged list never hides an entry.
    mutating func repair() {
        for i in moods.indices { moods[i].level = min(max(moods[i].level, 1), 5) }
        let moodIDs = Set(moods.map(\.id)), actIDs = Set(activities.map(\.id))
        moods += Set(entries.map(\.mood)).subtracting(moodIDs).sorted().map { id in
            Mood.starters.first { $0.id == id } ?? Mood(id: id, name: "Unknown mood", level: 3, face: .flat)
        }
        activities += Set(entries.flatMap(\.activities)).subtracting(actIDs).sorted().map { id in
            Activity.starters.first { $0.id == id } ?? Activity(id: id, name: "Unknown activity", icon: "questionmark", group: "other")
        }
        groups += Set(activities.map(\.group)).subtracting(groups.map(\.id)).sorted().map { id in
            ActivityGroup.starters.first { $0.id == id } ?? ActivityGroup(id: id, name: "Other")
        }
        if moods.isEmpty { moods = Mood.starters }
        if moods.allSatisfy(\.archived) { for i in moods.indices { moods[i].archived = false } }     // there must be one to pick
    }
}

/// What the widgets show, in the one folder they share with the app. Moods and dates only: notes and activities stay in the app.
nonisolated struct Glance: Codable, Equatable, Sendable {
    struct Last: Codable, Equatable, Sendable { let mood: Mood, day: String, time: String }

    var moods = Mood.starters               // the ones to pick from, best first
    var days: [String: Double] = [:]        // the average level of each logged day
    var recent: [String: Mood] = [:]        // how to draw the days of the last six weeks
    var last: Last?                         // the newest entry
    var theme: String?                      // missing in a file from before there were any
    var faces = ""

    init() {}

    /// `moods` are the ones offered in the app. Five fit, so with more it's the first of each level.
    init(_ data: MoodData, moods: [Mood], theme: String, faces: String, today: String = Day.current()) {
        let all = Dictionary(data.moods.map { ($0.id, $0) }) { $1 }, from = Day.add(-42, to: today)
        self.moods = moods.count <= 5 ? moods : moods.enumerated().filter { i, m in i == 0 || moods[i - 1].level != m.level }.map(\.element)
        days = Summary(data.entries, moods: data.moods).days
        for (day, entries) in Dictionary(grouping: data.entries.prefix { $0.day >= from }, by: \.day) {
            recent[day] = entries.count == 1 ? all[entries[0].mood] : days[day].map(Mood.near)
        }
        last = data.entries.first.flatMap { e in all[e.mood].map { Last(mood: $0, day: e.day, time: e.time) } }
        (self.theme, self.faces) = (theme, faces)
    }

    /// Made-up days, for the widget gallery.
    static func sample(today: String = Day.current()) -> Glance {
        var g = Glance()
        for (i, c) in String(repeating: "4543543-4554234531445-343524", count: 14).enumerated() {
            guard let level = Double(String(c)) else { continue }
            g.days[Day.add(-i, to: today)] = level
            if i < 42 { g.recent[Day.add(-i, to: today)] = .near(level) }
        }
        g.last = Last(mood: .near(4), day: today, time: "09:40")
        return g
    }

    // MARK: The shared file

    /// Nil when the app was signed without the shared folder.
    private static var url: URL? {
        let app = (Bundle.main.bundleIdentifier ?? "").replacingOccurrences(of: ".widgets", with: "")
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group." + app)?.appending(path: "widgets.json")
    }

    static func load() -> Glance { url.flatMap { try? JSONDecoder().decode(Glance.self, from: Data(contentsOf: $0)) } ?? Glance() }

    /// Readable while the iPhone is locked, unlike the diary itself: the Lock Screen has widgets too.
    func save() throws {
        guard let url = Self.url else { return }
        try JSONEncoder().encode(self).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// Where a tap goes: a tab, or "new" for a new entry.
    static func link(_ page: String, mood: String? = nil) -> URL {
        var u = URLComponents()
        (u.scheme, u.host) = ("moodlog", page)
        if let mood { u.queryItems = [URLQueryItem(name: "mood", value: mood)] }
        return u.url!
    }
}

/// The data as JSON files in one folder: one for each list, and one for each month of entries, so logging a mood
/// rewrites only that month.
nonisolated struct Files: Sendable {
    let folder: URL

    static func month(_ e: Entry) -> String { "log-" + e.day.prefix(7) }

    /// Everything saved, and the names of files that are damaged. Those are set aside under a new name, never overwritten.
    /// Fails if a file can't be opened at all, as when the iPhone is locked.
    // ponytail: reads every entry at launch; load older months on demand if years of them make it slow.
    func load() throws -> (data: MoodData, damaged: [String]) {
        var d = MoodData(), damaged: [String] = []
        func read<T: Decodable>(_ name: String, _ type: T.Type) throws -> T? {
            let url = url(name)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            let data = try Data(contentsOf: url)
            if let v = try? JSONDecoder().decode(T.self, from: data) { return v }
            damaged.append(name)
            try? FileManager.default.moveItem(at: url, to: folder.appending(path: "\(name).damaged-\(UUID().uuidString)"))
            return nil
        }
        d.moods = try read("moods", [Mood].self) ?? d.moods
        d.groups = try read("groups", [ActivityGroup].self) ?? d.groups
        d.activities = try read("activities", [Activity].self) ?? d.activities
        d.important = try read("important", [ImportantDay].self) ?? []
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for n in names.sorted() where n.hasPrefix("log-") && n.hasSuffix(".json") {
            d.entries += try read(String(n.dropLast(5)), [Entry].self) ?? []
        }
        d.entries.sort(by: Entry.newestFirst)
        d.repair()
        return (d, damaged)
    }

    func save(_ value: some Encodable, _ name: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: url(name), options: [.atomic, .completeFileProtectionUnlessOpen])
    }

    private func url(_ name: String) -> URL { folder.appending(path: name + ".json") }

    // MARK: Photos: each a JPEG, named by what its entry has for it

    func photo(_ id: String) -> URL { folder.appending(path: "photos/\(id).jpg") }
    private func has(_ id: String) -> Bool { FileManager.default.fileExists(atPath: photo(id).path) }

    func save(photo: Data, _ id: String) throws {
        try FileManager.default.createDirectory(at: folder.appending(path: "photos"), withIntermediateDirectories: true)
        try photo.write(to: self.photo(id), options: [.atomic, .completeFileProtectionUnlessOpen])
    }

    func delete(photos ids: Set<String>) { for id in ids { try? FileManager.default.removeItem(at: photo(id)) } }

    /// Puts photos from an export here. All of them, or none if one can't be saved. Returns those of `ids` that are here now:
    /// the JSON file of an export, loaded by itself, only has their names.
    func unpack(_ ids: Set<String>, from zip: Zip?) throws -> Set<String> {
        var new: Set<String> = []
        do {
            for id in ids where !has(id) {
                try autoreleasepool {
                    guard let photo = zip?.file(id + ".jpg") else { return }
                    try save(photo: photo, id)
                    new.insert(id)
                }
            }
        } catch {
            delete(photos: new)
            throw error
        }
        return ids.filter(has)
    }

    /// Holds the last export while it's being shared. Emptied when the app starts.
    static let exports = FileManager.default.temporaryDirectory.appending(path: "export")

    /// Everything as one zip: `diary.json` and a folder of photos. `place` is emptied first.
    func export(_ d: MoodData, name: String, in place: URL = Self.exports) throws -> URL {
        let fm = FileManager.default, inside = place.appending(path: name)
        let photos = Set(d.entries.flatMap(\.photos)).filter(has)
        try? fm.removeItem(at: place)
        try fm.createDirectory(at: inside.appending(path: "photos"), withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: inside) }
        try JSONEncoder().encode(d).write(to: inside.appending(path: "diary.json"))
        for id in photos { try fm.copyItem(at: photo(id), to: inside.appending(path: "photos/\(id).jpg")) }      // takes no space: iOS shares the bytes
        let made = place.appending(path: name + ".zip")
        var problem: NSError?, result: Result<Void, Error> = .success(())
        NSFileCoordinator().coordinate(readingItemAt: inside, options: .forUploading, error: &problem) { zip in     // iOS's own way to zip a folder
            result = Result { try fm.moveItem(at: zip, to: made) }
        }
        if let problem { throw problem }
        try result.get()
        guard let zip = Zip(try Data(contentsOf: made, options: .alwaysMapped)), zip.names.isSuperset(of: photos.map { $0 + ".jpg" } + ["diary.json"]) else {
            throw Unreadable(errorDescription: "The export couldn't be made.")
        }
        return made
    }

    /// Saves an export in `folder` and deletes the oldest of the ones in `made`, so that `keep` are left. Returns the new `made`.
    func backUp(_ d: MoodData, to folder: URL, made: [String], keep: Int, now: Date = .now) throws -> [String] {
        let fm = FileManager.default, place = fm.temporaryDirectory.appending(path: "backup")        // not where a shared export may still be
        let name = "\(appName) backup \(Day.string(now)) \(Day.time(now).replacingOccurrences(of: ":", with: ".")).zip"
        defer { try? fm.removeItem(at: place) }
        let zip = try export(d, name: String(name.dropLast(4)), in: place)
        /// Lets iCloud Drive and other apps finish with the file first.
        func change(_ name: String, _ options: NSFileCoordinator.WritingOptions, _ change: (URL) throws -> Void) throws {
            var problem: NSError?, result: Result<Void, Error> = .success(())
            NSFileCoordinator().coordinate(writingItemAt: folder.appending(path: name), options: options, error: &problem) { url in result = Result { try change(url) } }
            if let problem { throw problem }
            try result.get()
        }
        try change(name, .forReplacing) { url in
            if made.contains(name) { try fm.removeItem(at: url) }       // a second one in the same minute
            try fm.copyItem(at: zip, to: url)
        }
        let all = made.filter { $0 != name } + [name]
        for old in all.dropLast(keep) { try? change(old, .forDeleting) { try fm.removeItem(at: $0) } }
        return all.suffix(keep)
    }
}

/// Exports that are made by themselves, in a folder you pick. This stays with the iPhone's settings, so an export doesn't have it.
nonisolated struct Backup: Codable, Equatable, Sendable {
    enum Every: String, Codable, CaseIterable {
        case off, day, week, month
        var name: String { self == .off ? "Off" : "Every \(rawValue)" }
        var days: Int { [.day: 1, .week: 7, .month: 30][self] ?? 0 }
    }

    var every = Every.off
    var keep = 5
    var folder: Data?           // a bookmark, which is iOS's permission to come back to it
    var folderName = ""
    var made: [String] = []     // the files made there, oldest first. No other file is ever deleted.
    var last: Date?
    var changed = true          // the diary, since then
    var problem: String?

    var failed: Bool { every != .off && problem != nil }

    /// Whether to make one now, given that nobody asked.
    func isDue(_ today: String = Day.string(.now)) -> Bool {
        guard every != .off, folder != nil, changed else { return false }
        guard let day = last.map(Day.string) else { return true }
        return day > today || Day.add(every.days, to: day) <= today        // a day that's still to come means the clock was wrong
    }

    /// Remembers a folder. The backups in the old one stay there.
    mutating func use(_ url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        folder = try url.bookmarkData()
        folderName = (try? url.resourceValues(forKeys: [.localizedNameKey]).localizedName) ?? url.lastPathComponent
        (made, last, problem) = ([], nil, nil)
    }

    /// Makes one. Keeps the folder's bookmark fresh, in case it was moved or renamed.
    mutating func run(_ data: MoodData, _ files: Files) throws {
        var stale = false
        guard let folder, let url = try? URL(resolvingBookmarkData: folder, bookmarkDataIsStale: &stale) else { throw Self.gone }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        // A deleted folder is still found, in Recently Deleted.
        guard (try? url.checkResourceIsReachable()) == true, !url.pathComponents.contains(".Trash") else { throw Self.gone }
        made = try files.backUp(data, to: url, made: made, keep: keep)
        if stale, let fresh = try? url.bookmarkData() { self.folder = fresh }
    }

    private static let gone = Unreadable(errorDescription: "The folder can't be found or opened. Choose it again.")

    // MARK: Where this is kept

    private static let key = "backup"
    static func load() -> Backup { UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Backup.self, from: $0) } ?? Backup() }
    func save() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key) }
}

/// Reads a zip: the ones above, and those a computer makes from the same files.
// ponytail: no zip64, so up to 4 GB, about 5,000 photos. `export` fails rather than make one this can't read.
nonisolated struct Zip: Sendable {
    private let data: Data
    private var files: [String: (header: Int, size: Int, deflated: Bool)] = [:]      // by name, without folders
    var names: Set<String> { Set(files.keys) }

    static func looksLike(_ data: Data) -> Bool { data.starts(with: [0x50, 0x4B, 3, 4]) }

    /// `data` has to start at 0. Nil when the list of files, which is at the end, isn't whole.
    init?(_ data: Data) {
        self.data = data
        guard let end = data.range(of: Data([0x50, 0x4B, 5, 6]), options: .backwards)?.lowerBound,
              let count = number(end + 10, 2), var at = number(end + 16, 4) else { return nil }
        for _ in 0..<count {
            guard number(at, 4) == 0x02014B50, let method = number(at + 10, 2), let size = number(at + 20, 4), let name = number(at + 28, 2),
                  let extra = number(at + 30, 2), let comment = number(at + 32, 2), let header = number(at + 42, 4),
                  at + 46 + name <= data.count else { return nil }
            let path = String(decoding: data[at + 46..<at + 46 + name], as: UTF8.self)
            if method == 0 || method == 8 { files[String(path.split(separator: "/").last ?? "")] = (header, size, method == 8) }
            at += 46 + name + extra + comment
        }
    }

    func file(_ name: String) -> Data? {
        guard let f = files[name], let a = number(f.header + 26, 2), let b = number(f.header + 28, 2) else { return nil }
        let start = f.header + 30 + a + b
        guard start + f.size <= data.count else { return nil }
        let bytes = data.subdata(in: start..<start + f.size)
        return f.deflated ? try? (bytes as NSData).decompressed(using: .zlib) as Data : bytes
    }

    private func number(_ at: Int, _ bytes: Int) -> Int? {
        guard at >= 0, at + bytes <= data.count else { return nil }
        return (0..<bytes).reduce(0) { $0 | Int(data[at + $1]) << (8 * $1) }
    }
}

/// A photo at most `side` pixels long, the right way up.
nonisolated func shrunk(_ photo: Data, to side: Int) -> CGImage? {
    guard let source = CGImageSourceCreateWithData(photo as CFData, nil) else { return nil }
    return CGImageSourceCreateThumbnailAtIndex(source, 0, [
        kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: side] as CFDictionary)
}

/// A photo as it's kept: big enough for any iPhone's screen, mostly under a megabyte, and without what the camera wrote in it, like the place.
nonisolated func kept(_ photo: Data) -> Data? {
    let jpeg = NSMutableData()
    guard let image = shrunk(photo, to: 2048), let to = CGImageDestinationCreateWithData(jpeg, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(to, image, [kCGImageDestinationLossyCompressionQuality: 0.75] as CFDictionary)
    return CGImageDestinationFinalize(to) ? jpeg as Data : nil
}
