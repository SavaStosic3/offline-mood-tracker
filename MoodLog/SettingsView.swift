import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    let store: Store
    @Environment(Lock.self) private var lock
    @State private var picking = false
    @State private var loading: Loading?      // read from a file, waiting for a yes
    @State private var notice: String?
    @State private var busy = false
    @State private var lockNotice: String?
    @AppStorage(Reminder.key) private var reminders = Data()
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage("faces") private var faces = FaceStyle.shapes

    private struct Loading {
        let data: MoodData
        var newMoods: [String] = []
        var skipped = 0
        var whole = false       // an export, not a CSV
        var zip: Zip?           // where its photos are
    }

    var body: some View {
        NavigationStack {
            Page("Settings") {
                Card {
                    NavigationLink { MoodsView(store: store) } label: {
                        LabeledContent { Text(store.moods().count.formatted()).foregroundStyle(.sub) } label: { Label("Moods", systemImage: "face.smiling") }
                    }
                    NavigationLink { ActivitiesView(store: store) } label: {
                        LabeledContent { Text(store.data.activities.count { !$0.archived }.formatted()).foregroundStyle(.sub) } label: { Label("Activities", systemImage: "square.grid.2x2") }
                    }
                }
                let theme = Look.shared.theme, things = theme == .moon ? "Moon is always dark. The moods are moons" : "The moods are fruit"
                Card("Appearance", note: theme.bonus ? "\(things) here, so there's no face style to pick." : "") {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases, id: \.self) { Text($0.rawValue.capitalized) }
                    }
                    .pickerStyle(.segmented).disabled(theme == .moon)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Theme")
                        ThemePicker()
                    }
                    .padding(.vertical, 4)
                    if !theme.bonus { NavigationLink { FacesView(selection: $faces) } label: { LabeledContent("Mood faces") { Text(faces.rawValue.capitalized).foregroundStyle(.sub) } } }
                }
                Card("Reminders and lock", note: "Your passcode works too if Face ID doesn't.") {
                    NavigationLink { RemindersView(store: store) } label: {
                        LabeledContent { Text(remindersSummary).foregroundStyle(.sub) } label: { Label("Reminders", systemImage: "bell") }
                    }
                    Toggle(isOn: Binding(get: { lock.on }, set: { on in
                        lockNotice = Lock.available ? nil : "Set a passcode on this iPhone first."
                        Task { await lock.set(on) }
                    })) { Label("Face ID lock", systemImage: "lock") }
                    if let n = lockNotice { Text(n).font(.footnote).foregroundStyle(.red) }
                }
                Card("Your data", note: "Everything you log stays on this iPhone, so deleting the app deletes it. A backup or an export holds your entries, photos, moods, activities and important days, and can be loaded back here or on a new phone. The spreadsheet has the entries only, without photos.") {
                    NavigationLink { BackupView(store: store) } label: {
                        let b = store.backup, failed = b.failed && !store.backingUp
                        LabeledContent {
                            Text(failed ? "Didn't work" : b.every != .off && b.folder == nil ? "No folder" : b.every.name).foregroundStyle(failed ? .red : .sub)
                        } label: { Label("Automatic backup", systemImage: "arrow.clockwise.icloud") }
                    }
                    let day = Day.string(.now)
                    let all = "\(appName) export \(day)", sheet = "\(appName) \(day).csv"
                    ShareLink(item: store.export(name: all), preview: SharePreview(all)) {
                        Label("Export everything", systemImage: "square.and.arrow.up")
                    }
                    ShareLink(item: CSVFile(name: sheet, data: store.data), preview: SharePreview(sheet)) {
                        Label("Export as spreadsheet (CSV)", systemImage: "tablecells")
                    }
                    .disabled(store.data.entries.isEmpty)
                    Button { picking = true } label: {
                        HStack {
                            Label("Load backup, export or Daylio CSV", systemImage: "square.and.arrow.down")
                            if busy { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(busy)
                }
                Card("Privacy") {
                    Text("No account, no ads and no tracking. The app never goes online.").font(.footnote).foregroundStyle(.sub)
                }
                Card("About", note: "\(appName) is a diary, not medical advice. If you're having a hard time, talk to someone you trust or a health professional.") {
                    LabeledContent("Version") { Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "").foregroundStyle(.sub) }
                }
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [.zip, .json, .commaSeparatedText]) { result in
                notice = nil
                do {
                    let url = try result.get()
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    loading = try read(Data(contentsOf: url, options: .mappedIfSafe))
                } catch {
                    if (error as? CocoaError)?.code != .userCancelled { notice = error.localizedDescription }
                }
            }
            .alert("Load this file?", isPresented: Binding(get: { loading != nil }, set: { if !$0 { loading = nil } }), presenting: loading) { l in
                Button("Load") {
                    busy = true
                    Task {
                        notice = await store.load(l.data, whole: l.whole, zip: l.zip) ? done(l) : store.error
                        busy = false
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: { l in
                Text("It has \(contents(l.data)). They're added to what's here. Anything in both takes the file's version."
                     + (l.skipped > 0 ? " \(count(l.skipped, "row", "rows")) couldn't be read and will be left out." : ""))
            }
            // How it went. An alert, because the end of this section is behind the tab bar.
            .background {
                Color.clear.alert(notice ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) { Button("OK") {} }
            }
        }
    }

    private var remindersSummary: String {
        let on = Reminder.read(reminders).filter(\.on)
        return on.isEmpty ? "Off" : on.count == 1 ? on[0].clock : on.count.formatted()
    }

    /// An export is a zip, or the JSON that's in it, which starts with a brace. Anything else is taken for a CSV.
    private func read(_ file: Data) throws -> Loading {
        if Zip.looksLike(file) {
            guard let zip = Zip(file) else { throw Unreadable(errorDescription: "This zip file is damaged, so nothing was loaded.") }
            guard let diary = zip.file("diary.json") else { throw Unreadable(errorDescription: "This zip file isn't a \(appName) export.") }
            return Loading(data: try .export(diary), whole: true, zip: zip)
        }
        let text = String(decoding: file, as: UTF8.self)
        if text.first(where: { !$0.isWhitespace && $0 != "\u{FEFF}" }) == "{" { return Loading(data: try .export(file), whole: true) }
        let i = try CSVImport(text, into: store.data)
        guard !i.found.entries.isEmpty else { throw Unreadable(errorDescription: "This file has no entries that aren't here already.") }
        return Loading(data: i.found, newMoods: i.newMoods, skipped: i.skipped)
    }

    private func done(_ l: Loading) -> String {
        "Loaded \(contents(l.data))." + (l.newMoods.isEmpty ? "" :
            " New moods start in the middle, at Okay. Open Moods above and set how good each one is: \(l.newMoods.formatted(.list(type: .and))).")
    }

    private func contents(_ d: MoodData) -> String {
        [(d.entries.count, "entry", "entries"), (d.entries.reduce(0) { $0 + $1.photos.count }, "photo", "photos"), (d.moods.count, "mood", "moods"), (d.activities.count, "activity", "activities"),
         (d.important.count, "important day", "important days")]
            .filter { $0.0 > 0 }.map(count).formatted(.list(type: .and).locale(Locale(identifier: "en")))
    }
}

/// The themes as small screens: a card with the best mood on it, and the other four below. The bonus ones show off their moods.
private struct ThemePicker: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 6) {
                ForEach(Theme.allCases.filter { !$0.bonus }, id: \.self) { t in
                    let p = t.palette(dark: scheme == .dark)
                    tile(t, p) {
                        VStack(spacing: 8) {
                            FaceView(.beam, level: 5, size: 26, theme: t).padding(.vertical, 7).frame(maxWidth: .infinity)
                                .background(rgb(p.card), in: .rect(cornerRadius: 8))
                            HStack(spacing: 3) { ForEach([4, 3, 2, 1], id: \.self) { Circle().fill(rgb(p.mood($0).fill)).frame(width: 7, height: 7) } }
                            Capsule().fill(rgb(p.accent)).frame(width: 26, height: 6)
                        }
                        .padding(6).padding(.bottom, 3)
                    }
                }
            }
            Text("Just for fun").font(.footnote).foregroundStyle(.sub).padding(.top, 4)
            HStack(alignment: .top, spacing: 6) {
                ForEach(Theme.allCases.filter(\.bonus), id: \.self) { t in
                    tile(t, t.palette(dark: scheme == .dark)) {
                        HStack(spacing: 2) { ForEach(Mood.starters) { FaceView($0.face, level: $0.level, size: 26, theme: t) } }
                            .padding(.vertical, 14).frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)       // or the names shrink
        .accessibilityElement(children: .contain).accessibilityLabel("Theme")
    }

    private func tile(_ t: Theme, _ p: Palette, _ picture: () -> some View) -> some View {
        let on = t == Look.shared.theme
        return Button { withAnimation { Look.shared.theme = t } } label: {
            VStack(spacing: 6) {
                picture()
                    .background(rgb(p.page), in: .rect(cornerRadius: 13))
                    .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(on ? AnyShapeStyle(.tint) : AnyShapeStyle(rgb(p.line)), lineWidth: on ? 2.5 : 1) }
                Text(t.name).font(.caption.weight(on ? .bold : .medium)).foregroundStyle(on ? .ink : .sub).lineLimit(1).minimumScaleFactor(0.5)
            }
            .frame(maxWidth: .infinity).contentShape(.rect)
        }
        .choice(t.name, on: on)
    }
}

/// The four ways to draw the moods, each shown with the five it starts with.
struct FacesView: View {
    @Binding var selection: FaceStyle

    var body: some View {
        Page("Mood faces") {
            Card {
                Picker("Mood faces", selection: $selection) {
                    ForEach(FaceStyle.choices, id: \.self) { style in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(style.rawValue.capitalized).foregroundStyle(.ink)
                            HStack(spacing: 10) { ForEach(Mood.starters) { FaceView($0, size: 44, style: style) } }
                        }
                        .padding(.vertical, 6)
                    }
                }
                .pickerStyle(.inline).labelsHidden()
            }
        }
    }
}

/// Everything in the app as one zip file, made when it's shared. "Load" reads it.
nonisolated struct ExportFile: Transferable {
    let name: String
    let data: MoodData
    let files: Files

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .zip) { SentTransferredFile(try $0.files.export($0.data, name: $0.name)) }
            .suggestedFileName { $0.name + ".zip" }
    }
}

/// The entries as a CSV file, made when it's shared.
nonisolated struct CSVFile: Transferable {
    let name: String
    let data: MoodData

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { Data(csv($0.data).utf8) }
            .suggestedFileName { $0.name }
    }
}
