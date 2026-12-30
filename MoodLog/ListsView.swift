import SwiftUI

/// Your moods, best first. Each belongs to one of five levels, which give it its color and its place in the stats.
struct MoodsView: View {
    let store: Store
    @State private var editing: Mood?

    var body: some View {
        Page("Moods") {
            ForEach([5, 4, 3, 2, 1], id: \.self) { level in
                let moods = store.data.moods.filter { $0.level == level && !$0.archived }
                if !moods.isEmpty { Card(Mood.levelNames[level]!) { ForEach(moods, content: row) } }
            }
            let archived = store.data.moods.filter(\.archived)
            if !archived.isEmpty { Card("Archived") { ForEach(archived, content: row) } }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { editing = Mood(name: "", level: 4, face: .smile) } label: { Label("New mood", systemImage: "plus") }
            }
        }
        .sheet(item: $editing) { MoodEditor(store: store, mood: $0) }
    }

    private func row(_ m: Mood) -> some View {
        Button { editing = m } label: {
            HStack(spacing: 12) {
                FaceView(m, size: 36)
                Text(m.name)
                Spacer()
                Text(count(store.uses(m), "entry", "entries")).font(.caption).foregroundStyle(.sub).monospacedDigit()
            }
            .contentShape(.rect)
        }
        .tint(.ink)
    }
}

struct MoodEditor: View {
    let store: Store
    @State var mood: Mood
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let new = store.mood(mood.id) == nil, uses = store.uses(mood)
        let last = store.moods().allSatisfy { $0.id == mood.id }      // the only one left to pick
        NavigationStack {
            Page(new ? "New mood" : "Edit mood") {
                Card {
                    FaceView(mood, size: 84).frame(maxWidth: .infinity).padding(.vertical, 4)
                    TextField("Name", text: $mood.name).multilineTextAlignment(.center).font(.title3.weight(.semibold))
                }
                Card("How good is it?", note: "The stats count \(Mood.levelNames[5]!) as 5 and \(Mood.levelNames[1]!) as 1. Changing this changes past days too.") {
                    HStack(spacing: 0) {
                        ForEach([5, 4, 3, 2, 1], id: \.self) { level in
                            Button { mood.level = level } label: {
                                VStack(spacing: 5) {
                                    Circle().fill(color(level)).frame(width: 34, height: 34).padding(4)
                                        .overlay { if level == mood.level { Circle().stroke(.tint, lineWidth: 3) } }
                                    Text(Mood.levelNames[level]!).font(.caption.weight(level == mood.level ? .bold : .regular))
                                }
                                .frame(maxWidth: .infinity).contentShape(.rect)
                            }
                            .choice(Mood.levelNames[level]!, on: level == mood.level)
                        }
                    }
                    .padding(.vertical, 4)
                }
                let moon = Look.shared.theme == .moon
                Card("Face", note: moon ? "In Moon the moods are moons. The other themes show this face." : "") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 56))], spacing: 10) {
                        ForEach(Face.allCases, id: \.self) { f in
                            Button { mood.face = f } label: {
                                FaceView(f, level: mood.level, size: 44, theme: moon ? .dusk : nil).padding(4)
                                    .overlay { if f == mood.face { Circle().stroke(.tint, lineWidth: 3) } }
                            }
                            .choice(f.rawValue, on: f == mood.face)
                        }
                    }
                    .padding(.vertical, 6)
                }
                if !new {
                    Card(note: last ? "This is the only mood left to pick, so it has to stay."
                             : "An archived mood stays in past entries and isn't offered for new ones."
                             + (uses > 0 ? " It's in \(count(uses, "entry", "entries")), so it can't be deleted." : "")) {
                        Toggle("Archived", isOn: $mood.archived).disabled(last)
                        if uses == 0 && !last { Button("Delete mood", role: .destructive) { store.delete(mood); dismiss() } }
                    }
                }
            }
            .toolbar { SaveBar(name: $mood.name) { store.save(mood) } }
        }
    }
}

/// Cancel and Save for the small editors. Saving needs a name.
struct SaveBar: ToolbarContent {
    @Binding var name: String
    let save: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save") {
                name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                save()
                dismiss()
            }
            .disabled(name.allSatisfy(\.isWhitespace))
        }
    }
}

/// Your activities in their groups. Hold and drag one to move it within its group.
struct ActivitiesView: View {
    let store: Store
    @State private var editing: Activity?
    @State private var naming: ActivityGroup?
    @State private var name = ""

