# iOS prototype

The SwiftUI app keeps a local library of named device addresses and opens each visit in a separate `WKWebView` session.

## Open the project

Open [Gapura.xcodeproj](../ios/Gapura.xcodeproj) with Xcode 15 or later. Select the **Gapura** scheme and an iOS 17 or later destination. For a physical iPhone, select a development team under **Signing & Capabilities**.

## Open a device

1. Join the hardware’s Wi-Fi access point or a LAN that can reach it in iOS Settings.
2. In Gapura, choose **Add device** and enter a name and a full address, such as `http://192.168.4.1/` or `http://controller.local:8080/ui/`.
3. Open the saved device. For local HTTP, confirm that you are on the intended network. The project enables local hostnames and private, link-local, and loopback IP ranges in App Transport Security. Use HTTPS for other hostnames. [Apple App Transport Security guidance](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity/nsexceptiondomains)
4. Swipe a device row or touch and hold it to edit or remove the entry.

Each open or retry uses a fresh `WKWebsiteDataStore.nonPersistent()` store. WebKit uses system certificate validation and keeps the displayed page on the saved origin. Gapura closes the session on a detected network path change or when the app leaves the foreground. [Apple website data stores](https://developer.apple.com/documentation/webkit/wkwebsitedatastore)

## Acceptance tests

| Check | Expected result |
| --- | --- |
| Save, edit, and delete profiles | Changes survive app relaunch. Invalid URLs get actionable feedback. Two entries with the same URL remain independently editable. |
| Open existing device pages | A private-IP HTTP page and a `.local` page with a custom port render on the intended networks. Test HTTPS using a certificate the iPhone trusts. The page's read-only status and WebSocket updates work where supported by the firmware. |
| Respect navigation and TLS boundaries | A same-origin link works. Save a cross-origin destination as a separate address to open it. A bad certificate produces a connection error. |
| Switch between two devices at `192.168.4.1` | Open fixture A and set a known cookie and `localStorage` value. Join fixture B's access point and open its profile. B shows its own page, the first request to B carries no A cookie, and B starts without A's stored value. |
| Lose the network and reconnect | After a detected disconnect, the old controls disappear. Retry loads the saved URL in a fresh session, with no form resubmission from the old page. |
| Open with no internet access | A fully local fixture renders with its assets and shows current device state over the local network. |

Record the iPhone model, iOS version, firmware version, and network setup for each run.

## Later milestones

- Add URL QR pairing and Bonjour discovery using `NWBrowser`. Declare the specific Bonjour service types and test the native local-network permission flow on a physical iPhone. [Apple local network privacy](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)
- Prototype user-approved hotspot joining with `NEHotspotConfigurationManager` and the Hotspot Configuration capability. Confirm device reachability after joining. [Apple Wi-Fi configuration](https://developer.apple.com/documentation/networkextension/nehotspotconfigurationmanager)
- Evaluate persistent WebKit stores per verified device and measure whether they reduce repeat asset transfers. Keep unauthenticated devices on isolated temporary sessions. [Cache and identity design](architecture.md#http-caching)
