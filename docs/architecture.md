# Gapura architecture

Gapura opens the hardware's existing webpage in the operating system's WebView. The native app manages saved devices and connection state. The web interface communicates directly with the hardware using its existing HTTP, HTTPS, or WebSocket endpoints.

## Responsibilities

| Component | Responsibility |
| --- | --- |
| Device library | Save a profile ID, display name, and web address. Optional network information helps the user select the right device. |
| Native session | Validate the address, open the selected device, and show loading, connected, and disconnected states. |
| WebView | Render the device's HTML, CSS, and JavaScript using the original web origin and the browser's security rules. Keep native functions such as Wi-Fi joining in the app's own controls. |
| Device firmware | Serve the UI and APIs, enforce authentication and interlocks, and handle connection loss safely. |

The initial flow uses manual Wi-Fi selection and an explicit HTTP or HTTPS URL. QR pairing, service discovery, and assisted Wi-Fi joining can feed the same device library in later milestones.

## Device profiles and web sessions

Two devices on separate Wi-Fi access points can both use `http://192.168.4.1/`. The app gives each saved device its own ID, even when their URLs match. The ID identifies a library entry. An IP address, service name, or Wi-Fi SSID can help the user find a device, while authenticating a physical device requires stronger evidence.

1. The user joins the intended network and opens its saved profile. Show the profile name and address so the user can check the selection.
2. Create a WebView with a fresh, isolated website data store for the initial release. Keep its cookies, local storage, and cache within that session.
3. Load the selected URL and keep navigation within its origin by default. Require an explicit decision for a destination on another origin and keep normal TLS validation in place.
4. On a detected disconnect or network change, discard the active WebView and show the connection state. A user-initiated retry starts a fresh session at the saved address. Control requests and WebSocket messages belong to the session that sent them.

For a future persistent session, verify the expected device before opening its saved data store. A trusted HTTPS identity can support this check when it is bound to a specific device. For unauthenticated HTTP, the user confirms the intended network and opens a fresh session. Clear associated website data when the user changes the endpoint or deletes the profile.

## HTTP caching

Start with the WebView's HTTP caching and revalidation. Cache use depends on the device's response headers, the current session, and what the WebView retains. Measure transfer savings with server logs before setting performance targets. [RFC 9111](https://www.rfc-editor.org/rfc/rfc9111.html)

| Resource | Expected behavior |
| --- | --- |
| HTML entry page | Revalidate when required by the device's cache policy. The device can send an `ETag` or a `Last-Modified` validator. |
| Versioned CSS, JavaScript, and images | Reuse eligible assets while fresh in the current session. Change the asset URL when its content changes. |
| Telemetry and control state | Obtain live state from the device. Firmware can use `Cache-Control: no-store` for responses that must stay out of the HTTP cache. |
| Control requests | Deliver them via the active webpage. A Gapura retry starts from the saved page URL so it avoids resubmitting an earlier form or replaying commands. |

A successful cached render only shows that WebView has UI resources. Connection status and readiness to accept commands depend on the current device and firmware response.
