# Hardware compatibility

The hardware can use any microcontroller, operating system, or gateway that serves a webpage over reachable HTTP or HTTPS. The same manual URL workflow applies to ESP32 access points, boards on a shared Wi-Fi network, and Ethernet devices that the phone can reach through the LAN. An existing compatible page can be used as-is.

## Check an existing interface

Use a phone browser to establish a baseline before testing the same page in Gapura.

1. Join the hardware's Wi-Fi access point or the device's LAN. If the hardware runs its own access point, keep the phone connected to it even when it offers local access only.
2. Open the full address, including the scheme, any custom port, and the path. For example, an ESP32 access point might use `http://192.168.4.1/`, and a Raspberry Pi on a LAN might use `http://controller.local:8080/ui/`.
3. Check that the page renders, its styles and scripts load, and a read-only status value updates. Test any WebSocket or login flow the interface depends on.
4. If the device is intended for operation without internet access, repeat the check with internet access unavailable. Verify that the UI assets and API calls are reachable from the device network.

Record the exact URL and network mode for the [iOS acceptance tests](ios.md#acceptance-tests). Treat each hardware and firmware combination as a separate test result.

## Optional firmware improvements

- Serve HTML, JavaScript, styles, fonts, and images locally when the device must work on a network without internet access.
- Use relative URLs for same-origin APIs and assets where possible. Test any required cross-origin requests under the browser's normal rules.
- Prefer HTTPS with a certificate the phone trusts. Use local HTTP only on a trusted device network and keep credentials out of saved URLs.
- Version static asset filenames when the content changes. Configure cache headers for the HTML entry page, versioned assets, and live responses individually. [Example response headers](../README.md#optional-recommendations-for-firmware-developers)
- Advertise `_http._tcp` or `_https._tcp` with DNS-SD if the device should appear in a future discovery view. Manual URL entry works without an advertisement. [RFC 6763](https://www.rfc-editor.org/rfc/rfc6763.html)

## Troubleshooting the baseline

| Symptom | What to check |
| --- | --- |
| The page times out | Verify that the phone is on the intended network and check the server address, port, and firewall. |
| An IP address works but a `.local` hostname fails | Check that the device publishes its name and that the network passes multicast DNS traffic. |
| The page opens without styling or live data | Check asset URLs, internet dependencies, HTTP response content types, and the API or WebSocket endpoint. |
| HTTPS reports a certificate error | Check the certificate trust chain, expiration, and hostname match. |
| Two devices use the same address | Confirm the connected access point and give each device a distinct saved name. See [device profiles and web sessions](architecture.md#device-profiles-and-web-sessions). |

When recording compatibility, include the phone and OS version, hardware and firmware version, network mode, a URL with secrets removed, and what worked or failed in the browser and Gapura.
