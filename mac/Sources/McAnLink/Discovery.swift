import Foundation
import Network

/// Browses Bonjour for `_mcanlink._tcp` services advertised by phones.
///
/// On macOS 15+ the first browse triggers the Local Network privacy prompt;
/// Info.plist must carry NSLocalNetworkUsageDescription and list the
/// service type under NSBonjourServices when the app is bundled.
///
/// Concurrency: `onUpdate` is set once before `start()`, and browser callbacks
/// run on the private serial `queue`, so the class is safe to capture in
/// Network.framework's `@Sendable` handlers.
final class Discovery: @unchecked Sendable {
    static let serviceType = "_mcanlink._tcp"

    var onUpdate: (([DiscoveredPhone]) -> Void)?

    private var browser: NWBrowser?
    private let queue = DispatchQueue(label: "dev.mcanlink.discovery")

    func start() {
        let parameters = NWParameters()
        parameters.includePeerToPeer = true
        // With TXT records, so the phone's device id (TXT "id") is known before connecting.
        let browser = NWBrowser(for: .bonjourWithTXTRecord(type: Self.serviceType, domain: nil), using: parameters)
        browser.stateUpdateHandler = { state in
            if case .failed(let error) = state {
                NSLog("Discovery failed: \(error)")
            }
        }
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            let phones = results.compactMap { result -> DiscoveredPhone? in
                guard case .service(let name, _, _, _) = result.endpoint else { return nil }
                var id = name
                if case .bonjour(let txt) = result.metadata, let advertised = txt.dictionary["id"], !advertised.isEmpty {
                    id = advertised
                }
                let display = name.hasPrefix("McAnLink ") ? String(name.dropFirst("McAnLink ".count)) : name
                return DiscoveredPhone(id: id, name: display, endpoint: result.endpoint)
            }
            .sorted { $0.name < $1.name }
            self?.onUpdate?(phones)
        }
        browser.start(queue: queue)
        self.browser = browser
    }

    func stop() {
        browser?.cancel()
        browser = nil
    }
}
