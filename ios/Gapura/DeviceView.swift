import SwiftUI
import WebKit

@MainActor
struct DeviceView: View {
    let device: SavedDevice

    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var session: DeviceWebSession
    @State private var confirmingHTTP = false
    @State private var requestedFirstOpen = false

    init(device: SavedDevice) {
        self.device = device
        _session = StateObject(wrappedValue: DeviceWebSession(address: device.address))
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(device.address.url.absoluteString)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.bar)

            if session.blockedLink {
                HStack {
                    Text("Save the other web address to open it in Gapura.")
                        .font(.footnote)
                    Spacer()
                    Button("Dismiss", action: session.dismissBlockedLink)
                        .font(.footnote)
                }
                .padding()
                .background(.thinMaterial)
            }

            ZStack {
                if let webView = session.webView {
                    DeviceWebContent(webView: webView)
                        .id(ObjectIdentifier(webView))
                        .opacity(session.phase == .active ? 1 : 0)
                        .allowsHitTesting(session.phase == .active)
                        .accessibilityHidden(session.phase != .active)
                }
                switch session.phase {
                case .ready:
                    connectionMessage(
                        "Connect to the device",
                        "Join the device’s Wi-Fi network or a LAN that can reach it, then open the interface.",
                        systemImage: "wifi",
                        action: "Open device"
                    )
                case .loading:
                    ProgressView("Opening device…")
                case .active:
                    EmptyView()
                case .networkChanged:
                    connectionMessage(
                        "Network changed",
                        "Check that you’re on the intended device network, then open a fresh session.",
                        systemImage: "wifi.exclamationmark",
                        action: "Open device"
                    )
                case let .failed(message):
                    connectionMessage(
                        "Couldn’t open the device",
                        message,
                        systemImage: "exclamationmark.circle",
                        action: "Try again"
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle(device.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            session.startMonitoring()
            if !requestedFirstOpen {
                requestedFirstOpen = true
                requestOpen()
            }
        }
        .onDisappear { session.stopMonitoring() }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active {
                confirmingHTTP = false
                if session.webView != nil { session.close() }
            }
        }
        .alert("Open over HTTP?", isPresented: $confirmingHTTP) {
            Button("Cancel", role: .cancel) {}
            Button("Open", action: session.open)
        } message: {
            Text("\(device.address.url.absoluteString)\n\nHTTP is unencrypted. Confirm you’re on the intended device network before opening it.")
        }
    }

    private func requestOpen() {
        if device.address.usesHTTP {
            confirmingHTTP = true
        } else {
            session.open()
        }
    }

    private func connectionMessage(
        _ title: String, _ detail: String, systemImage: String, action: String
    ) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(detail)
        } actions: {
            Button(action, action: requestOpen)
                .buttonStyle(.borderedProminent)
        }
    }
}

@MainActor
private struct DeviceWebContent: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView { webView }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
