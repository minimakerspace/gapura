import Combine
import Foundation
import Network
import WebKit

@MainActor
final class DeviceWebSession: NSObject, ObservableObject, WKNavigationDelegate {
    enum Phase: Equatable {
        case ready
        case loading
        case active
        case networkChanged
        case failed(String)
    }

    @Published private(set) var phase: Phase = .ready
    @Published private(set) var webView: WKWebView?
    @Published private(set) var blockedLink = false

    private let address: DeviceAddress
    private var timeout: Task<Void, Never>?
    private var monitor: NWPathMonitor?
    private var monitorID: UUID?
    private var lastPath: NetworkSnapshot?

    init(address: DeviceAddress) {
        self.address = address
        super.init()
    }

    func open() {
        close()
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = self
        webView = view
        loading(view)
        view.load(URLRequest(url: address.url))
    }

    func close() {
        timeout?.cancel()
        timeout = nil
        let previous = webView
        webView = nil
        previous?.navigationDelegate = nil
        previous?.stopLoading()
        blockedLink = false
        phase = .ready
    }

    func startMonitoring() {
        guard monitor == nil else { return }
        let monitor = NWPathMonitor()
        let id = UUID()
        monitorID = id
        monitor.pathUpdateHandler = { [weak self] path in
            let observed = NetworkSnapshot(path)
            Task { @MainActor [weak self] in
                self?.networkUpdated(observed, monitorID: id)
            }
        }
        self.monitor = monitor
        monitor.start(queue: DispatchQueue(label: "gapura.network-path"))
    }

    func stopMonitoring() {
        monitorID = nil
        monitor?.cancel()
        monitor = nil
        lastPath = nil
        close()
    }

    func dismissBlockedLink() {
        blockedLink = false
    }

    private func networkUpdated(_ observed: NetworkSnapshot, monitorID id: UUID) {
        guard monitorID == id else { return }
        let previous = lastPath
        lastPath = observed
        guard webView != nil, let previous, previous != observed else { return }
        close()
        phase = .networkChanged
    }

    private func loading(_ view: WKWebView) {
        phase = .loading
        blockedLink = false
        timeout?.cancel()
        timeout = Task { @MainActor [weak self, weak view] in
            do {
                try await Task.sleep(for: .seconds(30))
            } catch {
                return
            }
            guard let self, let view else { return }
            self.fail(view, message: "The device took too long to respond. Check the network and try again.")
        }
    }

    private func fail(_ view: WKWebView, message: String) {
        guard webView === view else { return }
        close()
        phase = .failed(message)
    }

    private func blockNavigation(in view: WKWebView) {
        if phase == .active {
            blockedLink = true
        } else {
            fail(view, message: "The page sent you to a different address. Save that address to open it in Gapura.")
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard self.webView === webView else {
            decisionHandler(.cancel)
            return
        }
        if navigationAction.targetFrame?.isMainFrame == false {
            decisionHandler(.allow)
            return
        }
        guard let url = navigationAction.request.url, address.hasSameOrigin(as: url) else {
            decisionHandler(.cancel)
            blockNavigation(in: webView)
            return
        }

        if navigationAction.targetFrame == nil {
            decisionHandler(.cancel)
            if navigationAction.navigationType == .linkActivated, navigationAction.request.httpMethod == "GET" {
                webView.load(navigationAction.request)
            }
        } else {
            decisionHandler(.allow)
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        guard self.webView === webView else {
            decisionHandler(.cancel)
            return
        }
        guard navigationResponse.isForMainFrame else {
            decisionHandler(.allow)
            return
        }
        guard let url = navigationResponse.response.url, address.hasSameOrigin(as: url) else {
            decisionHandler(.cancel)
            fail(webView, message: "The device redirected to another address. Save that address to open it in Gapura.")
            return
        }
        if let response = navigationResponse.response as? HTTPURLResponse, response.statusCode >= 400 {
            decisionHandler(.cancel)
            fail(webView, message: "The device returned HTTP \(response.statusCode). Check its address or sign-in requirements.")
        } else {
            decisionHandler(.allow)
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        guard self.webView === webView else { return }
        loading(webView)
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        guard self.webView === webView else { return }
        guard let url = webView.url, address.hasSameOrigin(as: url) else {
            fail(webView, message: "The page uses a different address. Save that address to open it in Gapura.")
            return
        }
        timeout?.cancel()
        timeout = nil
        phase = .active
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        navigationFailed(webView, error: error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        navigationFailed(webView, error: error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        fail(webView, message: "The device page stopped. Open a new session to try again.")
    }

    private func navigationFailed(_ view: WKWebView, error: Error) {
        let failure = error as NSError
        if failure.domain == NSURLErrorDomain {
            switch failure.code {
            case NSURLErrorCancelled:
                return
            case NSURLErrorAppTransportSecurityRequiresSecureConnection:
                fail(view, message: "Use HTTPS or a private IP address or .local name for local HTTP.")
                return
            case NSURLErrorSecureConnectionFailed,
                 NSURLErrorServerCertificateHasBadDate,
                 NSURLErrorServerCertificateUntrusted,
                 NSURLErrorServerCertificateHasUnknownRoot,
                 NSURLErrorServerCertificateNotYetValid:
                fail(view, message: "Check that the device’s HTTPS certificate is valid for this address and trusted by iOS.")
                return
            default:
                break
            }
        }
        fail(view, message: "Check the device address and the phone’s Wi-Fi connection, then try again.")
    }
}

private struct NetworkSnapshot: Equatable, Sendable {
    let available: Bool
    let interfaces: [String]

    init(_ path: NWPath) {
        available = path.status == .satisfied
        interfaces = path.availableInterfaces
            .filter { path.usesInterfaceType($0.type) }
            .map(\.name)
            .sorted()
    }
}
