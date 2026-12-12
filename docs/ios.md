# iOS prototype plan

The first iOS milestone is a SwiftUI device library and an on-demand `WKWebView` for the selected device. Build with Apple frameworks and keep one device WebView active at a time.

## Prerequisites

- A Mac with full Xcode and an iOS SDK. Use **iOS 17** as the proposed deployment baseline and review it before release. The baseline also makes WebKit's identified website data stores available for the later persistent-session work. [Apple WebKit API](https://developer.apple.com/documentation/webkit/wkwebsitedatastore/init%28foridentifier%3A%29)
- A physical iPhone for access-point, network-change, and permission testing. Select a signing team for physical-device builds when the target is created. Use a simulator for basic SwiftUI and profile-management checks.
- A working device webpage for the basic setup. For the shared-IP check, prepare two fixtures on separate access points, each serving its own page at `http://192.168.4.1/`. [Hardware compatibility guide](hardware-compatibility.md)

## First milestone

1. Create a native SwiftUI app target under `ios/` with an empty state and a saved device list.
2. Add, edit, delete, and reopen profiles with a display name and a full HTTP or HTTPS address. Validate the scheme and host, reject embedded credentials, and keep separate entries for devices that share a URL.
3. Persist the device list locally. Have the user join the intended Wi-Fi network in Settings and confirm any use of local HTTP in the app. Verify `.local` hostnames and private IPs on a physical iPhone before settling on the narrowest App Transport Security settings that support them. [Apple App Transport Security guidance](https://developer.apple.com/documentation/bundleresources/information-property-list/nsapptransportsecurity/nsallowslocalnetworking)
4. Open the profile in a `WKWebView` configured with `WKWebsiteDataStore.nonPersistent()`. Keep website data in memory for the current session and create a fresh store on a new open. Show the device name, progress, and an actionable failure state. [Apple website data stores](https://developer.apple.com/documentation/webkit/wkwebsitedatastore)
5. On a detected disconnect, take the device controls out of view. Ask the user to check the network and retry with the saved URL. Require a fresh open when the app returns from the background and continuity is uncertain. See [device profiles and web sessions](architecture.md#device-profiles-and-web-sessions).

## Acceptance tests

| Check | Expected result |
| --- | --- |
| Save, edit, and delete profiles | Changes survive app relaunch. Invalid URLs get actionable feedback. Two entries with the same URL remain independently editable. |
| Open existing device pages | A private-IP HTTP page and a `.local` page with a custom port render on the intended networks. Test HTTPS using a certificate the iPhone trusts. The page's read-only status and WebSocket updates work where supported by the firmware. |
| Respect navigation and TLS boundaries | A same-origin link works. A cross-origin destination requires a separate user choice. A bad certificate produces a connection error. |
| Switch between two devices at `192.168.4.1` | Open fixture A and set a known cookie and `localStorage` value. Join fixture B's access point and open its profile. B shows its own page, the first request to B carries no A cookie, and B starts without A's stored value. |
| Lose the network and reconnect | After a detected disconnect, the old controls disappear. Retry loads the saved URL in a fresh session, with no form resubmission from the old page. |
| Open with no internet access | A fully local fixture renders with its assets and shows current device state over the local network. |

Record the iPhone model, iOS version, firmware version, and network setup for each run.

## Later milestones

- Add URL QR pairing and Bonjour discovery using `NWBrowser`. Declare the specific Bonjour service types and test the native local-network permission flow on a physical iPhone. [Apple local network privacy](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)
- Prototype user-approved hotspot joining with `NEHotspotConfigurationManager` and the Hotspot Configuration capability. Confirm device reachability after joining. [Apple Wi-Fi configuration](https://developer.apple.com/documentation/networkextension/nehotspotconfigurationmanager)
- Evaluate persistent WebKit stores per verified device and measure whether they reduce repeat asset transfers. Keep unauthenticated devices on isolated temporary sessions. [Cache and identity design](architecture.md#http-caching)
