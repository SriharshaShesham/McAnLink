import AppKit
import Foundation

/// Checks the public releases repo for a newer Mac app, asks, then downloads
/// it, swaps it in place of the running app and relaunches. Nothing goes to
/// the browser. Stable follows the latest release; with Nightly builds on, the
/// newest of the recent releases and pre-releases. Release notes carry
/// "Build: N", compared with this app's CFBundleVersion.
@MainActor
final class Updater: ObservableObject {
    struct Release: Equatable {
        let version: String
        let notes: String
        let zip: URL
        let build: Int?
    }

    static let repo = "SriharshaShesham/McAnLink"
    @Published var available: Release?
    @Published var status: String?
    @Published var installing = false
    @Published var nightly: Bool {
        didSet { UserDefaults.standard.set(nightly, forKey: "nightlyUpdates"); Task { await check(userInitiated: false) } }
    }
    private var timer: Timer?

    init() { nightly = UserDefaults.standard.bool(forKey: "nightlyUpdates") }

    var currentVersion: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0" }
    var currentBuild: Int { Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "") ?? 0 }
    var versionLabel: String {
        let channel = Bundle.main.infoDictionary?["McAnLinkChannel"] as? String
        return "\(currentVersion) (build \(currentBuild)\(channel == "nightly" ? ", nightly" : ""))"
    }

    func start() {
        Task { await check(userInitiated: false) }
        timer = Timer.scheduledTimer(withTimeInterval: 2 * 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.check(userInitiated: false) }
        }
    }

    func check(userInitiated: Bool) async {
        status = "Checking…"
        let path = nightly ? "releases?per_page=20" : "releases/latest"
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repo)/\(path)")!)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("McAnLink-Updater", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200 else {
                status = code == 404 ? "No release published yet" : "GitHub answered \(code)"
                return
            }
            let json = try JSONSerialization.jsonObject(with: data)
            let list = (json as? [[String: Any]]) ?? [(json as? [String: Any]) ?? [:]]
            let best = list.filter { $0["draft"] as? Bool != true }.compactMap(Self.release(from:))
                .max { ($0.build ?? 0, $0.version) < ($1.build ?? 0, $1.version) }
            guard let best, isNewer(best) else {
                available = nil
                status = "You have the latest version"
                return
            }
            let isFresh = available != best
            available = best
            status = "Version \(best.version) is available"
            // Like the phone: a notification once per new version; clicking it shows the notes.
            if isFresh && !userInitiated && UserDefaults.standard.string(forKey: "updatePrompted") != best.version {
                UserDefaults.standard.set(best.version, forKey: "updatePrompted")
                MacNotifications.shared.updateAvailable(version: best.version, notes: best.notes)
            }
        } catch {
            status = "Couldn't reach GitHub"
        }
    }

    private func isNewer(_ r: Release) -> Bool {
        if let b = r.build { return b > currentBuild }
        return r.version.compare(currentVersion, options: .numeric) == .orderedDescending
    }

    nonisolated private static func release(from json: [String: Any]) -> Release? {
        guard let assets = json["assets"] as? [[String: Any]],
              let zip = assets.first(where: { (($0["name"] as? String) ?? "").lowercased().hasSuffix("macos.zip") }),
              let s = zip["browser_download_url"] as? String, let url = URL(string: s) else { return nil }
        let body = (json["body"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        var build: Int?
        var notes: [String] = []
        for line in body.components(separatedBy: .newlines) {
            let t = line.trimmingCharacters(in: CharacterSet(charactersIn: " *_-#"))
            if t.lowercased().hasPrefix("build"), let n = Int(t.drop(while: { !$0.isNumber }).prefix(while: \.isNumber)) {
                build = n
            } else {
                notes.append(line)
            }
        }
        let name = (json["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? (json["tag_name"] as? String ?? "")
        let version = name.replacingOccurrences(of: "McAnLink ", with: "").trimmingCharacters(in: CharacterSet(charactersIn: "v "))
        return Release(version: version, notes: notes.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines), zip: url, build: build)
    }

    /// The "Update available" question, with the notes.
    func prompt(_ r: Release) {
        let alert = NSAlert()
        alert.messageText = "McAnLink \(r.version) is available"
        alert.informativeText = "You have \(versionLabel).\n\n" + String(r.notes.prefix(1200))
        alert.addButton(withTitle: "Update Now")
        alert.addButton(withTitle: "Later")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn { Task { await install() } }
    }

    /// Downloads the zip, unpacks it, replaces this app when it quits, and relaunches.
    func install() async {
        guard let r = available, !installing else { return }
        installing = true
        MacNotifications.shared.clearUpdate()
        status = "Downloading \(r.version)…"
        defer { installing = false }
        do {
            let (file, _) = try await URLSession.shared.download(from: r.zip)
            let work = FileManager.default.temporaryDirectory.appendingPathComponent("McAnLink-update-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
            let zip = work.appendingPathComponent("update.zip")
            try FileManager.default.moveItem(at: file, to: zip)
            let unzip = runTool("/usr/bin/ditto", ["-x", "-k", zip.path, work.path], timeout: 120)
            let newApp = work.appendingPathComponent("McAnLink.app")
            guard unzip.status == 0, FileManager.default.fileExists(atPath: newApp.path) else {
                status = "The download didn't contain the app"; return
            }
            _ = runTool("/usr/bin/xattr", ["-dr", "com.apple.quarantine", newApp.path])
            let target = Bundle.main.bundleURL
            let script = work.appendingPathComponent("swap.sh")
            try """
            #!/bin/sh
            while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.2; done
            rm -rf "\(target.path).old"
            mv "\(target.path)" "\(target.path).old" && mv "\(newApp.path)" "\(target.path)" && rm -rf "\(target.path).old"
            open "\(target.path)"
            """.write(to: script, atomically: true, encoding: .utf8)
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/sh")
            p.arguments = [script.path]
            try p.run()
            status = "Restarting to finish the update…"
            NSApp.terminate(nil)
        } catch {
            status = "Update failed: \(error.localizedDescription)"
        }
    }
}
