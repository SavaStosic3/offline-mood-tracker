import SwiftUI
import LocalAuthentication

/// Hides the app behind Face ID, or the passcode, when that's turned on in Settings.
/// The cover is a window of its own, so it's above any open sheet and a half-written note is still there after unlocking.
@Observable
final class Lock {
    private(set) var on = UserDefaults.standard.bool(forKey: "lock")
    private var locked = UserDefaults.standard.bool(forKey: "lock")
    private(set) var asking = false
    @ObservationIgnored private var cover: UIWindow?
    @ObservationIgnored private var asked = false       // by itself once per visit: after a Cancel it's up to the Unlock button

    func phase(_ phase: ScenePhase) {
        guard on else { return }
        if phase == .background { locked = true; asked = false }
        show(locked || phase != .active)        // covered in the app switcher too
        if phase == .active && locked && !asked { asked = true; Task { await unlock() } }
    }

    func unlock() async {
        guard !asking else { return }           // the Face ID prompt itself makes the app inactive, then active again
        asking = true
        if await Self.ask("Unlock \(appName)") {
            locked = false
            show(false)
        }
        asking = false
    }

    /// Turning it on or off takes the same check, so nobody can lock you out or let themselves in.
    func set(_ new: Bool) async {
        asking = true
        defer { asking = false }
        guard Self.available, await Self.ask(new ? "Lock \(appName)" : "Stop locking \(appName)") else { return }
        on = new
        locked = false
        UserDefaults.standard.set(new, forKey: "lock")
        show(false)
    }

    /// Whether the iPhone has a passcode at all.
    static var available: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }

    private static func ask(_ reason: String) async -> Bool {
        guard available else { return true }    // the passcode was turned off since: there's nothing left to ask for
        return (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }

    private func show(_ shown: Bool) {
        guard shown else { cover?.isHidden = true; cover = nil; return }
        guard cover == nil, let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        scene.windows.forEach { $0.endEditing(true) }
        let w = UIWindow(windowScene: scene)
        w.windowLevel = .alert + 1
        w.rootViewController = UIHostingController(rootView: LockCover(lock: self))
        w.isHidden = false
        cover = w
    }
}

private struct LockCover: View {
    let lock: Lock
    @AppStorage("appearance") private var appearance = Appearance.system

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "lock.fill").font(.largeTitle).foregroundStyle(.tint).accessibilityHidden(true)
            Text(appName).font(.title2.strong()).foregroundStyle(.ink)
            Button { Task { await lock.unlock() } } label: { Text("Unlock").foregroundStyle(.onAccent) }.buttonStyle(.borderedProminent).controlSize(.large).opacity(lock.asking ? 0 : 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.page)
        .themed()
        .preferredColorScheme(appearance.scheme)
    }
}
