import SwiftUI

/// Your entries and lists, all of it in files on this phone.
@Observable
final class Store {
    private(set) var data = MoodData()
    private(set) var ready = false
    var error: String?

    private let files = Files(folder: .applicationSupportDirectory.appending(path: "Mood Log"))

    init() {
        open()
        try? FileManager.default.removeItem(at: Files.exports)
    }

    /// iOS may start the app ahead of time while the iPhone is locked, when nothing can be read. So this is tried again once
    /// the app is on screen, and until it works nothing is saved over what's there.
    func open() {
        guard !ready else { return }
        do {
            let (data, damaged) = try files.load()
            self.data = data
            ready = true
            error = damaged.isEmpty ? nil : "Some of your data couldn't be read (\(damaged.joined(separator: ", "))). It was set aside, not deleted. "
                + "If you have an export, load it in Settings."
        } catch {
            self.error = "Your diary couldn't be opened: \(error.localizedDescription) Close the app and open it again."
        }
    }

    @discardableResult
    private func write(_ value: some Encodable, _ name: String) -> Bool {
        guard ready else { return false }
        do { try files.save(value, name) } catch { self.error = "Your last change couldn't be saved: \(error.localizedDescription)"; return false }
        backup.changed = true
        return true
    }

    @discardableResult
    private func writeLog(_ months: Set<String>) -> Bool {
        months.map { m in write(data.entries.filter { Files.month($0) == m }, m) }.allSatisfy { $0 }
    }

    private func writeLists() {
        write(data.moods, "moods")
        write(data.groups, "groups")
        write(data.activities, "activities")
        write(data.important, "important")
    }

    // MARK: Entries

    private var photos: Set<String> { Set(data.entries.flatMap(\.photos)) }

    func photo(_ id: String) -> URL { files.photo(id) }

    /// Everything as a zip file, ready to share.
    func export(name: String) -> ExportFile { ExportFile(name: name, data: data, files: files) }

    /// `added` has the photos that are new.
    func save(_ e: Entry, added: [String: Data] = [:]) {
        var e = e
        let old = photos
        for (id, photo) in added where e.photos.contains(id) {
            do { try files.save(photo: photo, id) } catch {
                e.photos.removeAll { $0 == id }
                self.error = "A photo couldn't be saved: \(error.localizedDescription)"
            }
        }
        let months = Set((data.entries.filter { $0.id == e.id } + [e]).map(Files.month))   // moved to another month, it leaves its old one
        data.entries = (data.entries.filter { $0.id != e.id } + [e]).sorted(by: Entry.newestFirst)
        if writeLog(months) { files.delete(photos: old.subtracting(photos)) }
    }

    func delete(_ e: Entry) {
        let old = photos, months = Set(data.entries.filter { $0.id == e.id }.map(Files.month))
        data.entries.removeAll { $0.id == e.id }
        if writeLog(months) { files.delete(photos: old.subtracting(photos)) }
    }

    var loggedDays: Set<String> { Set(data.entries.map(\.day)) }

    func entries(in r: ClosedRange<String>) -> [Entry] { data.entries.filter { r.contains($0.day) } }

    /// Adds a file to what's here. False when it couldn't all be saved; `error` says why.
    func load(_ export: MoodData, whole: Bool, zip: Zip?) async -> Bool {
        guard ready else { return false }
        error = nil
        var export = export
        let files = files, wanted = Set(export.entries.flatMap(\.photos))
        do {
            let here = try await Task.detached { try files.unpack(wanted, from: zip) }.value
            for i in export.entries.indices { export.entries[i].photos.removeAll { !here.contains($0) } }
        } catch {
            self.error = "Nothing was loaded, because its photos couldn't be saved: \(error.localizedDescription)"
            return false
        }
        let ids = Set(export.entries.map(\.id))
        let old = data.entries.filter { ids.contains($0.id) }.map(Files.month)   // an entry whose day differs leaves this month
        data.merge(export, whole: whole)
        writeLists()
        writeLog(Set(export.entries.map(Files.month)).union(old))
        return error == nil
    }

    // MARK: Backups

