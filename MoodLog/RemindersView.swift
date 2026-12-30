import SwiftUI
import UserNotifications

/// The reminders you've set up. They stay with this iPhone, so an export doesn't have them.
struct RemindersView: View {
    let store: Store
    @AppStorage(Reminder.key) private var saved = Data()
    @State private var editing: Reminder?
    @State private var blocked = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let all = Reminder.read(saved)
        Page("Reminders") {
            if blocked && all.contains(where: \.on) {
                Card {
                    Text("Notifications are off for \(appName), so nothing will show up. Turn them on in the iPhone's settings.").font(.footnote).foregroundStyle(.red)
                    Link("Open the iPhone's settings", destination: URL(string: UIApplication.openNotificationSettingsURLString)!)
                }
            }
            Card(note: all.count >= Reminder.most ? "That's the most there can be." : "Set one for the evening, a few through the day, or one just for Sundays.") {
                ForEach(all) { r in
                    HStack {
                        Button { editing = r } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.clock).font(.title2.weight(.semibold)).monospacedDigit()
                                Text(r.when).font(.subheadline).foregroundStyle(Color.sub)
                                if !r.text.isEmpty { Text(r.text).font(.subheadline).foregroundStyle(Color.sub).lineLimit(2).multilineTextAlignment(.leading) }
                            }
                            .opacity(r.on ? 1 : 0.5)
                            .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        Toggle("\(r.clock), \(r.when)", isOn: Binding(get: { r.on }, set: { on in var r = r; r.on = on; save(r) })).labelsHidden()
                    }
                }
                .onDelete { gone in keep(all.enumerated().filter { !gone.contains($0.offset) }.map(\.element)) }
                Button { editing = Reminder() } label: { Label("Add reminder", systemImage: "plus") }.disabled(all.count >= Reminder.most)
            }
        }
        .sheet(item: $editing) { r in
            ReminderEditor(reminder: r, new: !all.contains { $0.id == r.id }, save: save) { keep(all.filter { $0.id != r.id }) }
        }
        .task(id: phase) { blocked = await Reminder.blocked() }         // again after a visit to the iPhone's settings
    }

    private func save(_ r: Reminder) {
        keep(Reminder.read(saved).filter { $0.id != r.id } + [r])
        guard r.on else { return }
        Task {
            blocked = await !Reminder.allowed()
            Reminder.plan(store.loggedDays)     // iOS turns them away until it's allowed
        }
    }

    private func keep(_ all: [Reminder]) {
        saved = (try? JSONEncoder().encode(all.sorted { ($0.minutes, $0.id) < ($1.minutes, $1.id) })) ?? saved
        Reminder.plan(store.loggedDays)
    }
}

private struct ReminderEditor: View {
    @State var reminder: Reminder
    let new: Bool
    let save: (Reminder) -> Void
    let delete: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Page(new ? "New reminder" : "Edit reminder") {
                Card {
                    DatePicker("Time", selection: Binding(
                        get: { Day.date("2026-01-01", time: reminder.time) },
                        set: { let c = Day.calendar.dateComponents([.hour, .minute], from: $0); reminder.minutes = c.hour! * 60 + c.minute! }),
                        displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity)
                }
                Card("Days") {
                    HStack(spacing: 0) {
                        ForEach(Day.week, id: \.self) { d in
                            let on = reminder.days.contains(d)
                            Button { reminder.days.formSymmetricDifference([d]) } label: {
                                Text(Day.calendar.veryShortStandaloneWeekdaySymbols[d - 1]).font(.subheadline.weight(.semibold))
                                    .foregroundStyle(on ? AnyShapeStyle(.onAccent) : AnyShapeStyle(.tint))
                                    .frame(width: 38, height: 38)
                                    .background { if on { Circle().fill(.tint) } else { Circle().fill(.line.opacity(0.6)) } }
                                    .frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect)
                            }
                            .choice(Day.calendar.standaloneWeekdaySymbols[d - 1], on: on)
                        }
                    }
                }
                Card("What it says", note: "Your own words, if you like. They show on the Lock Screen.") {
                    TextField(Reminder(minutes: reminder.minutes).title, text: $reminder.text, axis: .vertical)
                }
                Card(note: reminder.skip ? "It stays quiet once a day has an entry." : "It comes even when the day already has an entry.") {
                    Toggle("Skip days I've logged", isOn: $reminder.skip)
                }
                if !new { Card { Button("Delete reminder", role: .destructive) { delete(); dismiss() } } }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        reminder.text = reminder.text.trimmingCharacters(in: .whitespacesAndNewlines)
                        if new { reminder.on = true }
                        save(reminder)
                        dismiss()
                    }
                    .disabled(reminder.days.isEmpty)
                }
            }
        }
    }
}

extension Reminder {
    static let key = "reminders"

    static func read(_ saved: Data) -> [Reminder] { (try? JSONDecoder().decode([Reminder].self, from: saved)) ?? [] }

    var clock: String { Day.date("2026-01-01", time: time).formatted(date: .omitted, time: .shortened) }

    /// Asks the first time. False when notifications aren't allowed.
    static func allowed() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) == true
    }

    static func blocked() async -> Bool { await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied }

    /// Hands the reminders to iOS, which shows them without the app.
    static func plan(_ logged: Set<String>) {
        let center = UNUserNotificationCenter.current(), settings = UserDefaults.standard
        if settings.bool(forKey: "reminderOn") {        // the first version had one, planned day by day
            let old = Reminder(minutes: settings.object(forKey: "reminderAt") as? Int ?? Reminder().minutes)
            settings.set(try? JSONEncoder().encode([old]), forKey: key)
            settings.removeObject(forKey: "reminderOn")
            center.removePendingNotificationRequests(withIdentifiers: (0..<60).map { Day.add($0, to: Day.string(.now)) })
        }
        let all = read(settings.data(forKey: key) ?? Data())
        var unused = Set((0..<most).flatMap { i in (1...7).map { "\(i) \($0)" } })
        for (i, r) in all.enumerated() {
            let content = UNMutableNotificationContent()
            content.title = r.title
            if r.text.isEmpty { content.body = "Take a moment to log your mood." }
            content.sound = .default
            for n in r.notices(logged: logged) {
                var at = n.weekly ? DateComponents(weekday: n.weekday) : Day.calendar.dateComponents([.year, .month, .day], from: Day.date(n.date))
                (at.hour, at.minute) = (r.minutes / 60, r.minutes % 60)
                let id = "\(i) \(n.weekday)"            // the same names every time, so a new plan replaces the last one
                unused.remove(id)
                center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: at, repeats: n.weekly)))
            }
        }
        center.removePendingNotificationRequests(withIdentifiers: Array(unused))
    }
}
