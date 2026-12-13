# mini MAKERSPACE Gapura

**Your gateway to any device.**

![Status](https://img.shields.io/badge/status-mobile%20prototypes-orange) ![iOS](https://img.shields.io/badge/iOS-Swift-FA7343) ![Android](https://img.shields.io/badge/Android-Kotlin-7F52FF) ![License](https://img.shields.io/badge/license-Apache%202.0-blue)

Gapura is an open-source project for accessing web interfaces hosted by embedded hardware from native mobile apps. It is designed as a **universal embedded web application runtime with intelligent caching**, making existing hardware webpages feel like regular mobile apps without requiring developers to rebuild their interfaces.

Connect to a device, save it once, and open its interface whenever you need it. No proprietary protocol, mandatory SDK, separate dashboard builder, or cloud account required.

Developed by **mini MAKERSPACE** in Indonesia.

> **Project status:** The [Android](docs/android.md) and [iOS](docs/ios.md) prototype projects cover manually saved device interfaces. The [project documentation](docs/README.md) includes the architecture and hardware compatibility guide.

## Why Gapura?

Many embedded devices already provide a perfectly functional interface using HTML, CSS, and JavaScript. Yet their users often have to connect to a device's Wi-Fi network, open a browser, remember an IP address, and navigate to the correct page each time.

Gapura is designed to work with any compatible network-enabled device, regardless of manufacturer, microcontroller, or firmware framework.

The hardware developer remains in control of the interface. Gapura handles the experience of discovering, connecting to, launching, and efficiently loading it.

| Without Gapura | With Gapura (target experience) |
| --- | --- |
| Remember or type a device IP address | Select a saved device |
| Manually switch Wi-Fi networks | Guided connection and reconnection |
| Navigate through browser controls | Dedicated, app-like interface |
| Manage device links manually | Organized device library |
| Reload assets as permitted by browser cache | Device-aware caching and validation |

## Design principles

- **Native and lightweight:** Swift on iOS and Kotlin on Android, using the platform's existing web engine.
- **Hardware-agnostic:** compatibility is based on standard web protocols, not a particular MCU.
- **Bring your own interface:** use existing HTML, CSS, JavaScript, and device APIs.
- **Zero mandatory integration:** no Gapura SDK or firmware modification for basic access to compatible pages.
- **Standards first:** HTTP, HTTPS, WebSocket, mDNS/DNS-SD, and standard web metadata wherever possible.
- **Local-first:** local device access does not require the internet, an account, or a cloud backend.
- **Privacy and safety by design:** isolate device sessions, protect credentials, and avoid unsafe cache reuse.
- **Open-source:** the intended mobile application source is public, with no mandatory proprietary service.

## Features

The Android and iOS prototypes cover manual device profiles, HTTP/HTTPS WebView sessions, and explicit reconnection. The table describes the broader cross-platform design.

| Feature | Description |
| --- | --- |
| Device library | Save, rename, organize, and reopen devices using their URL and optional network information. |
| Embedded web runtime | Display the original hardware interface in a dedicated native WebView without a browser address bar. |
| Local connectivity | Support reachable HTTP/HTTPS endpoints over device access points, local Wi-Fi, and LAN. |
| Guided Wi-Fi connection | Join or reconnect to a device network through platform-supported APIs and user approval. |
| QR pairing | Add a device from a standard URL QR code; optionally support confirmed Wi-Fi QR provisioning. |
| Device discovery | Find compatible web services advertised through mDNS/DNS-SD, with manual entry as a fallback. |
| Intelligent caching | Reuse eligible assets, honor HTTP cache directives, and revalidate stale interfaces. |
| Device-aware isolation | Prevent different devices sharing the same address from sharing unintended cache, cookies, or website storage. |
| Device appearance | Read page titles, favicons, and optional standard Web App Manifests for names and icons. |
| Connection recovery | Present connection failures clearly and reconnect or reload when safe. |
| Local storage | Keep saved device profiles on the phone, with secure storage for any app-managed secrets. |

## How it works

1. Connect your phone to the hardware's Wi-Fi access point or a network that can reach the device.
2. Add the device using its URL, a QR code, or supported local discovery.
3. Confirm the intended device and save its profile.
4. Open the device in Gapura. Its existing webpage runs in the native WebView.
5. On later visits, Gapura reconnects as permitted, verifies the device context, and reuses valid cached resources.

For example, an ESP32 exposing `http://192.168.4.1/` can be added without writing a dedicated mobile interface. A Raspberry Pi exposing `http://controller.local:8080/` can use the same workflow.

Internet access is not required if the webpage and all of its dependencies are available locally. Pages that depend on remote services or CDN-hosted assets may still need internet connectivity.

## Architecture

Gapura does not implement a new browser engine or a replacement for the device's firmware. HTML rendering and JavaScript execution happen on the phone, while hardware-specific logic stays on the device.

```mermaid
flowchart TB
    subgraph Hardware[Network-enabled hardware]
        UI[HTML / CSS / JavaScript]
        API[HTTP API / WebSocket]
        CTRL[Hardware logic]
        API <--> CTRL
    end

    subgraph Phone[Gapura mobile application]
        LIB[Device library and pairing]
        NET[Discovery and connection manager]
        ID[Device context and identity checks]
        CACHE[Device-aware cache policy]
        WEB[Native WebView runtime]
        LIB --> NET --> ID
        ID --> CACHE --> WEB
        ID --> WEB
    end

    UI <-->|HTTP / HTTPS assets| WEB
    API <-->|Live data and commands| WEB
    NET <-->|Wi-Fi / LAN discovery| Hardware

    WEB --- IOS[Swift / WKWebView]
    WEB --- AND[Kotlin / Android WebView]
```

Each device continues to expose its own webpage and communication endpoints. Gapura uses the existing web origin and browser security model rather than introducing a required translation layer or proprietary JavaScript API.

### Native technology stack

| Component | iOS | Android |
| --- | --- | --- |
| Language | Swift | Kotlin |
| Application UI | SwiftUI, UIKit where needed | Android Views and XML layouts |
| Web engine | WebKit / `WKWebView` | Android System WebView |
| Website data | `WKWebsiteDataStore` | AndroidX WebKit profiles where supported |
| Discovery | Network.framework / `NWBrowser` | `NsdManager` |
| Wi-Fi onboarding | `NEHotspotConfiguration` | `WifiNetworkSpecifier` and `ConnectivityManager` |
| Device profile storage | Foundation / `Codable` | Local JSON or Android preferences |
| Credential protection | Keychain | Android Keystore-backed encryption |
| Build tools | Xcode | Android Studio / Gradle |

The two applications share behavioral requirements, profile formats, branding, and compatibility test fixtures, not a mandatory shared runtime. Minimum OS versions and exact dependencies will be finalized after prototyping and feature testing.

## Intelligent caching

Caching is a core part of the Gapura vision, but it must never compromise device identity, interface compatibility, or the correctness of live hardware state.

Gapura will start with the native WebView's HTTP cache and progressively add device-aware management. The aim is to reduce repeat UI transfers and make reopening a device feel faster, not to claim that native rendering or command latency will always improve.

### Resource policy

| Resource | Intended behavior |
| --- | --- |
| HTML entry page | Honor freshness rules and revalidate as required; prefer validation before restoring controls after reconnection. |
| CSS, JavaScript, fonts, images | Reuse cacheable assets according to response headers and device context. |
| Versioned static assets | Reuse while valid; update when the resource URL or validator changes. |
| Live telemetry and device status | Treat as live data, not authoritative cached state. |
| Control requests and WebSocket messages | Do not intentionally cache, queue, or replay hardware commands. |
| Authentication and sensitive responses | Respect cache restrictions; protect app-managed secrets separately from the UI cache. |

Gapura will respect standard HTTP semantics, including `Cache-Control`, `ETag`, `Last-Modified`, and `304 Not Modified`. A managed cache must honor `no-store`, authentication boundaries, and other applicable response directives.

### Cache lifecycle

```mermaid
flowchart TD
    A[Open saved device] --> B[Check network and device context]
    B --> C{Expected device confirmed?}
    C -->|No or uncertain| D[Block old session reuse and ask user to confirm or reconnect]
    C -->|Yes| E[Select isolated browsing profile]
    E --> F[Load or revalidate interface using HTTP cache rules]
    F --> G{Device reachable and interface usable?}
    G -->|Yes| H[Display live device interface]
    G -->|No| I[Display disconnected or error state]
    H -->|Network lost or changed| I
    I -->|Reconnect| B
```

### Device isolation

Different embedded devices frequently use the same default IP address, such as `192.168.4.1`. A URL alone cannot establish hardware identity.

When two controllers expose the same address on separate access points, Gapura should assign each saved device a stable app-local profile ID and separate website data where supported. The profile ID identifies the saved entry.

Before reusing a persistent session, Gapura must check the expected network and endpoint, and use stronger device identification when available. An SSID, IP address, or mDNS name alone is not an authenticated identity. When identity is uncertain, require confirmation and avoid reusing old session data. Verified HTTPS identities or optional authenticated hardware identifiers can provide stronger assurance.

If independent persistent WebView profiles are unavailable, use an appropriately isolated temporary session or disable the affected persistent reuse. Do not silently share state between devices. Platform-specific isolation and cleanup behavior must be tested before release.

### Caching roadmap

| Level | Scope | Expected limitation |
| --- | --- | --- |
| 1 — Standard | Native HTTP caching and normal revalidation | The operating system may evict resources. |
| 2 — Device-aware | Isolated profiles, cache invalidation, manual reset, and safe reconnection | Reuse depends on identity, response headers, and platform support. |
| 3 — Optional offline UI | Explicitly supported local interface packages | Requires additional compatibility work; not guaranteed for arbitrary webpages. |

Level 2 is the intended core capability. Level 3 is exploratory, not a requirement for the initial release. Gapura will not blindly rewrite URLs, override the same-origin policy, or assume that arbitrary HTTP pages can use service workers. A locally displayed interface does not mean the device is reachable or controllable.

## Hardware compatibility

Gapura is designed to support any network-reachable HTTP/HTTPS server that provides a WebView-compatible interface. Wi-Fi is not required on the target hardware itself if a reachable Ethernet connection or gateway is available.

| Platform | Example connectivity | Intended compatibility |
| --- | --- | --- |
| ESP32 / ESP8266 | Wi-Fi AP or LAN | Yes |
| Raspberry Pi Pico W / Pico 2 W | Wi-Fi | Yes |
| STM32 | Wi-Fi or Ethernet module | Yes |
| Nordic nRF devices | Wi-Fi companion or IP gateway | Yes, with reachable web server |
| Arduino boards | Wi-Fi or Ethernet interface | Yes, with reachable web server |
| Raspberry Pi / embedded Linux | Wi-Fi or Ethernet | Yes |
| PLCs, instruments, and other controllers | IP networking | Yes, if the interface is compatible |

These are design targets, not certified or tested hardware combinations. BLE-only, USB-only, and non-IP devices are outside the initial scope unless they expose a compatible web server through a gateway.

Gapura does not require an Arduino library, ESP-IDF component, or custom SDK. Existing devices can use manual URL entry even if they do not advertise a discoverable service.

### Optional recommendations for firmware developers

The following are improvements, not Gapura-specific requirements:

- Use responsive, mobile-friendly HTML and locally hosted assets where possible.
- Serve the correct content types and use appropriate HTTP cache headers.
- Use versioned filenames or validators for static UI assets; serve dynamic state with suitable cache restrictions.
- Advertise `_http._tcp` or `_https._tcp` with DNS-SD when discovery is desirable.
- Use a standard Web App Manifest for optional presentation metadata.
- Implement device-side authentication, authorization, command validation, and safe behavior when connections are lost.

Example cache response policies (adjust to the resource and device):

```http
# HTML entry page: validate before reuse
Cache-Control: no-cache
ETag: "ui-v1"

# Versioned static asset: reusable while fresh
Cache-Control: max-age=31536000, immutable

# Live or sensitive device state: do not store
Cache-Control: no-store
```

These are three separate example responses, not headers to send together. The standard manifest is optional and does not provide authenticated hardware identity by itself.

## Security and privacy

Gapura is intended for trusted hardware interfaces selected by the user. A local network is not automatically a trusted or secure network.

- Prefer HTTPS with valid certificate verification. Allow legacy local HTTP only through explicit user choice and appropriate platform configuration; it does not provide transport confidentiality or authenticated identity.
- Keep browser origin, CORS, and TLS protections intact. Do not bypass certificate errors or enable unsafe file access to make an incompatible page work.
- Restrict privileged native functionality; do not inject a broad JavaScript-to-native bridge into arbitrary device pages. Validate navigation, QR input, and requested permissions.
- Separate device browsing profiles when supported and protect app-managed credentials using OS security facilities. Provide controls to remove saved profiles and associated website data.
- Avoid background command replay, unsafe restoration of cached controls, and silent reuse of sessions on a different network. Show a disconnected state and require fresh device validation before resuming interaction.
- Do not include advertising or analytics SDKs or require a cloud account. Device webpages may make their own network requests, so Gapura cannot guarantee that third-party firmware never sends data externally.

Gapura is a user interface, not a safety controller. Hardware firmware must independently enforce authentication, interlocks, command validity, and safe behavior during connection loss. The app cannot guarantee the safety of an arbitrary webpage or replace hardware-level protections.

### Platform limitations

Mobile operating systems control network access, Wi-Fi joining, permission prompts, app suspension, and WebView capabilities. Gapura will work within those restrictions rather than promise silent network switching or guaranteed background reconnection.

- iOS: local discovery and native network operations may need local-network permission; Wi-Fi onboarding requires the appropriate capability and system approval. Persistent identified WebKit data stores require a supported OS version.
- Android: Wi-Fi and local network permissions depend on the OS version and operation. AndroidX WebKit multi-profile support must be feature-detected at runtime.
- Both: device-hosted HTTP, cross-origin resources, offline interfaces, and network routing must be tested on real phones. App Store and Google Play distribution requirements must be evaluated before release.

## Lightweight performance goals

- Use the OS-provided WebView rather than bundle a browser engine or cross-platform UI runtime.
- Keep native dependencies small; initialize expensive services only when required.
- Maintain a single active device WebView in normal use; release inactive instances as appropriate.
- Stop unnecessary discovery and polling when idle or backgrounded.
- Reuse valid assets, bound managed cache storage, and support cache clearing.
- Keep live commands and telemetry on the existing device network path.

Performance will be evaluated using release builds and real hardware. Planned measurements include app download and installed size, cold startup, first and repeat device-open times, peak and steady-state memory, bytes transferred for UI assets, and behavior during reconnects. No benchmark results are claimed yet.

## Development roadmap

### v0.1 — Native device launcher

- [x] Initialize a native Kotlin application.
- [x] Add, edit, remove, and reopen saved device URLs on Android.
- [x] Open HTTP/HTTPS interfaces with an isolated WebView and connection error states on Android.
- [x] Add the native Swift application with saved device profiles and isolated WebKit sessions.
- [ ] Test existing hardware web interfaces on physical iOS and Android devices.

### v0.2 — Seamless connectivity

- [ ] Add QR-based device onboarding.
- [ ] Implement OS-approved Wi-Fi connection assistance and reconnection.
- [ ] Add mDNS/DNS-SD discovery with manual entry fallback.
- [ ] Retrieve optional page metadata and icons.
- [ ] Improve network-change detection and connection recovery.

### v1.0 — Device-aware runtime

- [ ] Implement and verify isolated persistent profiles on supported platforms.
- [ ] Add cache policy, invalidation, storage management, and manual reset.
- [ ] Verify freshness and safe reconnection across firmware updates.
- [ ] Publish compatibility tests, security review findings, and performance benchmarks.
- [ ] Prepare documentation and public release builds, subject to store review.

### Future exploration

Optional offline UI packages and additional device identification mechanisms may be considered when real-world use demonstrates a need. A proprietary protocol, mandatory SDK, dashboard builder, and cloud backend are not part of the core roadmap.

## Repository structure

The native projects are under `android/` and `ios/`. The planned monorepo layout is shown below.

```text
gapura/
├── android/                # Native Kotlin application
├── ios/                    # Native Swift application
├── shared/
│   ├── assets/             # Shared branding and visual assets
│   ├── schemas/            # Internal device profile formats
│   └── test-fixtures/      # Common test pages and network scenarios
├── examples/               # Optional hardware compatibility examples
│   ├── esp32/
│   ├── pico-w/
│   └── raspberry-pi/
├── docs/                   # Architecture, hardware compatibility, and development guides
├── README.md
├── LICENSE                 # Apache License 2.0
└── CONTRIBUTING.md
```

## Getting started with development

Use the [Android prototype guide](docs/android.md) for the Kotlin app or the [iOS prototype guide](docs/ios.md) for the SwiftUI app. The [hardware compatibility guide](docs/hardware-compatibility.md) explains how to prepare an existing device for testing.

## Contributing

Gapura aims to welcome contributions from embedded developers, mobile developers, and hardware users. Useful contributions include compatibility reports, minimal test firmware or webpages, accessibility improvements, network handling fixes, caching tests, translations, and documentation.

When reporting an issue, include the phone model, OS and WebView version where available, hardware and firmware version, network mode, reproduction steps, and relevant non-sensitive logs. Do not include passwords, private client firmware, or credentials. A dedicated security reporting process will be established before public release.

## Technical references

- [RFC 9111 — HTTP Caching](https://www.rfc-editor.org/rfc/rfc9111.html)
- [MDN — HTTP caching](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/Caching)
- [MDN — Web App Manifest](https://developer.mozilla.org/en-US/docs/Web/Progressive_web_apps/Manifest)
- [Apple — WKWebsiteDataStore](https://developer.apple.com/documentation/webkit/wkwebsitedatastore)
- [Apple — NEHotspotConfiguration](https://developer.apple.com/documentation/networkextension/nehotspotconfiguration)
- [Apple — Understanding local network privacy](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)
- [Android — AndroidX WebKit ProfileStore](https://developer.android.com/reference/androidx/webkit/ProfileStore)
- [Android — NsdManager](https://developer.android.com/reference/android/net/nsd/NsdManager)
- [Android — WifiNetworkSpecifier](https://developer.android.com/reference/android/net/wifi/WifiNetworkSpecifier)

## License

Gapura is licensed under the [Apache License, Version 2.0](LICENSE). Third-party components retain their respective licenses. Branding assets and independent hardware firmware may have separate terms.

---

**mini MAKERSPACE Gapura**  
*Connect. Open. Control.*  
Made in Indonesia. Open to everyone.