    var backup = Backup.load() { didSet { if backup != oldValue { backup.save() } } }
    private(set) var backingUp = false

    /// Makes a backup, unless there's nothing to put in it.
    func backUp() async {
        guard ready, !backingUp, data != MoodData() else { return }
        backingUp = true
        backup.problem = "The last backup wasn't finished."         // stays if the app is closed halfway
        let data = data, files = files, before = backup
        let result = await Task.detached { Result { var b = before; try b.run(data, files); return b } }.value
        switch result {
        case .success(let b): (backup.folder, backup.made, backup.last, backup.changed, backup.problem) = (b.folder, b.made, .now, self.data != data, nil)
        case .failure(let error): backup.problem = error.localizedDescription
        }
        backingUp = false
    }

    // MARK: Moods

    func mood(_ id: String) -> Mood? { data.moods.first { $0.id == id } }

    /// The moods to pick from, best first, and `id` even if it's archived.
    func moods(with id: String? = nil) -> [Mood] {
        data.moods.filter { !$0.archived || $0.id == id }.enumerated().sorted { ($1.element.level, $0.offset) < ($0.element.level, $1.offset) }.map(\.element)
    }

    func save(_ m: Mood) {
        if let i = data.moods.firstIndex(where: { $0.id == m.id }) { data.moods[i] = m } else { data.moods.append(m) }
        write(data.moods, "moods")
    }

    func uses(_ m: Mood) -> Int { data.entries.count { $0.mood == m.id } }

    /// Only a mood no entry has: an entry can't be without one.
    func delete(_ m: Mood) {
        guard uses(m) == 0 else { return }
        data.moods.removeAll { $0.id == m.id }
        write(data.moods, "moods")
    }

    // MARK: Activities

    func activity(_ id: String) -> Activity? { data.activities.first { $0.id == id } }

    func save(_ a: Activity) {
        if let i = data.activities.firstIndex(where: { $0.id == a.id }) { data.activities[i] = a } else { data.activities.append(a) }
        write(data.activities, "activities")
    }

    func uses(_ a: Activity) -> Int { data.entries.count { $0.activities.contains(a.id) } }

    /// Takes it out of every entry too.
    func delete(_ a: Activity) {
        let months = Set(data.entries.filter { $0.activities.contains(a.id) }.map(Files.month))
        for i in data.entries.indices { data.entries[i].activities.removeAll { $0 == a.id } }
        data.activities.removeAll { $0.id == a.id }
        writeLog(months)
        write(data.activities, "activities")
    }

    /// Reorders the activities shown for a group; the others keep their places.
    func move(_ shown: [Activity], from: IndexSet, to: Int) {
        var order = shown
        order.move(fromOffsets: from, toOffset: to)
        let ids = Set(shown.map(\.id)), slots = data.activities.indices.filter { ids.contains(data.activities[$0].id) }
        for (slot, a) in zip(slots, order) { data.activities[slot] = a }
        write(data.activities, "activities")
    }

    func save(_ g: ActivityGroup) {
        if let i = data.groups.firstIndex(where: { $0.id == g.id }) { data.groups[i] = g } else { data.groups.append(g) }
        write(data.groups, "groups")
    }

    func delete(_ g: ActivityGroup) {
        guard !data.activities.contains(where: { $0.group == g.id }) else { return }
        data.groups.removeAll { $0.id == g.id }
        write(data.groups, "groups")
    }

    func move(_ g: ActivityGroup, by n: Int) {
        guard let i = data.groups.firstIndex(of: g), data.groups.indices.contains(i + n) else { return }
        data.groups.swapAt(i, i + n)
        write(data.groups, "groups")
    }

    // MARK: Important days

    func save(_ d: ImportantDay) {
        if let i = data.important.firstIndex(where: { $0.id == d.id }) { data.important[i] = d } else { data.important.append(d) }
        write(data.important, "important")
    }

    func delete(_ d: ImportantDay) {
        data.important.removeAll { $0.id == d.id }
        write(data.important, "important")
    }

    func important(on day: String) -> [ImportantDay] { data.important.filter { $0.falls(on: day) } }
}
