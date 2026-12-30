import SwiftUI
import WidgetKit

@main
struct MoodLogApp: App {
    @State private var store = Store()
    @State private var lock = Lock()
    @AppStorage("appearance") private var appearance = Appearance.system
    @AppStorage("faces") private var faces = FaceStyle.shapes
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            MainView(store: store)
                .environment(lock)
                .onChange(of: phase, initial: true) {
                    lock.phase(phase)
                    if phase == .active { store.open(); update() }
                    // When you leave, so it has what you just logged. One that didn't work is tried again as you come back.
                    if phase == .background || phase == .active && store.backup.problem != nil { backUp() }
                }
                .onChange(of: store.data) { update() }
                .onChange(of: [Look.shared.theme.rawValue, faces.rawValue]) { update() }
                .themed()
                .preferredColorScheme(appearance.scheme)
        }
    }

    /// Makes a backup if it's time for one. iOS gives an app that's left about half a minute to finish.
    private func backUp() {
        guard store.backup.isDue() else { return }
        var task = UIBackgroundTaskIdentifier.invalid
        func end() {
            if task != .invalid { UIApplication.shared.endBackgroundTask(task) }
            task = .invalid
        }
        task = UIApplication.shared.beginBackgroundTask(expirationHandler: end)
        Task { await store.backUp(); end() }
    }

    /// Brings what lives outside the app up to date: the reminders and the widgets.
    private func update() {
        guard store.ready else { return }
        Reminder.plan(store.loggedDays)
        let glance = Glance(store.data, moods: store.moods(), theme: Look.shared.theme.rawValue, faces: faces.rawValue)
        guard glance != .load() else { return }
        do { try glance.save() } catch { store.error = "The widgets couldn't be updated: \(error.localizedDescription)" }
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// Entries, stats, the calendar and settings as tabs, sharing one store.
struct MainView: View {
    let store: Store
    @State private var tab = "entries"
    @State private var new: Entry?

    var body: some View {
        TabView(selection: $tab) {
            EntriesView(store: store).tabItem { Label("Entries", systemImage: "list.bullet") }.tag("entries")
            StatsView(store: store).environment(\.stall, .stats).tabItem { Label("Stats", systemImage: "chart.bar") }.tag("stats")
            CalendarView(store: store).environment(\.stall, .calendar).tabItem { Label("Calendar", systemImage: "calendar") }.tag("calendar")
            SettingsView(store: store).environment(\.stall, .settings).tabItem { Label("Settings", systemImage: "gearshape") }.tag("settings")
                .badge(store.backup.failed && !store.backingUp ? "!" : nil)
        }
        .sheet(item: $new) { EditorView(store: store, entry: $0) }
        .onOpenURL { url in         // from a widget: nothing else can, since the app doesn't claim these links
            guard let page = url.host() else { return }
            guard page == "new" else { tab = page; return }
            // With something open already, like a half-written note, that stays.
            let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            guard windows.allSatisfy({ $0.rootViewController?.presentedViewController == nil }) else { return }
            let mood = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value.flatMap(store.mood)
            new = .now(mood: mood?.id ?? "")
        }
    }
}
