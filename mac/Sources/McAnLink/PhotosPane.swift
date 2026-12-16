import AppKit
import SwiftUI

/// Photos: the phone's recent photos and videos by day. A click previews one
/// on the right; the tick circle or ⌘-click selects, a day's tick selects all
/// of it, then "Download to…" a folder on this Mac or Delete. Dragging one to
/// Finder still works.
struct PhotosPane: View {
    @EnvironmentObject private var model: AppModel
    @State private var targeted = false
    @State private var selected: Set<Int64>
    @State private var choosingFolder = false
    @State private var previewID: Int64?
    @State private var confirmDelete: [Int64]?
    @FocusState private var focused: Bool

    init(selected: Set<Int64> = [], preview: Int64? = nil) {
        _selected = State(initialValue: selected)
        _previewID = State(initialValue: preview)
    }

    struct Day: Identifiable {
        let id: Date
        let photos: [PhotoItem]
    }

    private var days: [Day] {
        let cal = Calendar.current
        var order: [Date] = []
        var byDay: [Date: [PhotoItem]] = [:]
        for p in model.photos {
            let d = cal.startOfDay(for: p.date)
            if byDay[d] == nil { order.append(d) }
            byDay[d, default: []].append(p)
        }
        return order.map { Day(id: $0, photos: byDay[$0] ?? []) }
    }

    private var selectedPhotos: [PhotoItem] { model.photos.filter { selected.contains($0.id) } }

