import AppKit
import Foundation

/// A "Download to…" run from Photos: the selected originals, one after another,
/// into a folder on this Mac.
struct PhotoDownload {
    let folder: URL
    let total: Int
    let totalBytes: Int64
    var done = 0
    var doneBytes: Int64 = 0
    var current = ""
    var saved: [URL] = []
    var failed: [PhotoItem] = []
    var finished = false
    var cancelled = false

    var progress: Double { total > 0 ? Double(done + failed.count) / Double(total) : 1 }
}

extension AppModel {
    private static let recentKey = "photoDownloadFolders"

    /// Folders used before, newest first; Downloads/McAnLink when none.
    var recentPhotoFolders: [URL] {
        let saved = (UserDefaults.standard.stringArray(forKey: Self.recentKey) ?? [])
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
            .filter { var dir: ObjCBool = false; return FileManager.default.fileExists(atPath: $0.path, isDirectory: &dir) && dir.boolValue }
        var list = saved
        let fallback = TransferManager.folder
        if !list.contains(where: { $0.standardizedFileURL == fallback.standardizedFileURL }) { list.append(fallback) }
        return Array(list.prefix(4))
    }

    /// "Pictures › Goa trip": the folder and its parent, home-relative.
    static func shortPath(_ url: URL) -> String {
        let parent = url.deletingLastPathComponent()
        if parent.path == NSHomeDirectory() || url.path == NSHomeDirectory() { return url.lastPathComponent }
        return "\(parent.lastPathComponent) › \(url.lastPathComponent)"
    }

    private func remember(_ folder: URL) {
        var paths = UserDefaults.standard.stringArray(forKey: Self.recentKey) ?? []
        paths.removeAll { $0 == folder.path }
        paths.insert(folder.path, at: 0)
        UserDefaults.standard.set(Array(paths.prefix(6)), forKey: Self.recentKey)
    }

    /// The Mac's folder picker, starting at the last folder used.
    func choosePhotoFolder(then: @escaping (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Download Here"
        panel.message = "Choose where to save the photos"
        panel.directoryURL = recentPhotoFolders.first
        let done: (NSApplication.ModalResponse) -> Void = { response in
            if response == .OK, let url = panel.url { then(url) }
        }
        if let window = NSApp.keyWindow { panel.beginSheetModal(for: window, completionHandler: done) }
        else { done(panel.runModal()) }
    }

    /// Saves the originals of [photos] into [folder], keeping names and dates.
    /// Names already there get " 2", " 3"… so nothing is overwritten.
    func downloadPhotos(_ photos: [PhotoItem], to folder: URL) {
        guard !photos.isEmpty, photoDownload.map({ $0.finished }) ?? true else { return }
        remember(folder)
        photoDownload = PhotoDownload(folder: folder, total: photos.count, totalBytes: photos.reduce(0) { $0 + $1.size })
        photoDownloadTask = Task { [weak self] in
            for p in photos {
                guard let self, !Task.isCancelled, self.phone != nil else { break }
                self.photoDownload?.current = p.name
                if let temp = await self.pullPhoto(p.id, timeout: 180), let url = Self.place(temp, named: p.name, in: folder, date: p.date) {
                    self.photoDownload?.saved.append(url)
                    self.photoDownload?.done += 1
                    self.photoDownload?.doneBytes += p.size
                } else if !Task.isCancelled {
                    self.photoDownload?.failed.append(p)
                }
            }
            guard let self else { return }
            self.photoDownload?.finished = true
            self.photoDownload?.current = ""
            self.photoDownloadTask = nil
            guard let d = self.photoDownload, !d.cancelled else { return }
            if !NSApp.isActive {
                let what = d.failed.isEmpty ? "\(d.done) item\(d.done == 1 ? "" : "s") saved" : "\(d.done) of \(d.total) saved"
                MacNotifications.shared.simple(id: "photos-download", title: what, body: "In \(Self.shortPath(d.folder))", url: d.folder)
            }
        }
    }

    func cancelPhotoDownload() {
        photoDownload?.cancelled = true
        photoDownloadTask?.cancel()
        photoDownloadTask = nil
        photoDownload?.finished = true
    }

    func retryFailedPhotos() {
        guard let d = photoDownload, d.finished, !d.failed.isEmpty else { return }
        photoDownload = nil
        downloadPhotos(d.failed, to: d.folder)
    }

    func showDownloadedPhotos() {
        guard let d = photoDownload else { return }
        if d.saved.isEmpty { NSWorkspace.shared.open(d.folder) } else { NSWorkspace.shared.activateFileViewerSelecting(d.saved) }
        photoDownload = nil
    }

    /// Moves a fetched temp file into [folder] under a free name and stamps
    /// it with the date the photo was taken.
    nonisolated static func place(_ temp: URL, named name: String, in folder: URL, date: Date) -> URL? {
        let fm = FileManager.default
        let safe = name.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: ":", with: "_")
        let base = (safe as NSString).deletingPathExtension, ext = (safe as NSString).pathExtension
        var url = folder.appendingPathComponent(safe)
        var n = 2
        while fm.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
            n += 1
        }
        do {
            try fm.moveItem(at: temp, to: url)
        } catch {
            guard (try? fm.copyItem(at: temp, to: url)) != nil else { return nil }
            try? fm.removeItem(at: temp)
        }
        if date.timeIntervalSince1970 > 0 {
            try? fm.setAttributes([.creationDate: date, .modificationDate: date], ofItemAtPath: url.path)
        }
        return url
    }
}
