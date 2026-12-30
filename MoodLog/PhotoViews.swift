import SwiftUI
import PhotosUI
import QuickLook

/// An entry's photos. Tap one for the iPhone's own viewer, with zooming, swiping and sharing.
struct PhotoGrid: View {
    let store: Store
    let entry: Entry
    var added: [String: Data] = [:]             // picked in the editor and not saved yet
    var remove: ((String) -> Void)?             // in the editor, which shows them all
    @State private var open: URL?
    @State private var copies: [URL] = []

    var body: some View {
        let ids = entry.photos, shown = remove == nil ? Array(ids.prefix(3)) : ids, wide = ids.count == 1 && remove == nil
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: remove == nil ? shown.count : 3), spacing: 6) {
            ForEach(Array(shown.enumerated()), id: \.element) { i, id in
                Button { view(ids, from: ids.firstIndex(of: id)!) } label: {
                    PhotoView(id: id, url: store.photo(id), data: added[id], side: wide ? 900 : 450)
                        .aspectRatio(wide ? 1.5 : 1, contentMode: .fit)
                        .overlay {
                            if i == 2 && ids.count > shown.count {
                                Color.black.opacity(0.45).overlay { Text("+\(ids.count - 2)").font(.title3.bold()).foregroundStyle(.white) }
                            }
                        }
                        .clipShape(.rect(cornerRadius: 12, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.1)) }     // or a pale photo has no edge
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Photo \(i + 1) of \(ids.count)")
                .overlay(alignment: .topTrailing) {
                    if let remove {
                        Button { remove(id) } label: {
                            Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(.white, .black.opacity(0.6)).frame(width: 40, height: 40).contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove photo \(i + 1)")
                    }
                }
            }
        }
        .quickLookPreview($open, in: copies)
        .onChange(of: open) { if open == nil { try? FileManager.default.removeItem(at: Self.folder) } }
    }

    private static let folder = FileManager.default.temporaryDirectory.appending(path: "viewing")

    /// The viewer shows and shares a file under its name, so it gets copies named after their day.
    private func view(_ ids: [String], from first: Int) {
        try? FileManager.default.removeItem(at: Self.folder)
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        let day = Day.date(entry.day).formatted(date: .long, time: .omitted).replacingOccurrences(of: "/", with: "-")
        copies = ids.enumerated().map { i, id in
            let copy = Self.folder.appending(path: day + (ids.count > 1 ? " (\(i + 1))" : "") + ".jpg")
            if let new = added[id] { try? new.write(to: copy) } else { try? FileManager.default.copyItem(at: store.photo(id), to: copy) }
            return copy
        }
        open = copies[first]
    }
}

/// One photo, cropped to fill its place.
private struct PhotoView: View {
    let id: String
    let url: URL
    let data: Data?
    let side: Int               // in pixels
    @State private var loaded: CGImage?
    private static let cache = NSCache<NSString, CGImage>()

    var body: some View {
        let key = "\(id) \(side)" as NSString
        Color.line
            .overlay { if let image = loaded ?? Self.cache.object(forKey: key) { Image(decorative: image, scale: 1).resizable().scaledToFill() } }
            .clipped()
            .task {
                guard loaded == nil, Self.cache.object(forKey: key) == nil else { return }
                loaded = await Task.detached { [url, data, side] in (data ?? (try? Data(contentsOf: url))).flatMap { shrunk($0, to: side) } }.value
                if let loaded { Self.cache.setObject(loaded, forKey: key) }
            }
    }
}

/// The photos part of the editor. Picking needs no permission: the app only gets the photos you pick.
struct PhotosSection: View {
    let store: Store
    @Binding var entry: Entry
    @Binding var added: [String: Data]
    @Binding var adding: Bool
    @State private var picked: [PhotosPickerItem] = []
    @State private var failed = 0

    var body: some View {
        Card("Photos") {
            if !entry.photos.isEmpty {
                PhotoGrid(store: store, entry: entry, added: added) { id in
                    withAnimation { entry.photos.removeAll { $0 == id } }
                }
                .padding(.vertical, 6)
            }
            PhotosPicker(selection: $picked, maxSelectionCount: 10, matching: .images) { [adding] in
                HStack {
                    Label("Add photos", systemImage: "photo.badge.plus")
                    if adding { Spacer(); ProgressView() }
                }
            }
            .disabled(adding)
            if failed > 0 { Text("\(count(failed, "photo", "photos")) couldn't be added.").font(.footnote).foregroundStyle(.red) }
        }
        .onChange(of: picked) {
            guard !picked.isEmpty else { return }
            let items = picked
            picked = []
            failed = 0
            adding = true
            Task {
                for item in items {
                    if let photo = try? await item.loadTransferable(type: Data.self), let small = await Task.detached(operation: { kept(photo) }).value {
                        let id = UUID().uuidString
                        added[id] = small
                        withAnimation { entry.photos.append(id) }
                    } else {
                        failed += 1
                    }
                }
                adding = false
            }
        }
    }
}