    var body: some View {
        Page("Activities") {
            ForEach(store.data.groups) { g in
                let acts = store.data.activities.filter { $0.group == g.id && !$0.archived }
                Section {
                    Group {
                        ForEach(acts, content: row).onMove { store.move(acts, from: $0, to: $1) }
                        Button { editing = Activity(name: "", icon: "star", group: g.id) } label: { Label("Add activity", systemImage: "plus") }
                    }
                    .rows()
                } header: {
                    header(g)
                }
            }
            let archived = store.data.activities.filter(\.archived)
            if !archived.isEmpty { Card("Archived") { ForEach(archived, content: row) } }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("New group") { name = ""; naming = ActivityGroup(name: "") }
            }
        }
        .sheet(item: $editing) { ActivityEditor(store: store, activity: $0) }
        .alert(naming?.name.isEmpty == false ? "Rename group" : "New group",
               isPresented: Binding(get: { naming != nil }, set: { if !$0 { naming = nil } }), presenting: naming) { g in
            TextField("Name", text: $name)
            Button("Save") {
                var g = g
                g.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if !g.name.isEmpty { store.save(g) }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func header(_ g: ActivityGroup) -> some View {
        HStack {
            Text(g.name).font(.headline).foregroundStyle(Color.ink)
            Spacer()
            Menu {
                Button { name = g.name; naming = g } label: { Label("Rename", systemImage: "pencil") }
                Button { store.move(g, by: -1) } label: { Label("Move up", systemImage: "arrow.up") }.disabled(g == store.data.groups.first)
                Button { store.move(g, by: 1) } label: { Label("Move down", systemImage: "arrow.down") }.disabled(g == store.data.groups.last)
                // Only an empty group: its activities would have nowhere to go.
                if !store.data.activities.contains(where: { $0.group == g.id }) {
                    Button(role: .destructive) { store.delete(g) } label: { Label("Delete group", systemImage: "trash") }.tint(.red)
                }
            } label: {
                Image(systemName: "ellipsis.circle").font(.title3)
            }
            .accessibilityLabel("Change \(g.name)")
        }
        .textCase(nil)
    }

    private func row(_ a: Activity) -> some View {
        Button { editing = a } label: {
            HStack(spacing: 12) {
                IconTile(icon: a.icon, size: 34)
                Text(a.name).foregroundStyle(Color.ink)
                Spacer()
                Text(count(store.uses(a), "entry", "entries")).font(.caption).foregroundStyle(Color.sub).monospacedDigit()
            }
            .contentShape(.rect)
        }
    }
}

struct ActivityEditor: View {
    let store: Store
    @State var activity: Activity
    @State private var deleting = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let new = store.activity(activity.id) == nil, uses = store.uses(activity)
        NavigationStack {
            Page(new ? "New activity" : "Edit activity") {
                Card {
                    IconTile(icon: activity.icon, on: true, size: 72).frame(maxWidth: .infinity).padding(.vertical, 4)
                    TextField("Name", text: $activity.name).multilineTextAlignment(.center).font(.title3.weight(.semibold))
                    Picker("Group", selection: $activity.group) { ForEach(store.data.groups) { Text($0.name).tag($0.id) } }
                    IconLink(selection: $activity.icon)
                }
                if !new {
                    Card(note: "An archived activity stays in past entries and stats, and isn't offered for new ones.") {
                        Toggle("Archived", isOn: $activity.archived)
                        Button("Delete activity", role: .destructive) { deleting = true }
                            .confirmationDialog("Delete \(activity.name)?", isPresented: $deleting, titleVisibility: .visible) {
                                Button("Delete", role: .destructive) { store.delete(activity); dismiss() }
                            } message: {
                                Text(uses > 0 ? "It's removed from \(count(uses, "entry", "entries")) too, and from your stats. Archiving keeps them."
                                     : "No entry has it.")
                            }
                    }
                }
            }
            .toolbar { SaveBar(name: $activity.name) { store.save(activity) } }
        }
    }
}

/// The row that opens the icons.
struct IconLink: View {
    @Binding var selection: String

    var body: some View {
        NavigationLink { IconPicker(selection: $selection) } label: {
            LabeledContent("Icon") { Text(iconGroups.lazy.flatMap(\.icons).first { $0.symbol == selection }?.name ?? "").foregroundStyle(.sub) }
        }
    }
}

/// The icons in their groups, with a search. Picking one goes back.
private struct IconPicker: View {
    @Binding var selection: String
    @State private var text = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let found = searchIcons(text), all = text.allSatisfy(\.isWhitespace)
        Page("Icon") {
            if all { ForEach(iconGroups, id: \.name) { g in Card(g.name) { grid(g.icons) } } }
            else if !found.isEmpty { Card { grid(found) } }
        }
        .overlay { if !all && found.isEmpty { ContentUnavailableView.search(text: text).foregroundStyle(.ink, .sub) } }
        .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: "Gym, coffee, doctor")
        .autocorrectionDisabled()
    }

    private func grid(_ icons: [Icon]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: 10) {
            ForEach(icons, id: \.symbol) { i in
                Button { selection = i.symbol; dismiss() } label: { IconTile(icon: i.symbol, on: i.symbol == selection, size: 42) }
                    .choice(i.name, on: i.symbol == selection)
            }
        }
        .padding(.vertical, 6)
    }
}
