import SwiftUI

/// How often to back up, where to, and how many backups to keep.
struct BackupView: View {
    @Bindable var store: Store
    @State private var picking = false
    @State private var notice: String?

    var body: some View {
        let b = store.backup
        Page("Automatic backup") {
            Card(note: b.every == .off ? "Saves a copy of everything by itself, in a folder you choose."
                 : "When it's time and something has changed, a copy of everything is saved as you leave the app. With a folder in iCloud Drive, it's safe even if you lose this iPhone.") {
                Picker("Back up", selection: $store.backup.every) { ForEach(Backup.Every.allCases, id: \.self) { Text($0.name) } }
                if b.every != .off {
                    Button { picking = true } label: {
                        LabeledContent { Text(b.folder == nil ? "Choose" : b.folderName) } label: { Text("Folder").foregroundStyle(.ink) }.foregroundStyle(.tint)
                            .contentShape(.rect)
                    }
                    .disabled(store.backingUp)
                    Picker("Keep", selection: $store.backup.keep) { ForEach([1, 3, 5, 10, 30], id: \.self) { Text($0 == 1 ? "The last one" : "The last \($0)") } }
                }
            }
            if b.every != .off, b.folder != nil {
                Card(note: "To get one back, use Load backup in Settings. The files aren't locked: anyone who can open the folder can read them.") {
                    LabeledContent("Last backup") {
                        Text(b.last.map { $0.formatted(.dateTime.month().day().hour().minute()) } ?? "None yet").foregroundStyle(.sub)
                    }
                    if b.failed, !store.backingUp { Text(b.problem!).font(.footnote).foregroundStyle(.red) }
                    Button { Task { await store.backUp() } } label: {
                        HStack {
                            Text("Back up now")
                            if store.backingUp { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(store.backingUp || store.data == MoodData())
                }
            }
        }
        .onChange(of: b.every) { if store.backup.every != .off, store.backup.folder == nil { picking = true } }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.folder]) { result in
            do {
                try store.backup.use(result.get())
                Task { await store.backUp() }       // right away, so you see that it works
            } catch {
                if (error as? CocoaError)?.code != .userCancelled { notice = error.localizedDescription }
            }
        }
        .alert(notice ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) { Button("OK") {} }
    }
}