    var body: some View {
        if model.phone == nil {
            Unavailable(title: "Connect a phone", symbol: "photo", message: "Pick your phone in the main window or the menu bar.")
        } else if !model.has("PHOTOS") {
            Unavailable(title: "Photos are off", symbol: "photo", message: "Turn on Photos and files in the phone's Settings.")
        } else {
            VStack(spacing: 0) {
                PaneHeader(title: "Photos") {
                    HStack(spacing: 10) {
                        if !model.photos.isEmpty {
                            let all = selected.count == model.photos.count
                            Button(all ? "Deselect all" : "Select all") {
                                selected = all ? [] : Set(model.photos.map(\.id))
                            }.buttonStyle(PeacockSecondaryButtonStyle())
                        }
                        Button { model.requestPhotos() } label: { Label("Refresh", systemImage: "arrow.clockwise") }.buttonStyle(PeacockSecondaryButtonStyle())
                    }
                }
                Text("Click a photo or video to preview it on the right. Tick its circle or ⌘-click to select several, or tick a date for the whole day. Drag one to Finder to save it there; drop pictures here to add them to the phone.")
                    .font(PFont.caption).foregroundStyle(Peacock.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20).padding(.bottom, 8)
                ResizableSidePane(widthKey: "photosPreviewWidth", defaultWidth: 420, showSide: previewPhoto != nil) {
                    grid
                } side: {
                    if let p = previewPhoto {
                        let index = model.photos.firstIndex { $0.id == p.id }
                        PreviewPane(
                            item: model.previewItem(p), cache: model.previews,
                            load: { model.loadPreview(p) },
                            onDownload: { model.download(model.previewItem(p)) { model.fetchPhoto(p) } },
                            onDelete: model.canDelete ? { confirmDelete = [p.id] } : nil,
                            onClose: { previewID = nil },
                            onPrevious: index.flatMap { $0 > 0 ? { step(-1) } : nil },
                            onNext: index.flatMap { $0 < model.photos.count - 1 ? { step(1) } : nil })
                    }
                }
            }
            .focusable()
            .focusEffectDisabled()
            .focused($focused)
            .onKeyPress(.leftArrow) { step(-1); return .handled }
            .onKeyPress(.rightArrow) { step(1); return .handled }
            .onDeleteCommand { askToDelete() }
            .onAppear { if model.photos.isEmpty { model.requestPhotos() } }
            .onChange(of: model.photos.map(\.id)) { _, ids in
                selected.formIntersection(ids)
                if let id = previewID, !ids.contains(id) { previewID = nil }
            }
            .onExitCommand { if selected.isEmpty { previewID = nil } else { selected = [] } }
            .animation(.easeInOut(duration: 0.2), value: bottomBarVisible)
            .animation(.easeInOut(duration: 0.2), value: previewID == nil)
            .alert(deleteTitle, isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } })) {
                Button("Delete", role: .destructive) {
                    if let ids = confirmDelete {
                        model.deletePhotos(ids)
                        selected.subtract(ids)
                    }
                    confirmDelete = nil
                }
                Button("Cancel", role: .cancel) { confirmDelete = nil }
            } message: {
                Text("They're removed from the phone's gallery. This can't be undone, and the phone may ask you to confirm.")
            }
        }
    }

    private var grid: some View {
        Group {
            if model.photos.isEmpty {
                Unavailable(title: model.photosLoaded ? "No photos" : "Loading", symbol: "photo",
                            message: "Allow Photos and videos on the phone: Settings › Permissions.")
            } else {
                ScrollViewReader { scroller in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 18, pinnedViews: [.sectionHeaders]) {
                            ForEach(days) { daySection($0) }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, bottomBarVisible ? 110 : 20)
                    }
                    .onChange(of: previewID) { _, id in
                        if let id { withAnimation { scroller.scrollTo(id) } }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottom) { bottomBar }
        .overlay { if targeted { DropHint(text: "Add to the phone's gallery") } }
        .onDrop(of: [.fileURL], isTargeted: $targeted) { model.dropToPhone($0, to: .photos) }
    }

    private var previewPhoto: PhotoItem? { previewID.flatMap { id in model.photos.first { $0.id == id } } }

    /// ← and →: the previous or next photo in the preview.
    private func step(_ by: Int) {
        guard let id = previewID, let i = model.photos.firstIndex(where: { $0.id == id }) else { return }
        let j = i + by
        if model.photos.indices.contains(j) { previewID = model.photos[j].id }
    }

    private func askToDelete() {
        guard model.canDelete else { return }
        if !selected.isEmpty { confirmDelete = Array(selected) } else if let id = previewID { confirmDelete = [id] }
    }

    private var deleteTitle: String {
        let ids = confirmDelete ?? []
        let videos = ids.filter { id in model.photos.first { $0.id == id }?.isVideo == true }.count
        let what = videos == ids.count ? "video" : videos == 0 ? "photo" : "item"
        return ids.count == 1 ? "Delete this \(what) from the phone?" : "Delete \(ids.count) \(what)s from the phone?"
    }

    // MARK: Day header

    private func daySection(_ day: Day) -> some View {
        SwiftUI.Section {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 8)], spacing: 8) {
                ForEach(day.photos) { tile($0) }
            }
        } header: { header(day) }
    }

    private func header(_ day: Day) -> some View {
        let ids = day.photos.map(\.id)
        let picked = ids.filter(selected.contains).count
        let all = picked == ids.count, some = picked > 0 && !all
        return HStack(spacing: 12) {
            Button {
                if all { selected.subtract(ids) } else { selected.formUnion(ids) }
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(all || some ? AnyShapeStyle(Peacock.action) : AnyShapeStyle(Color.clear))
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(all || some ? Peacock.goldLight : Peacock.ivory.opacity(0.7), lineWidth: 1.5)
                    if all || some {
                        Image(systemName: all ? "checkmark" : "minus").font(.system(size: 12, weight: .heavy)).foregroundStyle(Peacock.onOrange)
                    }
                }
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(all ? "Deselect this day" : "Select every photo from this day")
            .accessibilityLabel("Select all photos from \(Self.title(day.id))")
            .accessibilityValue(all ? "All selected" : some ? "Some selected" : "None selected")
            Text(Self.title(day.id)).font(.system(size: 19, weight: .semibold, design: .serif))
            if let sub = Self.subtitle(day.id) { Text(sub).font(PFont.caption).foregroundStyle(Peacock.muted) }
            Spacer()
            Text((picked > 0 ? "\(picked) of " : "") + "\(ids.count) photo\(ids.count == 1 ? "" : "s")")
                .font(PFont.caption.monospacedDigit()).foregroundStyle(Peacock.muted)
        }
        .padding(.vertical, 8)
        .background(Peacock.ground.opacity(0.94))
        .overlay(alignment: .bottom) { Rectangle().fill(Peacock.gold.opacity(0.22)).frame(height: 1) }
    }

    static func title(_ day: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(day) { return "Today" }
        if cal.isDateInYesterday(day) { return "Yesterday" }
        if let days = cal.dateComponents([.day], from: day, to: cal.startOfDay(for: Date())).day, days < 7 {
            return day.formatted(.dateTime.weekday(.wide))
        }
        return day.formatted(.dateTime.day().month(.wide).year())
    }

    static func subtitle(_ day: Date) -> String? {
        let cal = Calendar.current
        guard let days = cal.dateComponents([.day], from: day, to: cal.startOfDay(for: Date())).day, days < 7 else { return nil }
        return day.formatted(.dateTime.weekday(.wide).day().month(.wide).year())
    }

    // MARK: Tiles

    private func tile(_ p: PhotoItem) -> some View {
        let on = selected.contains(p.id)
        let shown = previewID == p.id
        let deleting = model.deletingPhotos.contains(p.id)
        // A square from the cell's width; the photo fills and is cropped to it.
        // Sizing from the image instead let tall and wide photos spill over
        // their neighbours and the date headings.
        return Rectangle().fill(Peacock.surface)
            .aspectRatio(1, contentMode: .fit)
            .overlay { if let t = p.thumb { Image(nsImage: t).resizable().scaledToFill() } }
            .clipShape(RoundedRectangle(cornerRadius: on ? 8 : 12))
        .padding(on ? 6 : 0)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(on ? Peacock.orange : shown ? Peacock.tealText : Peacock.gold.opacity(0.3),
                                                                  lineWidth: on || shown ? 2.5 : 1))
        .overlay(alignment: .bottomLeading) {
            if p.isVideo {
                HStack(spacing: 4) {
                    Image(systemName: "play.fill").font(.system(size: 9, weight: .bold))
                    if let d = p.duration { Text(PreviewPane.duration(d)).font(PFont.caption2.monospacedDigit().weight(.semibold)) }
                }
                .foregroundStyle(Peacock.ivory)
                .padding(.horizontal, 7).padding(.vertical, 3)
                .background(Capsule().fill(Peacock.midnight.opacity(0.7)))
                .padding(8)
            }
        }
        .overlay {
            if deleting {
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(Peacock.midnight.opacity(0.6))
                    ProgressView().controlSize(.small)
                }
            }
        }
        .overlay(
            PhoneDragSource(
                name: p.name, image: p.thumb,
                tooltip: "\(p.name) · \(p.date.formatted()) · click to preview, ⌘-click to select, drag to Finder",
                fetch: { [model] in await model.pullPhoto(p.id) },
                onClick: { click(p.id) })
        )
        // Above the drag layer so its clicks reach it.
        .overlay(alignment: .topTrailing) {
            Button { toggle(p.id) } label: {
                ZStack {
                    Circle().fill(on ? AnyShapeStyle(Peacock.action) : AnyShapeStyle(Peacock.midnight.opacity(0.35)))
                    Circle().strokeBorder(on ? Peacock.goldLight : Peacock.ivory.opacity(0.85), lineWidth: 1.5)
                    if on { Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(Peacock.onOrange) }
                }
                .frame(width: 22, height: 22)
                .padding(8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(on || !selected.isEmpty ? 1 : 0.75)
            .help(on ? "Deselect" : "Select")
        }
        .id(p.id)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(p.name + (p.isVideo ? ", video" : ""))
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
        .accessibilityAction { previewID = p.id }
        .accessibilityAction(named: on ? "Deselect" : "Select") { toggle(p.id) }
    }

    /// A click previews; ⌘-click adds to or removes from the selection.
    private func click(_ id: Int64) {
        focused = true
        if NSEvent.modifierFlags.contains(.command) { toggle(id) } else { previewID = id }
    }

    private func toggle(_ id: Int64) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    // MARK: Bottom bar

    private var bottomBarVisible: Bool { !selected.isEmpty || model.photoDownload != nil }

    @ViewBuilder private var bottomBar: some View {
        Group {
            if let d = model.photoDownload {
                if d.finished { doneBar(d) } else { progressBar(d) }
            } else if !selected.isEmpty {
                selectionBar
            }
        }
        .padding(.horizontal, 20).padding(.bottom, 16)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func bar<Content: View>(tint: Color = Peacock.teal, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 14) { content() }
            .padding(.horizontal, 18).padding(.vertical, 12)
            .background(LinearGradient(colors: [tint.opacity(0.96), Peacock.blue.opacity(0.97)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Peacock.gold.opacity(0.6)))
            .shadow(color: .black.opacity(0.4), radius: 16, y: 8)
            .shadow(color: Peacock.orange.opacity(0.15), radius: 14)
            .foregroundStyle(Peacock.onHero)
    }

    private var selectionBar: some View {
        let bytes = selectedPhotos.reduce(Int64(0)) { $0 + $1.size }
        return bar {
            Peacock.FeatherEye().frame(height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text("\(selected.count) item\(selected.count == 1 ? "" : "s") selected").font(PFont.headline)
                Text(bytes > 0 ? "\(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)) · full resolution, original names and dates"
                               : "Full resolution, original names and dates")
                    .font(PFont.caption.monospacedDigit()).foregroundStyle(Peacock.onHero.opacity(0.8))
            }
            Spacer(minLength: 8)
            Button("Clear") { selected = [] }.buttonStyle(PeacockSecondaryButtonStyle()).help("Clear the selection (Esc)")
            if model.canDelete {
                Button(role: .destructive) { confirmDelete = Array(selected) } label: { Label("Delete", systemImage: "trash") }
                    .buttonStyle(PeacockSecondaryButtonStyle())
                    .help("Delete from the phone (⌫)")
            }
            Button { choosingFolder = true } label: { Label("Download to…", systemImage: "folder.badge.plus") }
                .buttonStyle(PeacockPrimaryButtonStyle())
                .popover(isPresented: $choosingFolder, arrowEdge: .top) { folderMenu }
        }
    }

    private var folderMenu: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("RECENT FOLDERS").font(PFont.caption.weight(.bold)).tracking(0.8).foregroundStyle(Peacock.goldLight)
                .padding(.horizontal, 10).padding(.top, 4).padding(.bottom, 4)
            ForEach(Array(model.recentPhotoFolders.enumerated()), id: \.element) { i, url in
                folderRow(icon: "folder.fill", tint: i == 0 ? Peacock.orangeText : Peacock.tealText,
                          title: url.lastPathComponent, detail: AppModel.shortPath(url), highlight: i == 0) { start(url) }
            }
            Divider().overlay(Peacock.gold.opacity(0.3)).padding(.vertical, 4)
            folderRow(icon: "folder.badge.plus", tint: Peacock.goldLight, title: "Choose a folder…", detail: "Pick any folder, or make a new one", highlight: false) {
                choosingFolder = false
                let photos = selectedPhotos
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    model.choosePhotoFolder { folder in
                        model.downloadPhotos(photos, to: folder)
                        selected = []
                    }
                }
            }
        }
        .padding(8)
        .frame(width: 300)
        .background(Peacock.surface)
    }

    private func folderRow(icon: String, tint: Color, title: String, detail: String, highlight: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).foregroundStyle(tint).frame(width: 20)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(PFont.callout.weight(.semibold)).foregroundStyle(Peacock.ivory)
                    Text(detail).font(PFont.caption).foregroundStyle(Peacock.muted).lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10).frame(minHeight: 42)
            .background(highlight ? Peacock.orange.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(highlight ? Peacock.orange.opacity(0.45) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func start(_ folder: URL) {
        choosingFolder = false
        model.downloadPhotos(selectedPhotos, to: folder)
        selected = []
    }

    private func progressBar(_ d: PhotoDownload) -> some View {
        bar {
            Peacock.FeatherEye().frame(height: 28)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Downloading \(d.total) photo\(d.total == 1 ? "" : "s")").font(PFont.headline)
                    Text("to \(AppModel.shortPath(d.folder))").font(PFont.caption).foregroundStyle(Peacock.onHero.opacity(0.8))
                    Spacer()
                    Text("\(d.done + d.failed.count) of \(d.total)").font(PFont.callout.monospacedDigit().weight(.bold)).foregroundStyle(Peacock.goldLight)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Peacock.midnight.opacity(0.55))
                        Capsule()
                            .fill(LinearGradient(colors: [Peacock.feather, Peacock.gold, Peacock.orange], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(8, geo.size.width * d.progress))
                            .shadow(color: Peacock.orange.opacity(0.5), radius: 5)
                    }
                }
                .frame(height: 8)
                .accessibilityElement()
                .accessibilityLabel("Download progress")
                .accessibilityValue("\(d.done + d.failed.count) of \(d.total)")
                HStack {
                    Text(d.current).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    if d.totalBytes > 0 {
                        Text("\(ByteCountFormatter.string(fromByteCount: d.doneBytes, countStyle: .file)) of \(ByteCountFormatter.string(fromByteCount: d.totalBytes, countStyle: .file))")
                    }
                }
                .font(PFont.caption.monospacedDigit()).foregroundStyle(Peacock.onHero.opacity(0.8))
            }
            Button("Cancel") { model.cancelPhotoDownload() }.buttonStyle(PeacockSecondaryButtonStyle())
        }
    }

    private func doneBar(_ d: PhotoDownload) -> some View {
        bar(tint: d.failed.isEmpty ? Peacock.feather : Peacock.teal) {
            Image(systemName: d.failed.isEmpty ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 26)).foregroundStyle(d.failed.isEmpty ? Peacock.ivory : Peacock.goldLight)
            VStack(alignment: .leading, spacing: 1) {
                Text(d.cancelled ? "Stopped: \(d.done) of \(d.total) saved"
                     : d.failed.isEmpty ? "\(d.done) photo\(d.done == 1 ? "" : "s") saved"
                     : "\(d.done) of \(d.total) saved. \(d.failed.count) couldn't be fetched from the phone.")
                    .font(PFont.headline)
                Text("\(AppModel.shortPath(d.folder))" + (d.doneBytes > 0 ? " · \(ByteCountFormatter.string(fromByteCount: d.doneBytes, countStyle: .file))" : ""))
                    .font(PFont.caption).foregroundStyle(Peacock.onHero.opacity(0.8))
            }
            Spacer(minLength: 8)
            if !d.failed.isEmpty && !d.cancelled {
                Button("Try again") { model.retryFailedPhotos() }.buttonStyle(PeacockSecondaryButtonStyle())
            }
            Button("Done") { model.photoDownload = nil }.buttonStyle(PeacockSecondaryButtonStyle())
            Button("Show in Finder") { model.showDownloadedPhotos() }.buttonStyle(PeacockPrimaryButtonStyle())
        }
    }
}
